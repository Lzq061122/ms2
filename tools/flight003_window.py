"""Run the FLIGHT-003 checks through the Windows training window."""
import argparse
from pathlib import Path
import time
from dev002_drive import Client, USER
from flight002_drive import wheel
from flight002a_window import optics


def middle(game, down):
    USER.PostMessageW(game.hwnd, 0x207 if down else 0x208, 16 if down else 0, (350 << 16) | 610)
    time.sleep(.05)


def flight(game, boost):
    game.key("G")  # Isolate the straight lane from incidental pointer input.
    wheel(game,9)
    assert game.shot("limit")["speed_limit"] == 1200
    if boost:
        game.edge("Shift",True)
        idle = game.shot("idle")
        assert idle["speed"] < .01 and idle["boost_input"]
    game.edge("W",True)
    for limit in [60,300,600,900,1199.99]:
        wait_speed(game,limit,True,boost)
        game.shot(str(limit))
    if boost:
        game.edge("X",True)
        game.shot("override")
        game.edge("Shift",False)
        game.edge("W",False)
        for limit in [1100,750,450,200,50,.18]:
            wait_speed(game,limit,False)
            game.shot("brake-"+str(limit))
        game.edge("X",False)
    else:
        game.key("Tab")
        game.edge("W",False)
        wheel(game,-2)
        time.sleep(1)
        game.shot("overspeed")


def wait_speed(game,goal,rising,boost=False):
    for _ in range(760):
        if game.proc.poll() is not None:
            raise RuntimeError("Window closed before checkpoint")
        state = game.state()
        if not state["focused"] or USER.GetForegroundWindow()!=game.hwnd:
            time.sleep(.3)
            continue
        if (state["speed"] >= goal) == rising:
            return
        # A focus loss cancels held keys. Only the external driver re-presses
        # them, after the actual test window returns to the foreground.
        if rising and not any(state["move_input"]):
            game.edge("W",True)
        if rising and boost and not state["boost_input"]:
            game.edge("Shift",False)
            game.edge("Shift",True)
        if not rising and not state["brake_input"]:
            game.edge("X",True)
        time.sleep(.2)
    raise TimeoutError(goal)


def aspect(game):
    from ctypes import wintypes, byref
    outer,inner=wintypes.RECT(),wintypes.RECT()
    USER.GetWindowRect(game.hwnd,byref(outer))
    USER.GetClientRect(game.hwnd,byref(inner))
    USER.SetWindowPos(game.hwnd,0,60,90,1440+outer.right-outer.left-inner.right,
                      1080+outer.bottom-outer.top-inner.bottom,0x0014)
    time.sleep(.6)
    game.key("M")
    assert game.shot("wide-bars")["window_pixels"] == [1440,1080]
    middle(game,True)
    time.sleep(.4)
    game.shot("zoom")
    game.move_mouse(20,0,steps=20)
    time.sleep(.55)
    game.shot("follow")
    game.move_mouse(-20,0,steps=20)
    time.sleep(.75)
    game.shot("follow-home")
    game.key("G")
    game.move_mouse(20,0,steps=20)
    time.sleep(.45)
    game.shot("gun")
    game.move_mouse(-20,0,steps=20)
    time.sleep(.4)
    game.shot("gun-home")
    game.move_mouse(510,0)
    time.sleep(.4)
    game.shot("edge")
    game.key("F6")
    game.click()
    time.sleep(.4)
    game.shot("arm-fault")
    game.key("F7")
    middle(game,False)
    time.sleep(.25)
    game.mouse("right",True)
    game.move_mouse(0,-280)
    time.sleep(.5)
    game.shot("up")
    game.mouse("right",False)


def systems(game):
    from dev002_device_checks import lose_focus
    game.shot("rest")
    middle(game,True)
    time.sleep(.25)
    assert game.shot("zoom")["zoom"] == 2
    game.key("G")
    game.mouse("right",True)
    game.click()
    time.sleep(.22)
    check=game.shot("right")
    assert check["zoom"]==1 and not check["shots"]
    game.mouse("right",False)
    time.sleep(.21)
    assert game.shot("resume")["zoom"]==2
    game.edge("F",True)
    time.sleep(.22)
    middle(game,False)
    middle(game,True)
    assert game.shot("screen")["zoom"]==1
    game.edge("F",False)
    middle(game,False)
    game.key("O")
    middle(game,True)
    middle(game,False)
    time.sleep(.23)
    assert game.shot("toggle")["zoom"]==2
    game.key("F3","F3")
    time.sleep(.21)
    assert game.shot("outside-cancel")["zoom"]==1
    game.key("O")
    middle(game,True)
    game.key("H","H")
    time.sleep(.3)
    assert game.shot("pause-cancel")["zoom"]==1
    middle(game,False)
    middle(game,True)
    time.sleep(.25)
    game.edge("W",True)
    lose_focus(game)
    game.edge("W",False)
    game.foreground()
    time.sleep(.4)
    lost=game.shot("focus-loss")
    assert lost["zoom"]==1 and not any(lost["move_input"])
    middle(game,False)
    game.key("N")
    game.shot("simple")


