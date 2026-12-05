"""Drive the normal window with native Windows key and client-area pointer messages."""
from pathlib import Path
import ctypes
from ctypes import wintypes
import json,os,subprocess,time
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import ROOT,anchor
U=ctypes.windll.user32
U.SetProcessDPIAware()
ENUM=ctypes.WINFUNCTYPE(wintypes.BOOL,wintypes.HWND,wintypes.LPARAM)
def run(width,dest,record):
    dest.mkdir(parents=True,exist_ok=True)
    argv=[os.environ["GODOT"],"--path",str(ROOT/"dynamic"),"--resolution",f"{width}x{width*4//5}","--position","15,25","--log-file",str(dest/"runtime.log"),"--","--capture="+str(dest)]
    if record:argv.append("--record")
    p=subprocess.Popen(argv,creationflags=subprocess.CREATE_NO_WINDOW)
    hwnd=None;message_log=[]
    @ENUM
    def find(h,_):
        pid=wintypes.DWORD();U.GetWindowThreadProcessId(h,ctypes.byref(pid))
        rc=wintypes.RECT();U.GetClientRect(h,ctypes.byref(rc))
        if pid.value==p.pid and rc.right>400 and U.IsWindowVisible(h):
            nonlocal hwnd;hwnd=h
        return True
    try:
        for _ in range(100):
            U.EnumWindows(find,0)
            if hwnd:break
            time.sleep(.05)
        if not hwnd:raise RuntimeError("No normal game client")
        rc=wintypes.RECT();U.GetClientRect(hwnd,ctypes.byref(rc))
        def key(v):
            scan=U.MapVirtualKeyW(v,0);flags=1|(scan<<16)
            U.PostMessageW(hwnd,0x100,v,flags);U.PostMessageW(hwnd,0x101,v,flags|0xc0000000)
            message_log.append(["key",v])
        def click(x,y):
            xx=round(x*rc.right/1280);yy=round(y*rc.bottom/1024);point=xx|(yy<<16)
            U.PostMessageW(hwnd,0x200,0,point);U.PostMessageW(hwnd,0x201,1,point);U.PostMessageW(hwnd,0x202,0,point)
            message_log.append(["pointer",xx,yy])
        def snap(label,expect,selected=None):
            time.sleep(.28)
            count=len(list(dest.glob("[0-9]*.json")))
            key(0x7b)
            for _ in range(60):
                paths=sorted(dest.glob("[0-9]*.json"))
                if len(paths)>count and paths[-1].stat().st_size:break
                time.sleep(.05)
            else:raise RuntimeError("Capture missing at "+label)
            state=json.loads(paths[-1].read_text());assert state["case"]==expect,(label,state["case"])
            if selected is not None:assert state["selected"]==selected,(label,state["selected"])
            if record:time.sleep(1.05)
            return state
        time.sleep(.6);snap("normal","A")
        key(0x32);snap("limited","B")
        key(0x33);snap("offline","C")
        ax,ay=anchor("oblique","r_el_link",69,283,338,427)
        click(ax,ay);time.sleep(.07);snap("pick arm","C","r_el_link");time.sleep(.55)
        click(1140,530);snap("pick 04","C","fin4")
        click(1020,37);assert snap("frame","C","")["page"]=="structure"
        click(921,37);snap("overview","C","")
        key(0x34);snap("restore","D","")
        (dest/"windows-input.json").write_text(json.dumps({"client":[rc.right,rc.bottom],"messages":message_log},indent=2))
    finally:
        if hwnd:U.PostMessageW(hwnd,0x10,0,0)
        try:p.wait(timeout=6)
        except subprocess.TimeoutExpired:p.terminate();p.wait()
if __name__=="__main__":
    size=int(sys.argv[1]);run(size,Path(sys.argv[2]).resolve(),"--record" in sys.argv)
