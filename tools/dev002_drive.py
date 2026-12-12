"""Drive the normal Windows game client with keyboard and pointer messages, then inspect its telemetry."""
import argparse
import ctypes
from ctypes import wintypes
import json
import math
import os
from pathlib import Path
import subprocess
import time

ROOT=Path(__file__).resolve().parents[1]
ENGINE=os.environ.get("REGZ_V2_GODOT","E:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe")
USER=ctypes.windll.user32
USER.SetProcessDPIAware()
ENUM=ctypes.WINFUNCTYPE(wintypes.BOOL,wintypes.HWND,wintypes.LPARAM)
KEYS={"Esc":27,"Tab":9,"Enter":13,"Back":8,"Del":46,"Up":38,"Down":40,"Left":37,"Right":39,"PgUp":33,"PgDn":34,"Space":32,"Ctrl":17,"Shift":16,**{"F"+str(i):111+i for i in range(1,13)}}

class Client:
    def __init__(self,a):
        self.out=a.out.resolve()
        self.out.mkdir(parents=True,exist_ok=False)
        self.index=0
        self.width=a.width
        self.marks=[]
        project=getattr(a,"project",None) or (ROOT/"game")
        launch=[str(a.exe.resolve())] if a.exe else [ENGINE,"--path",str(project)]
        launch+=["--resolution",f"{a.width}x{a.width*9//16}","--position","60,90","--max-fps",str(getattr(a,"fps",90)),"--log-file",str(self.out/"game.log"),"--","--proof="+str(self.out)]
        if a.tour:launch.append("--film")
        launch.extend(getattr(a,"game_args",[]))
        self.proc=subprocess.Popen(launch,creationflags=subprocess.CREATE_NO_WINDOW)
        self.hwnd=None
        @ENUM
        def find(h,_):
            pid=wintypes.DWORD()
            USER.GetWindowThreadProcessId(h,ctypes.byref(pid))
            if pid.value==self.proc.pid and USER.IsWindowVisible(h):
                r=wintypes.RECT()
                USER.GetClientRect(h,ctypes.byref(r))
                if r.right>=480:self.hwnd=h
            return True
        for _ in range(220):
            USER.EnumWindows(find,0)
            path=self.out/"states.jsonl"
            if self.hwnd and path.exists() and path.stat().st_size:break
            if self.proc.poll() is not None:break
            time.sleep(.07)
        else:
            self.proc.terminate()
            raise RuntimeError("Normal game did not start. Inspect "+str(self.out/"game.log"))
        assert self.hwnd and path.exists(),self.out
        time.sleep(.4)
    def foreground(self):
        caller=ctypes.windll.kernel32.GetCurrentThreadId()
        for _ in range(6):
            if USER.GetForegroundWindow()==self.hwnd:break
            foreground=USER.GetWindowThreadProcessId(USER.GetForegroundWindow(),None)
            joined=bool(foreground and foreground!=caller and USER.AttachThreadInput(caller,foreground,True))
            try:
                USER.BringWindowToTop(self.hwnd)
                USER.SetForegroundWindow(self.hwnd)
            finally:
                if joined:USER.AttachThreadInput(caller,foreground,False)
            time.sleep(.08)
        if USER.GetForegroundWindow()!=self.hwnd:
            raise RuntimeError("Windows did not grant foreground focus to the training window")
    def edge(self,key,pressed):
        if key=="Shift":
            if pressed:
                self.foreground()
            # Windows tracks the two Shift keys outside the window message queue.
            USER.keybd_event(0xA0,0x2A,0 if pressed else 2,0)
            time.sleep(.07)
            return
        v=KEYS.get(key)
        if v is None:v=ord(key)
        scan=USER.MapVirtualKeyW(v,0)
        flags=1|(scan<<16)
        USER.PostMessageW(self.hwnd,0x100 if pressed else 0x101,v,flags if pressed else flags|0xc0000000)
        time.sleep(.05)
    def key(self,*keys):
        for key in keys:self.edge(key,True);self.edge(key,False)
    def hold(self,keys,duration):
        for key in keys:self.edge(key,True)
        time.sleep(duration)
        for key in reversed(keys):self.edge(key,False)
    def mouse(self,button,pressed,point=(640,360),canvas=(1280,720)):
        r=wintypes.RECT()
        USER.GetClientRect(self.hwnd,ctypes.byref(r))
        x,y=round(point[0]*r.right/canvas[0]),round(point[1]*r.bottom/canvas[1])
        dest=(x&65535)|((y&65535)<<16)
        msg=(0x201 if pressed else 0x202) if button=="left" else (0x204 if pressed else 0x205)
        USER.PostMessageW(self.hwnd,msg,(1 if button=="left" else 2) if pressed else 0,dest)
        time.sleep(.06)
    def click(self,point=(640,360),canvas=(1280,720)):
        self.mouse("left",True,point,canvas)
        self.mouse("left",False,point,canvas)
    def move_mouse(self,dx,dy,steps=12,interval=.025):
        """Send relative mouse motion to the captured game window with the Windows mouse driver."""
        if USER.GetForegroundWindow()!=self.hwnd:
            raise RuntimeError("Relative mouse movement requires the game window in foreground")
        sent_x=sent_y=0
        for step in range(1,steps+1):
            x,y=round(dx*step/steps),round(dy*step/steps)
            USER.mouse_event(1,x-sent_x,y-sent_y,0,0)
            sent_x,sent_y=x,y
            time.sleep(interval)
    def state(self):
        for _ in range(5):
            try:return json.loads((self.out/"states.jsonl").read_bytes().splitlines()[-1])
            except (ValueError,IndexError):time.sleep(.025)
        raise RuntimeError("No complete sample")
    def shot(self,name):
        self.index+=1
        self.key("F12")
        p=self.out/f"{self.index:03}.json"
        for _ in range(90):
            try:
                s = json.loads(p.read_text(encoding="utf-8"))
                break
            except (FileNotFoundError, json.JSONDecodeError):
                time.sleep(.035)
        else:
            raise RuntimeError("No complete viewport checkpoint " + name)
        self.marks.append({"name":name,"image":p.with_suffix(".png").name,"wall":s["wall"]})
        (self.out/"shots.json").write_text(json.dumps(self.marks,indent=2))
        return s
    def close(self):
        try:
            self.key("F11")
            self.proc.wait(timeout=12)
        except subprocess.TimeoutExpired:
            self.proc.terminate()
            raise
        log=(self.out/"game.log").read_text(errors="replace")
        assert "SCRIPT ERROR" not in log and "ERROR:" not in log,log[-3500:]