def maneuvers(game):
    game.key("Tab")
    game.edge("W",True)
    time.sleep(1.1)
    game.shot("normal")
    game.edge("Shift",True)
    try:
        time.sleep(1.1)
        game.shot("boost")
        game.key("F5")
        time.sleep(.46)
        game.shot("damage")
        game.key("F7")
    finally:
        game.edge("Shift",False)
    game.shot("released")
    game.edge("W",False)
    time.sleep(.6)
    game.shot("coast")
    game.edge("X",True)
    time.sleep(.6)
    game.shot("brake")
    game.edge("X",False)
    wheel(game,-25)
    game.shot("zero")
    wheel(game,1)
    game.shot("fine")
    game.key("F3")
    game.hold(["W","Shift","A"],1.1)
    game.key("F3")
    game.shot("mixed")


def hands(game):
    game.shot("one")
    game.key("U")
    game.click()
    assert game.shot("setting")["shots"]==0
    time.sleep(.64)
    assert game.shot("two")["ready"]
    game.click()
    game.shot("recoil")
    game.key("M","G")
    for x,y in [(140,0),(-280,0),(140,-160),(0,320),(0,-160)]:
        game.move_mouse(x,y)
        time.sleep(.25)
        game.shot("dual-edge")
    game.key("U")
    time.sleep(.62)
    game.move_mouse(280,0)
    time.sleep(.33)
    game.shot("single-edge")
    game.key("U")
    time.sleep(.83)
    assert game.shot("constrained")["ready"]
    game.key("F6")
    time.sleep(.4)
    game.shot("fault")
    game.key("F7","T")
    time.sleep(1.16)
    game.shot("low")
    game.key("T")
    time.sleep(1.2)
    game.shot("raised")
    game.edge("W",True)
    time.sleep(.65)
    game.shot("drive")
    game.edge("X",True)
    time.sleep(.6)
    game.shot("stop")
    game.edge("W",False)
    game.edge("X",False)
    game.key("U")
    time.sleep(.73)
    game.shot("one-again")


def precision(game):
    from dev002_drive import target_practice
    if not game.state()["avionics"]["flight_hud"]["advanced"]:game.key("N")
    game.shot("normal")
    middle(game,True)
    game.shot("enter")
    time.sleep(.45)
    game.shot("focus")
    game.key("G")
    game.move_mouse(8,-4,steps=8)
    time.sleep(.55)
    game.shot("micro")
    game.move_mouse(-8,4,steps=8)
    time.sleep(.35)
    target_practice(game)
    game.shot("targets")
    middle(game,False)
    game.shot("exit")
    time.sleep(.45)
    game.shot("returned")
    game.key("U")
    time.sleep(.8)
    middle(game,True)
    time.sleep(.6)
    game.shot("two-zoom")
    game.click()
    for _ in range(3):
        middle(game,False)
        time.sleep(.28)
        middle(game,True)
        time.sleep(.28)
    middle(game,False)
    time.sleep(.42)
    game.shot("repeat")
    game.key("U")


def preview(game):
    game.shot("normal")
    middle(game,True)
    game.shot("enter")
    time.sleep(.25)
    game.shot("focus")
    game.click()
    middle(game,False)
    time.sleep(.35)
    game.shot("return")
    game.key("U")
    time.sleep(.64)
    game.shot("dual")
    middle(game,True)
    time.sleep(.29)
    game.shot("dual-focus")
    middle(game,False)
    game.key("U")
    time.sleep(.7)
    game.key("H")
    game.shot("help")
    game.key("H")


if __name__ == "__main__":
    p=argparse.ArgumentParser()
    p.add_argument("out",type=Path)
    p.add_argument("--exe",type=Path)
    p.add_argument("--project",type=Path)
    p.add_argument("--case",default="preview",choices=("preview","normal","boost","systems","hands","precision","maneuvers","aspect","optics"))
    p.add_argument("--tour",action="store_true")
    p.add_argument("--multi",action="store_true")
    p.add_argument("--width",type=int,default=1920)
    a=p.parse_args()
    a.fps=60
    a.game_args=["--control-trace"]
    if a.multi:a.game_args+=["--multiview","--grip-review"]
    game=Client(a)
    try:
        game.foreground()
        if a.case not in ("normal","boost"):time.sleep(.6)
        if a.case in ("normal","boost"):
            flight(game,a.case=="boost")
        elif a.case=="optics": optics(game,2)
        else: globals()[a.case](game)
    finally:
        if a.case=="boost" and game.proc.poll() is None:game.edge("Shift",False)
        game.close()
