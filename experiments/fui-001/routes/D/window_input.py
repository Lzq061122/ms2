"""Send Windows client-area mouse messages to the exported executable and
capture its desktop client area. The operator's cursor is untouched."""
import argparse
import ctypes
from ctypes import wintypes
from pathlib import Path
import subprocess
import time
from PIL import ImageGrab, ImageChops
import json

u=ctypes.windll.user32
u.SetProcessDPIAware()
u.WindowFromPoint.argtypes=[wintypes.POINT]
u.WindowFromPoint.restype=wintypes.HWND
ENUM=ctypes.WINFUNCTYPE(wintypes.BOOL,wintypes.HWND,wintypes.LPARAM)

def window_for(pid):
    matches=[]
    @ENUM
    def check(hwnd,_):
        owner=wintypes.DWORD()
        u.GetWindowThreadProcessId(hwnd,ctypes.byref(owner))
        if owner.value==pid and u.IsWindowVisible(hwnd):
            bounds=wintypes.RECT()
            u.GetClientRect(hwnd,ctypes.byref(bounds))
            if bounds.right>=600 and bounds.bottom>=450:
                matches.append((hwnd,bounds.right,bounds.bottom))
        return True
    u.EnumWindows(check,0)
    return next(iter(matches),None)

def capture(hwnd):
    # PrintWindow on this OpenGL driver returns only the clear color. Capture
    # the actual desktop pixels after verifying the client window is in front.
    bounds=wintypes.RECT()
    u.GetClientRect(hwnd,ctypes.byref(bounds))
    origin=wintypes.POINT(0,0)
    u.ClientToScreen(hwnd,ctypes.byref(origin))
    u.SetWindowPos(hwnd,-1,0,0,0,0,0x0001|0x0002|0x0010|0x0040)
    time.sleep(.12)
    actual=u.WindowFromPoint(wintypes.POINT(origin.x+bounds.right//2,origin.y+bounds.bottom//2))
    if actual!=hwnd and not u.IsChild(hwnd,actual):
        name=ctypes.create_unicode_buffer(100)
        u.GetClassNameW(actual,name,100)
        raise RuntimeError(f"Client obscured. Test={hwnd} covering class={name.value} origin=({origin.x},{origin.y}).")
    return ImageGrab.grab(bbox=(origin.x,origin.y,origin.x+bounds.right,origin.y+bounds.bottom),all_screens=True).convert("RGB")

def run(exe,folder):
    folder.mkdir(parents=True,exist_ok=True)
    app=subprocess.Popen([str(exe),"--resolution","1280x1024","--position","120,100"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    hwnd=None
    try:
        time.sleep(3.2)
        result=None
        for _ in range(60):
            result=window_for(app.pid)
            if result: break
            time.sleep(.1)
        if not result: raise RuntimeError("Window not found")
        hwnd,width,height=result
        u.SetWindowPos(hwnd,-1,0,0,0,0,0x0001|0x0002|0x0010|0x0040)
        def click(x,y):
            pos=(round(y*height/1024)<<16)|round(x*width/1280)
            u.PostMessageW(hwnd,0x200,0,pos)
            u.PostMessageW(hwnd,0x201,1,pos)
            u.PostMessageW(hwnd,0x202,0,pos)
            time.sleep(.35)
        time.sleep(.4)
        first=capture(hwnd)
        click(311,982)
        failed=capture(hwnd)
        click(631,790)
        side=capture(hwnd)
        click(790,790)
        back=capture(hwnd)
        
        tests={}
        # An independent window capture can include a non-client border on
        # some OS versions. Count the palette change without assuming offsets.
        red=lambda im: sum(n for n,c in im.getcolors(im.width*im.height) if c[0]>215 and 75<c[1]<165 and c[2]<165)
        tests["C_warning_pixels_added"]=red(failed)-red(first)
        tests["side_to_back_changed_box"]=ImageChops.difference(side,back).getbbox()
        tests["window_size"]=[width,height]
        tests["capture_size"]=first.size
        if tests["C_warning_pixels_added"]<100 or not tests["side_to_back_changed_box"]:
            raise RuntimeError(str(tests))
        side.save(folder/"side.png");back.save(folder/"back.png")
        (folder/"windows-messages.json").write_text(json.dumps(tests,indent=2),encoding="utf8")
        print(tests)
    finally:
        if hwnd: u.PostMessageW(hwnd,0x10,0,0)
        try: app.wait(timeout=3)
        except subprocess.TimeoutExpired: app.terminate()

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("exe",type=Path);parser.add_argument("output",type=Path)
    args=parser.parse_args()
    run(args.exe,args.output)
