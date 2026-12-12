"""Drive the training window through the HUD review sequence and log synchronized checkpoints."""
import argparse
from pathlib import Path
import time

from dev002_drive import Client, USER, click_panel


def wheel(g, detents):
    g.foreground()
    USER.keybd_event(0xA4, 0x38, 0, 0)
    try:
        for _ in range(abs(detents)):
            USER.mouse_event(0x800, 0, 0, 120 if detents > 0 else -120, 0)
            time.sleep(.06)
    finally:
        USER.keybd_event(0xA4, 0x38, 2, 0)


def run(g, quick):
    g.foreground()
    time.sleep(.6)
    g.shot("seat")
    g.edge("W", True)
    if quick:
        time.sleep(1.2)
        g.shot("forward")
        g.edge("W", False)
        return
    time.sleep(3.15)
    g.edge("W", False)
    g.shot("auto-brake")
    time.sleep(2.8)
    g.edge("W", True)
    time.sleep(3.15)
    g.edge("Shift", True)
    g.shot("manual-brake")
    time.sleep(2.3)
    g.edge("W", False)
    g.edge("Shift", False)
    wheel(g, -9)
    g.edge("W", True)
    time.sleep(3.4)
    g.shot("limit-15")
    wheel(g, -1)
    g.shot("lower-limit")
    time.sleep(1.0)
    g.key("Tab")
    g.edge("W",False)
    g.edge("Right",True)
    time.sleep(2.0)
    g.shot("velocity-left-edge")
    time.sleep(1.54)
    g.shot("quarter-turn")
    time.sleep(3.51)
    g.edge("Right",False)
    time.sleep(1.1)
    g.shot("about-face")
    g.key("N")
    g.shot("simple-coast")
    g.key("N","G","M")
    g.move_mouse(230,-14,steps=20)
    time.sleep(.6)
    g.click()
    g.shot("arm-limit-shot")
    g.key("F5","F6")
    g.hold(["A","Space"],.9)
    g.shot("faults")
    g.edge("V",True)
    g.shot("fault-details")
    g.edge("V",False)
    g.key("B","B","F7","Tab")
    g.shot("recoupled")
    g.mouse("right",True)
    g.move_mouse(-210,-52,steps=12)
    g.shot("free-look")
    g.mouse("right",False)
    g.edge("F",True)
    click_panel(g,1,.865,.92)
    time.sleep(.55)
    g.shot("touch")
    g.edge("F",False)
    time.sleep(1.0)


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out",type=Path)
    parser.add_argument("--project",type=Path)
    parser.add_argument("--exe",type=Path)
    parser.add_argument("--width",type=int,default=1920)
    parser.add_argument("--fps",type=int,default=60)
    parser.add_argument("--film",action="store_true",dest="tour")
    parser.add_argument("--quick",action="store_true")
    args=parser.parse_args()
    args.game_args=["--control-trace"]
    client=Client(args)
    try:
        run(client,args.quick)
    finally:
        client.close()
