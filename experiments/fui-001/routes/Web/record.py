"""Record the normal display in a fresh fixed-size browser context, verify actual video pixels."""
import argparse
from functools import partial
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
import json
import shutil
import subprocess
import tempfile
import threading
import time

import cv2
import numpy as np
from PIL import Image, ImageDraw
from playwright.sync_api import sync_playwright

root=Path(__file__).resolve().parents[2]
class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self,*args):
        pass

def video_review(path):
    movie=cv2.VideoCapture(str(path))
    fps=movie.get(cv2.CAP_PROP_FPS)
    checks=[]
    def mechanical_pixels(frame,box):
        x,y,x2,y2=box
        b,g,r=cv2.split(frame[y:y2,x:x2].astype("int16"))
        return int(((g>80)&(g>r+8)&(abs(b-g)<28)).sum())
    while True:
        ok,frame=movie.read()
        if not ok:break
        # Nominal/failed shared artwork stays metallic green; strips and text are violet.
        boxes=[(45,778,211,843),(1000,190,1196,366),(170,207,538,644)]
        counts=[mechanical_pixels(frame,b) for b in boxes]
        h,w=frame.shape[:2]
        assert (w,h)==(1280,1024),(w,h)
        upper_band=[int(frame[3,x].mean()) for x in [8,640,1272]]
        boot=int(frame[357:410,140:485].max())>150 and upper_band[0]<90
        status=float(frame[60:71,822:837].mean())>130
        menu=float(frame[185:192,771:785,1].mean())<33
        checks.append(dict(counts=counts,full=min(upper_band)>100,boot=boot,status=status,menu=menu))
    movie.release()
    return fps,checks

