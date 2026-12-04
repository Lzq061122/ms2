"""Record the actual Rive preview client on Windows and drive it with client mouse events."""
import argparse, ctypes, json, os, shutil, subprocess, tempfile, time, threading
from ctypes import wintypes
from pathlib import Path
from PIL import ImageGrab, Image
from layout import OUT,EVIDENCE
from verify import executable

def record(ffmpeg,folder):
    folder.mkdir(parents=True,exist_ok=True)
    u=ctypes.windll.user32;u.SetProcessDPIAware()
    enum=ctypes.WINFUNCTYPE(wintypes.BOOL,wintypes.HWND,wintypes.LPARAM)
    with tempfile.TemporaryDirectory(prefix="rive-desktop-",ignore_cleanup_errors=True) as tmp:
        project=Path(tmp)/"console"
        shutil.copytree(OUT,project,ignore=shutil.ignore_patterns("build"))
        serial="console-record-"+str(os.getpid())
        (project/"rive.yaml").write_text("name: "+serial+"\n")
        app=subprocess.Popen([executable(),str(project)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        handles=[]
        @enum
        def find(h,_):
            title=ctypes.create_unicode_buffer(240);u.GetWindowTextW(h,title,240)
            if serial in title.value and u.IsWindowVisible(h):handles.append(h)
            return True
        recorder=None;stop=threading.Event();worker=None
        try:
            for _ in range(60):
                u.EnumWindows(find,0)
                if handles:break
                time.sleep(.15)
            if not handles:raise RuntimeError("Named Rive preview window did not open")
            hwnd=handles[0]
            u.SetWindowPos(hwnd,-1,120,70,0,0,0x0001|0x0010|0x0040)
            time.sleep(.5)
            origin=wintypes.POINT(0,0);u.ClientToScreen(hwnd,ctypes.byref(origin))
            rect=wintypes.RECT();u.GetClientRect(hwnd,ctypes.byref(rect))
            width=rect.right;height=round(width*1024/1280)
            artbox=(origin.x,origin.y,origin.x+width,origin.y+height)
            scale=width/1280
            def click(x,y):
                p=(round(y*scale)<<16)|round(x*scale)
                for msg,button in [(0x200,0),(0x201,1),(0x202,0)]:u.PostMessageW(hwnd,msg,button,p)
            def visible():
                screen=ImageGrab.grab(bbox=artbox,all_screens=True).convert("RGB")
                return screen
            time.sleep(2.6)
            raw=Path(tmp)/"screen.mp4";log=open(Path(tmp)/"ffmpeg.log","w")
            fps=20
            cmd=[str(ffmpeg),"-y","-hide_banner","-loglevel","warning","-f","rawvideo","-pixel_format","rgb24","-video_size","1280x1024","-framerate",str(fps),"-i","pipe:0","-c:v","libx264","-preset","veryfast","-crf","17","-pix_fmt","yuv420p","-movflags","+faststart",str(raw)]
            recorder=subprocess.Popen(cmd,stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=log)
            start=time.perf_counter();metrics={"captured":0,"repeated":0}
            def video_frames():
                next_index=0;previous=None
                while not stop.is_set():
                    delay=start+next_index/fps-time.perf_counter()
                    if delay>0 and stop.wait(delay):break
                    frame=visible().resize((1280,1024),Image.Resampling.LANCZOS).tobytes()
                    index=max(next_index,round((time.perf_counter()-start)*fps))
                    for _ in range(index-next_index):
                        recorder.stdin.write(previous or frame);metrics["repeated"]+=1
                    recorder.stdin.write(frame);metrics["captured"]+=1
                    previous=frame;next_index=index+1
                recorder.stdin.close()
            worker=threading.Thread(target=video_frames);worker.start()
            events=[(.75,1150,966,"restart"),(3.7,244,963,"B"),(4.7,87,465,"left arm"),(5.55,356,417,"right arm / silhouette"),(6.65,424,743,"structure"),(7.8,313,963,"C"),(8.8,279,743,"armor"),(9.75,996,850,"fin 04"),(10.8,1100,50,"tactical"),(12.2,907,501,"link row 04"),(13.3,934,51,"status"),(14.3,381,963,"D reset"),(15.3,510,960,"cycle"),(19.9,1150,966,"restart"),(20.5,800,490,"skip boot")]
            samples=[]; states={}
            for at,x,y,name in events:
                delay=at-(time.perf_counter()-start)
                if delay>0:time.sleep(delay)
                click(x,y);time.sleep(.13)
                if name in ["B","C","tactical","D reset"]:
                    s=visible();s.thumbnail((640,512))
                    states[name]=s
                if rect.bottom>height and name in ["B","tactical","D reset"]:
                    footer=ImageGrab.grab(bbox=(origin.x,origin.y+height,origin.x+min(width,1150),origin.y+rect.bottom),all_screens=True)
                    samples.append(footer)
            time.sleep(.5)
            stop.set();worker.join(timeout=15);recorder.wait(timeout=15)
            log.close()
            if recorder.returncode or not raw.exists():raise RuntimeError((Path(tmp)/"ffmpeg.log").read_text(encoding="utf8",errors="replace")[-1800:])
            # At B the privileged warning field appears and at C the red fault label appears.
            def count(im,pred):return sum(n for n,c in im.getcolors(im.width*im.height) if pred(c))
            red=lambda c:c[0]>185 and c[0]-c[1]>50 and c[2]<185
            nr=count(states["C"],red)-count(states["D reset"],red)
            if nr<60:raise RuntimeError(f"Native clicks did not change the warning. Pixel delta {nr}")
            shutil.copyfile(raw,folder/"interaction.mp4")
            if samples:
                contact=Image.new("RGB",(samples[0].width,sum(im.height for im in samples)))
                y=0
                for im in samples:contact.paste(im,(0,y));y+=im.height
                contact.save(folder/"live-stats.png")
            info={"client":[rect.right,rect.bottom],"art_crop":[width,height],"native_clicks":[[a,x,y,n] for a,x,y,n in events],"red_pixel_count_change_at_640":nr,"capture_frames":metrics,"measurement":"actual Rive window, Windows WM_LBUTTONDOWN/UP, timed Pillow desktop RGB captures encoded to H.264; native performance footer sampled separately"}
            (folder/"desktop.json").write_text(json.dumps(info,indent=2),encoding="utf8")
        finally:
            stop.set()
            if worker:worker.join(timeout=3)
            if recorder and recorder.poll() is None:recorder.terminate()
            if handles:u.PostMessageW(handles[0],0x10,0,0)
            try:app.wait(timeout=4)
            except subprocess.TimeoutExpired:app.terminate()

if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--ffmpeg",required=True,type=Path)
    record(parser.parse_args().ffmpeg,EVIDENCE/"final")
