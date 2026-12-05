"""Run the ordinary Godot window, issue native Windows inputs, assert scenario checkpoints."""
import argparse
import ctypes
from ctypes import wintypes
import json
import os
from pathlib import Path
import subprocess
import time
import math

ROOT = Path(__file__).resolve().parents[1]
ENGINE = os.getenv("REGZ_V2_GODOT", "E:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe")
U = ctypes.windll.user32
U.SetProcessDPIAware()
ENUM = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
VK = {"F5":116, "F12":123, "Esc":27, "Enter":13, "Down":40, "Up":38, "Back":8, "Tab":9, "Right":39, "Left":37, "Del":46}
def keycode(k):
    return VK[k] if k in VK else ord(k)

class Flight:
    def __init__(self, out, width, movie):
        self.out=out
        out.mkdir(exist_ok=False,parents=True)
        self.n=0
        self.metrics=[]
        self.strokes=[]
        self.hwnd=None
        argv=[ENGINE,"--path",str(ROOT),"--resolution",f"{width}x{width*5//8}","--position","10,25","--log-file",str(out/"runtime.log"),"--","--proof="+str(out)]
        if movie:argv.append("--frames="+str(out/"frames"))
        self.p=subprocess.Popen(argv,creationflags=subprocess.CREATE_NO_WINDOW)
        @ENUM
        def window(h,_):
            pid=wintypes.DWORD()
            U.GetWindowThreadProcessId(h,ctypes.byref(pid))
            rect=wintypes.RECT()
            U.GetClientRect(h,ctypes.byref(rect))
            if pid.value==self.p.pid and rect.right>=400 and U.IsWindowVisible(h):
                self.hwnd=h
                self.rect=rect
            return True
        for _ in range(160):
            U.EnumWindows(window,0)
            if self.hwnd and (out/"inputs.jsonl").exists():break
            time.sleep(.05)
        else:
            self.p.terminate()
            raise RuntimeError("Interactive client did not start; inspect runtime.log")
        self.slow=movie
        time.sleep(.4)
    def edge(self,k,down):
        v=keycode(k)
        flags=1|(U.MapVirtualKeyW(v,0)<<16)
        U.PostMessageW(self.hwnd,0x100 if down else 0x101,v,flags if down else flags|0xc0000000)
        self.strokes.append(k+("+" if down else "-"))
        time.sleep(.11 if self.slow else .045)
    def key(self,*keys):
        for k in keys:
            self.edge(k,True)
            self.edge(k,False)
    def click(self,x,y):
        point=round(x*self.rect.right/1440)|(round(y*self.rect.bottom/900)<<16)
        U.PostMessageW(self.hwnd,0x200,0,point)
        U.PostMessageW(self.hwnd,0x201,1,point)
        U.PostMessageW(self.hwnd,0x202,0,point)
        self.strokes.append("click")
        time.sleep(.12)
    def panel(self,slot,x,y):
        angle,scale,ox,oy=[(.06,.823,32,457),(0,1.025,474,438),(-.06,.823,1016,481)][slot]
        self.click(ox+scale*(x*math.cos(angle)-y*math.sin(angle)),oy+scale*(x*math.sin(angle)+y*math.cos(angle)))
    def snap(self,name,**want):
        self.n+=1
        v=VK["F12"]
        for msg in [0x100,0x101]:
            U.PostMessageW(self.hwnd,msg,v,1|(U.MapVirtualKeyW(v,0)<<16)|(0xc0000000 if msg==0x101 else 0))
        p=self.out/f"{self.n:02}.json"
        for _ in range(120):
            if p.exists() and p.stat().st_size:break
            time.sleep(.025)
        else:raise RuntimeError(f"Missing screenshot {name}")
        state=json.loads(p.read_text())
        for k,val in want.items():
            assert state[k]==val,(name,k,state[k],val)
        with (self.out/"shots.tsv").open("a",encoding="utf8") as stream:
            stream.write(f"{self.n:02}\t{name}\n")
        if self.slow:time.sleep(.52)
        return state
    def begin(self):
        self.strokes=[]
        self.t0=time.perf_counter()
        self.line0=len((self.out/"inputs.jsonl").read_text().splitlines())
    def end(self,name):
        raw=[json.loads(l) for l in (self.out/"inputs.jsonl").read_text().splitlines()]
        prev=raw[self.line0-1] if self.line0 else None
        switches=0
        overlays=0
        for step in raw[self.line0:]:
            if prev:
                switches+=sum(a!=b for a,b in zip(step["pages"],prev["pages"]))+sum(a!=b for a,b in zip(step["detail"],prev["detail"]))
                overlays+=step["borrow"]!=prev["borrow"]
            prev=step
        self.metrics.append(dict(task=name,actions=sum(s.endswith("+") or s=="click" for s in self.strokes),edges=self.strokes.copy(),page_transitions=switches,borrow_transitions=overlays,script_wall_s=round(time.perf_counter()-self.t0,3)))
    def close(self):
        (self.out/"metrics.json").write_text(json.dumps(self.metrics,indent=2))
        U.PostMessageW(self.hwnd,0x10,0,0)
        try:self.p.wait(5)
        except subprocess.TimeoutExpired:self.p.terminate();self.p.wait()
        log=(self.out/"runtime.log").read_text(errors="replace")
        assert "SCRIPT ERROR" not in log and "ERROR:" not in log,log[-2000:]

