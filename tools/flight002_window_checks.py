"""Check saved display choice, fine pointer motion, aspect ratios and aperture edges in the release player."""
import argparse
import ctypes
from ctypes import wintypes
from pathlib import Path
import time
from types import SimpleNamespace

from dev002_drive import Client, USER
from flight002_drive import wheel


def window(exe, root, name, fps, extra=()):
    return Client(SimpleNamespace(exe=exe, out=root/name, fps=fps, width=1920, tour=False,
                                  game_args=["--control-trace",*extra]))


def checks(exe, out):
    g=window(exe,out,"fine",90)
    try:
        g.foreground()
        time.sleep(1)
        g.shot("initial")
        g.move_mouse(16,0,steps=16,interval=.101)
        time.sleep(1)
        g.shot("sixteen-small-events")
        g.move_mouse(-16,0,steps=16,interval=.101)
        time.sleep(1)
        g.shot("small-reversal")
        g.move_mouse(480,15,steps=10)
        time.sleep(1.4)
        g.shot("fast-sweep")
        g.key("Tab")
        g.hold(["W"],1.8)
        g.hold(["D","Space"],1.5)
        g.shot("free-vector")
        g.mouse("right",True)
        g.move_mouse(0,210,steps=14)
        g.shot("masked-vector")
        g.mouse("right",False)
        g.key("N")
        assert not g.shot("saved-simple")["avionics"]["flight_hud"]["advanced"]
    finally:
        g.close()
    g=window(exe,out,"restart",60)
    try:
        g.foreground()
        entry=g.shot("simple-on-launch")
        assert not entry["avionics"]["flight_hud"]["advanced"]
        g.key("N")
        g.edge("F",True)
        wheel(g,-1)
        assert g.shot("panel-wheel-ignored")["speed_limit"]==entry["speed_limit"]
        g.edge("F",False)
        g.key("H")
        wheel(g,-1)
        g.key("H")
        assert g.state()["speed_limit"]==entry["speed_limit"]
        outer=wintypes.RECT()
        inner=wintypes.RECT()
        USER.GetWindowRect(g.hwnd,ctypes.byref(outer))
        USER.GetClientRect(g.hwnd,ctypes.byref(inner))
        USER.SetWindowPos(g.hwnd,0,60,90,1440+outer.right-outer.left-inner.right,
                          1080+outer.bottom-outer.top-inner.bottom,0x0014)
        time.sleep(.7)
        s=g.shot("4-by-3")
        assert s["window_pixels"]==[1440,1080] and s["avionics"]["flight_hud"]["advanced"]
        g.edge("W",True)
        time.sleep(.6)
        g.shot("4-by-3-moving")
        g.edge("W",False)
        g.edge("Q",True)
        time.sleep(4.3)
        g.shot("roll-beyond-90")
        g.edge("Q",False)
    finally:
        g.close()


def envelope(exe,out):
    g=window(exe,out,"envelope",60)
    try:
        g.foreground()
        g.shot("idle-start")
        time.sleep(20)
        g.shot("idle-end")
        g.hold(["W"],.35)
        g.shot("short-release")
        time.sleep(.7)
        g.hold(["S","A","Ctrl"],.7)
        g.shot("three-axis-reverse")
        time.sleep(1.1)
        g.hold(["PgUp"],4.85)
        time.sleep(.55)
        g.shot("near-vertical")
        g.hold(["PgUp"],.5)
        g.shot("past-vertical")
        wheel(g,-26)
        g.hold(["W"],.5)
        g.shot("zero-limit")
        wheel(g,30)
        g.shot("max-limit")
    finally:
        g.close()
    g=window(exe,out,"baseline-switch",60,["--flight-001a"])
    try:
        g.foreground()
        s=g.shot("001a-mode")
        assert not s["ms_ifcs"] and s["airframe"]=="RX-93"
        g.hold(["W"],.37)
        g.shot("001a-short")
    finally:
        g.close()


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out",type=Path)
    parser.add_argument("--exe",type=Path,required=True)
    parser.add_argument("--envelope",action="store_true")
    args=parser.parse_args()
    (envelope if args.envelope else checks)(args.exe,args.out)