def click_panel(g,slot,u,v):
    s=g.state()
    a,b,c,d=s["panel_pixels"][slot]
    xy=[(1-v)*((1-u)*a[k]+u*b[k])+v*((1-u)*d[k]+u*c[k]) for k in range(2)]
    g.click(xy,s["canvas_size"])

def initial(g):
    g.shot("seat")
    g.key("H");time.sleep(.2);g.shot("card");g.key("H")
    g.click();time.sleep(.4);g.shot("first-pulse")
    g.key("F5","F6");g.edge("V",True);time.sleep(.2);g.shot("fault-loan");g.edge("V",False)
    g.key("F7","F3");time.sleep(.15);g.shot("exterior")
    g.key("F3")
    for name in ["side","hands","pedals","front","top"]:
        g.key("F4");time.sleep(.12);g.shot(name)
    g.key("F4","R");time.sleep(.22);g.shot("reaching");time.sleep(.65);g.shot("contact")
    g.key("X","1");g.edge("F",True);click_panel(g,1,.87,.92);time.sleep(.52);g.shot("point");g.edge("F",False)

def target_practice(g):
    g.click()
    time.sleep(.5)
    assert "SILT-2" in g.state()["task_hits"], "The default gun did not hit the static ring"
    g.key("Z","2","Down","Enter")
    time.sleep(.25)
    assert g.state()["reference_id"]=="KITE-7"
    for _ in range(8):
        s=g.state()
        if s["lock_id"]=="KITE-7":
            time.sleep(.36)
            g.click()
            time.sleep(.45)
            if "KITE-7" in g.state()["task_hits"]:return
        moving=next(c for c in s["contacts"] if c["id"]=="KITE-7")
        # The shooter reads the same current contact as the plot and uses ordinary aim keys.
        if moving["state"]=="LIVE":
            x,y,z=moving["position"]
            mx,my,mz=s["muzzle_position"]
            yaw=-math.atan2(x-mx,mz-z)
            aim=s["aim_direction"]
            err=math.remainder(yaw-math.atan2(-aim[0],-aim[2]),math.tau)
            if abs(err)>.018:g.hold(["L" if err<0 else "J"],max(.015,min(.29,abs(err)/.46-.05)))
        time.sleep(.21)
    raise AssertionError("Moving target remained unhit")