def tour(f,assist):
    if not assist:f.key("F5")
    f.begin()
    f.snap("normal",fixture="A",resources=[96,88,43],assist=assist,drive=0)
    f.end("01 normal read")
    f.key("6")
    f.snap("limited",right_arm_pct=62,fin04="ok")
    f.key("7")
    f.snap("split-fault",right_arm_pct=0,fin04="failed")
    f.begin()
    if assist:
        f.edge("V",True)
        f.snap("fault-proof",borrow=True,focus=1,pages=[1,0,2])
        f.edge("V",False)
    else:
        f.key("Enter")
        f.snap("arm-proof",detail=[False,True,False])
        f.key("Back","Down","Enter")
        s=f.snap("remote-proof",detail=[False,True,False])
        assert s["rows"][1][0]==1
        f.key("Back","Up")
    f.snap("driving-again",focus=1,borrow=False,detail=[False]*3)
    f.end("02 read both causes and restore")
    f.key("8")
    f.snap("restored",fixture="D",right_arm_pct=100,fin04="ok")
    f.begin()
    if assist:
        f.edge("G",True)
        f.snap("identity-preview",preview="KITE-7",assigned="")
        f.edge("G",False)
    else:
        f.edge("F",True)
        f.panel(0,325,203)
        f.edge("F",False)
    f.snap("identity-confirmed",assigned="KITE-7")
    f.end("03a select visible beacon")
    f.begin()
    f.key("U")
    f.snap("prediction",contacts={"SILT-2":"COAST","KITE-7":"COAST"},assigned="KITE-7")
    time.sleep(2.75)
    f.snap("track-lost",contacts={"SILT-2":"LOST","KITE-7":"LOST"},assigned="KITE-7")
    f.key("U")
    f.snap("feed-returned",contacts={"SILT-2":"LIVE","KITE-7":"LIVE"})
    f.end("03b interrupt and restore feed")
    f.begin()
    f.key("L")
    f.snap("single-coast",contacts={"SILT-2":"LIVE","KITE-7":"COAST"})
    time.sleep(2.75)
    f.snap("single-loss",assigned="KITE-7",contacts={"SILT-2":"LIVE","KITE-7":"LOST"})
    f.key("Z","2")
    f.edge("F",True)
    f.panel(0,310,205)
    f.snap("stale-row-rejected",assigned="KITE-7")
    f.panel(0,310,115)
    f.edge("F",False)
    f.snap("manual-reassignment",assigned="SILT-2")
    f.key("L")
    f.snap("no-auto-swap",assigned="SILT-2",contacts={"SILT-2":"LIVE","KITE-7":"LIVE"})
    f.end("03c only selected contact lost; recover by reassigning")
    f.key("Down","Enter")
    f.key("X","2","Down")
    before=f.snap("central-context")
    f.begin()
    f.key("C","1","3","X")
    after=f.snap("central-preserved",focus=1,pages=[1,1,2])
    assert after["rows"][1]==before["rows"][1] and after["assigned"]==before["assigned"]
    f.end("04 side page round trip")
    f.key("7")
    f.begin()
    if assist:
        f.edge("V",True)
        f.key("G","2","Esc")
        f.edge("V",False)
        f.snap("borrow-cancelled",borrow=False,preview="",assigned="KITE-7",pages=[1,1,2])
        f.edge("G",True)
        f.key("Esc")
        f.edge("G",False)
        f.edge("G",True)
        f.key("U")
        f.edge("G",False)
    else:
        f.key("U","Enter")
    f.snap("lost-input-rejected",assigned="KITE-7",preview="")
    f.key("8","U")
    f.snap("fault-cleared",fixture="D",fin04="ok",right_arm_pct=100)
    f.end("05 conflicts and recovery")
    if assist:
        f.key("Del")
        f.edge("G",True)
        f.edge("Right",True)
        time.sleep(.45)
        f.edge("Right",False)
        f.edge("G",False)
        s=f.snap("left-gate-rejected",assigned="",preview="")
        assert s["yaw"]>4
        f.edge("V",True)
        U.ShowWindow(f.hwnd,6)  # Real minimize/restore, not a posted focus notification.
        time.sleep(.35)
        U.ShowWindow(f.hwnd,9)
        time.sleep(.32)
        f.snap("focus-loss-before-release",borrow=False,preview="",pointer=False)
        assert any(json.loads(l)["input"]=="focus out" for l in (f.out/"inputs.jsonl").read_text().splitlines())
        f.edge("V",False)
        f.key("W")
        s=f.snap("drive-input",drive=10)
        assert s["position_m"][1]>0
    if assist:
        f.key("Z","2","Down","X")
        original=f.snap("left-context-before")
        f.edge("V",True)
        f.edge("Left",True)
        time.sleep(.27)
        f.edge("Left",False)
        loan=f.snap("steer-during-loan",borrow=True)
        assert abs(loan["yaw"]-original["yaw"])>3
        f.edge("V",False)
        recovered=f.snap("left-context-returned",borrow=False)
        assert all(original[k]==recovered[k] for k in ["pages","rows","focus","detail","assigned"])
    f.key("X","1","7","Tab")
    f.snap("instrument-close",zoom=True)

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("directory",type=Path)
    p.add_argument("--width",type=int,default=1440)
    p.add_argument("--direct",action="store_true")
    p.add_argument("--movie",action="store_true")
    a=p.parse_args()
    flight=Flight(a.directory.resolve(),a.width,a.movie)
    try:tour(flight,not a.direct)
    finally:flight.close()