def make_contact(video,folder,seconds):
    movie=cv2.VideoCapture(str(video));width,height=300,240
    columns=4;rows=(len(seconds)+columns-1)//columns
    board=Image.new("RGB",(width*columns,(height+24)*rows),(9,12,20))
    pen=ImageDraw.Draw(board)
    for i,sec in enumerate(seconds):
        movie.set(cv2.CAP_PROP_POS_MSEC,sec*1000);ok,frame=movie.read()
        if not ok:continue
        image=Image.fromarray(cv2.cvtColor(frame,cv2.COLOR_BGR2RGB));image.thumbnail((width,height))
        x,y=(i%columns)*width,(i//columns)*(height+24)
        board.paste(image,(x,y));pen.text((x+4,y+height+3),f"{sec:04.1f} s",fill=(228,234,243))
    movie.release();board.save(folder/"film-review.jpg",quality=90)

def record(destination,edge,ffmpeg):
    destination.mkdir(parents=True,exist_ok=True)
    events=[];resize_events=[];errors=[]
    with tempfile.TemporaryDirectory(prefix="fui-isolated-film-") as scratch:
        tmp=Path(scratch)
        server=ThreadingHTTPServer(("127.0.0.1",0),partial(QuietHandler,directory=root))
        threading.Thread(target=server.serve_forever,daemon=True).start()
        try:
            with sync_playwright() as pw:
                browser=pw.chromium.launch(executable_path=edge,headless=True)
                version=browser.version
                size=dict(width=1280,height=1024)
                context=browser.new_context(viewport=size,screen=size,device_scale_factor=1,record_video_dir=tmp,record_video_size=size)
                page=context.new_page()
                page.add_init_script("window.fuiSizes=[]; addEventListener('resize',()=>window.fuiSizes.push([innerWidth,innerHeight]));")
                page.on("pageerror",lambda exc:errors.append(str(exc)))
                page.goto(f"http://127.0.0.1:{server.server_port}/routes/Web/")
                page.wait_for_function("document.querySelector('#screen')?.dataset.ready==='true'")
                page.keyboard.press("Escape")
                page.locator('[data-id="reboot"]').click()
                start=time.monotonic()
                def action(label,delay):
                    page.locator('[data-id="'+label+'"]').click()
                    screen=page.locator("#screen")
                    events.append({"control":label,"afterReboot":round(time.monotonic()-start,2),"page":screen.get_attribute("data-page"),"case":screen.get_attribute("data-case"),"layer":screen.get_attribute("data-layer")})
                    page.wait_for_timeout(delay)
                page.wait_for_timeout(2710)
                for label,delay in [("case-B",760),("part-index",570),("pick-r_arm",620),("frame",800),("case-C",900),("select-fin4",700),("page-tactical",1200),("plot-fin2",720),("armor",700),("case-D",800),("case-A",500),("auto",12100),("auto",650),("page-tactical",700),("page-status",720),("case-B",800)]:
                    action(label,delay)
                resize_events=page.evaluate("window.fuiSizes")
                bounds=page.locator("#screen").bounding_box()
                assert bounds=={"x":0,"y":0,"width":1280,"height":1024},bounds
                assert not any(sz!=[1280,1024] for sz in resize_events),resize_events
                assert not errors,errors
                raw=page.video.path();context.close();browser.close()
        finally:
            server.shutdown();server.server_close()
        raw_fps,sequence=video_review(raw)
        # Skip recorder setup, keep all four real boot stages and every subsequent frame.
        starts=[i for i,s in enumerate(sequence) if s["boot"]]
        if not starts:raise RuntimeError("Boot pixels absent")
        first=starts[0]
        # The user-facing restart precedes the scripted interaction. A second boot may
        # follow a brief normal frame if the browser was ready during setup.
        for i in range(first+1,min(first+int(raw_fps*2),len(sequence))):
            if sequence[i]["boot"] and sequence[i-1]["full"]:first=i
        out=tmp/"final.mp4"
        subprocess.run([ffmpeg,"-v","error","-y","-i",str(raw),"-vf",f"trim=start_frame={first},setpts=PTS-STARTPTS","-c:v","libx264","-crf","17","-pix_fmt","yuv420p","-movflags","+faststart",str(out)],check=True)
        fps,frames=video_review(out)
        first_status=next(i for i,f in enumerate(frames) if f["full"])
        bad=[i for i,f in enumerate(frames[first_status:],first_status) if not f["full"] or f["counts"][0]<800
             or (f["status"] and f["counts"][2]<5500) or (not f["menu"] and f["counts"][1]<260)]
        if bad:
            shutil.copyfile(out,destination/"film-failed.mp4")
            raise RuntimeError(f"Layout or expected artwork missing in {len(bad)} frames. First indices {bad[:20]}")
        mid_checks=[]
        # Independent content checks use reliable periods midway between input events.
        for i,event in enumerate(events):
            if event["control"]=="part-index":continue
            end=events[i+1]["afterReboot"] if i+1<len(events) else len(frames)/fps
            midpoint=(event["afterReboot"]+end)/2
            j=min(max(0,round(midpoint*fps)),len(frames)-1)
            counts=frames[j]["counts"]
            mid_checks.append([round(j/fps,2),event["control"],counts])
            assert counts[1]>260,(event,counts)
            if event["page"]=="status": assert counts[2]>5500,(event,counts)
        result=destination/"interaction.mp4";shutil.copyfile(out,result)
        seconds=list(range(0,int(len(frames)/fps),2))+[round(len(frames)/fps-.15,1)]
        make_contact(result,destination,seconds)
        info={"browser":version,"backend":"Fresh isolated Chromium context; native Playwright compositor recording","resolution":[1280,1024],"capturedFrames":len(frames),"elapsedSeconds":round(len(frames)/fps,2),"encodedFPS":fps,"firstStatusFrame":first_status,"fullPostBootFramesChecked":len(frames)-first_status,"invalidPostBootFrames":len(bad),"resizeEvents":resize_events,"pageErrors":errors,"minRiflePixels":min(s["counts"][0] for s in frames[first_status:]),"statusBodyFramesChecked":sum(f["status"] for f in frames[first_status:]),"diagnosisArtworkFramesChecked":sum(not f["menu"] for f in frames[first_status:]),"minStatusBodyPixels":min(f["counts"][2] for f in frames[first_status:] if f["status"]),"minDetailPixelsWhenExposed":min(f["counts"][1] for f in frames[first_status:] if not f["menu"]),"midpointChecks_time_control_pixelsStoresDetailMain":mid_checks,"inputEvents":events}
        (destination/"capture.json").write_text(json.dumps(info,indent=2),encoding="utf8")
        print(f"{len(frames)} frames, {len(frames)/fps:.2f} s, after self-test {len(frames)-first_status} frames passed.")
if __name__=="__main__":
    ap=argparse.ArgumentParser()
    ap.add_argument("--destination",type=Path,default=root/"evidence/Web")
    ap.add_argument("--edge",default=r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe")
    ap.add_argument("--ffmpeg",default="ffmpeg")
    a=ap.parse_args();record(a.destination,a.edge,a.ffmpeg)