def check(g):
    target_practice(g)
    g.shot("both-targets")
    g.key("Tab");g.hold(["W"],.63)
    time.sleep(.32);first=g.shot("drift-start")
    time.sleep(.48);last=g.shot("drift-end")
    assert first["speed"]>2 and abs(last["speed"]-first["speed"])<.2
    g.hold(["Shift"],1.45);g.key("Tab")
    time.sleep(.85);assert not g.shot("braked")["brake_input"]
    for key in ["PgUp","Right","Q"]:
        g.edge(key,True);time.sleep(.29);g.shot(key);g.edge(key,False)
    g.key("F5","F6");g.edge("V",True);g.shot("fault-loan");g.edge("V",False)
    g.key("F7");g.shot("restored")

def tour(g):
    # Times are wall-clock. The window runs freely at its own render rate throughout.
    start=time.monotonic()
    def at(seconds):
        time.sleep(max(0,start+seconds-time.monotonic()))
    g.shot("seat")
    at(2);g.key("H")
    at(8);g.key("H")
    at(10);target_practice(g);g.shot("targets-complete")
    at(17);g.key("M");g.shot("precision")
    at(20);g.key("M","X","1","Down","Enter");g.shot("component-detail")
    at(24);g.key("F5","F6")
    at(26);g.edge("V",True);g.shot("fault-loan")
    at(30);g.edge("V",False);g.shot("returned-detail")
    at(33);g.key("F7","Back")
    at(36);g.edge("F",True);click_panel(g,1,.86,.91);time.sleep(.16);g.shot("reaching")
    at(39);g.shot("touch");g.edge("F",False)
    at(42);g.key("F9");time.sleep(1.25);g.shot("lost")
    at(46);g.key("Z","2","Up","Enter","F9")
    at(49);g.mouse("right",True);g.hold(["I"],.45);g.shot("independent-look")
    g.edge("Y",True);time.sleep(.52);g.shot("sight-query");g.edge("Y",False)
    at(53);g.mouse("right",False)
    at(55);g.key("X","4");g.edge("V",True);g.shot("flight-loan")
    at(59);g.edge("V",False)
    at(61);g.key("Tab");g.hold(["W"],.75);g.shot("free-drift")
    at(65);g.edge("Shift",True);time.sleep(.26);g.shot("manual-brake");g.edge("Shift",False)
    g.key("Tab");time.sleep(.3);assert not g.state()["brake_input"]
    at(70);g.key("F3");g.shot("exterior")
    at(73);g.mouse("right",True);g.hold(["J"],2.25);g.mouse("right",False)
    at(78);g.edge("D",True);time.sleep(.39);g.shot("lateral");g.edge("D",False)
    at(82);g.hold(["Space","Right"],.60);g.click()
    at(86);g.hold(["Q","PgUp"],.59);g.click()
    at(90);g.key("F5","F6");g.edge("W",True);time.sleep(.48);g.shot("damaged-exterior");g.edge("W",False)
    at(94);g.key("F7");g.hold(["S","E"],.70)
    at(98);g.key("F3","F4");g.shot("side")
    at(101);g.key("F4");g.edge("W",True);time.sleep(.32);g.shot("left-controller");g.edge("W",False)
    at(104);g.edge("PgDn",True);time.sleep(.30);g.shot("right-controller");g.edge("PgDn",False)
    at(107);g.key("F4");g.edge("Q",True);time.sleep(.32);pedal=g.shot("pedals");g.edge("Q",False)
    assert math.dist(pedal["cabin"]["left_pedal_m"],pedal["cabin"]["right_pedal_m"])>.01
    at(110);rest=g.shot("pedals-rest");assert max(map(abs,rest["cabin"]["right_pedal_m"]))<.001 and not rest["brake_input"];g.key("F4");g.shot("front")
    at(114);g.key("F4");g.shot("overhead")
    at(117);g.key("F4","X","1");g.shot("cockpit-return")
    at(120);g.hold(["Ctrl","A"],.48)
    at(124);g.key("R");time.sleep(.45);g.shot("automatic-contact")
    at(128);g.key("X","1");g.shot("end")
    at(130)

def run(a):
    g=Client(a)
    try:
        if a.tour:tour(g)
        elif a.check:check(g)
        else:initial(g)
    finally:g.close()

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("out",type=Path)
    parser.add_argument("--width",type=int,default=1920)
    parser.add_argument("--exe",type=Path)
    parser.add_argument("--tour",action="store_true")
    parser.add_argument("--check",action="store_true")
    run(parser.parse_args())
