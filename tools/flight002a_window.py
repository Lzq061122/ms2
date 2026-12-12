"""Exercise both performance profiles, the crown bearing and the high-speed HUD in the Windows player."""
import argparse
import math
import time
from pathlib import Path

from dev002_drive import Client, click_panel
from dev002_device_checks import await_state
from flight002_drive import wheel


def response(game, scale):
    initial = game.shot("neutral")
    assert initial["performance"] == scale and initial["speed_limit"] == scale*60
    game.key("M")
    game.move_mouse(80, 0, steps=1)
    time.sleep(1.6)
    follow = game.shot("follow")
    assert abs(follow["reference_forward"][0]) > .1, "first settled mouse motion was lost"
    game.key("G")
    game.move_mouse(-80, 0, steps=1)
    time.sleep(.65)
    game.shot("independent")
    game.mouse("right", True)
    game.move_mouse(0, -round(160/scale), steps=1)
    time.sleep(.6)
    game.shot("look")
    game.mouse("right", False)
    time.sleep(.85)
    game.shot("centered")
    game.key("F3")
    game.mouse("right", True)
    game.move_mouse(round(160/scale), 0, steps=1)
    time.sleep(.85)
    game.shot("orbit")
    game.mouse("right", False)
    game.key("F3")


def optics(game, scale):
    game.shot("neutral")
    game.mouse("right", True)
    for angle in (15, 30, 45, 60, 84):
        for _ in range(3):
            current = math.asin(-game.state()["seat_camera"]["basis"][2][1])+math.radians(18)
            delta = round((math.radians(angle)-current)/(.003*scale))
            if abs(delta) <= 1:
                break
            game.move_mouse(0, -delta, steps=min(12, abs(delta)))
            time.sleep(.37)
        game.shot("pitch-"+str(angle))
    game.mouse("right", False)
    time.sleep(1.0)
    game.shot("returned")
    game.key("G")
    game.mouse("right", True)
    game.move_mouse(-round(160/scale), -round(175/scale))
    time.sleep(.35)
    game.shot("left")
    game.move_mouse(round(320/scale), 0)
    time.sleep(.35)
    game.shot("right")
    game.mouse("right", False)
    time.sleep(1.0)
    game.shot("return-G")


def fast(game, scale):
    game.shot("seat")
    wheel(game, -25)
    assert game.shot("zero")["speed_limit"] == 0
    wheel(game, 48)
    assert game.shot("maximum")["speed_limit"] == 120*scale
    game.edge("W", True)
    for speed in (60, 120, 180, 240):
        if speed > 120*scale:
            break
        await_state(game, lambda s: s["speed"] >= speed-.1, "reach "+str(speed), timeout=16)
        game.shot("speed-"+str(speed))
    game.key("N")
    game.shot("compact")
    game.key("N")
    wheel(game, -6)
    state = game.shot("lowered")
    assert state["speed"] > state["speed_limit"]
    game.key("Tab")
    game.edge("W", False)
    game.key("G", "M")
    game.move_mouse(165, -15)
    game.click()
    game.shot("gun")
    game.edge("F", True)
    click_panel(game, 1, .865, .92)
    time.sleep(.64)
    game.shot("panel")
    game.edge("F", False)
    time.sleep(.65)
    game.edge("Right", True)
    time.sleep(1.55*2/scale)
    game.shot("edge")
    time.sleep(1.87*2/scale)
    game.edge("Right", False)
    time.sleep(.82)
    game.shot("back")
    game.edge("Shift", True)
    time.sleep(1.0)
    game.shot("active-brake")
    game.edge("Shift", False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--exe", type=Path, required=True)
    parser.add_argument("--case", choices=("response", "optics", "fast"), required=True)
    parser.add_argument("--film", action="store_true", dest="tour")
    parser.add_argument("--scale", type=int, choices=(1, 2), default=2)
    args = parser.parse_args()
    args.width, args.fps = 1920, 60
    args.game_args = ["--control-trace"]
    if args.scale == 1:
        args.game_args.append("--flight-1x")
    if args.case == "optics":
        args.game_args.append("--multiview")
    client = Client(args)
    try:
        client.foreground()
        time.sleep(.7)
        {"response":response, "optics":optics, "fast":fast}[args.case](client, args.scale)
    finally:
        client.close()
