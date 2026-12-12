"""Exercise the packaged RX-93 through its normal Windows window and record wall-time evidence."""
import argparse
import json
import math
from pathlib import Path
import time

from dev002_device_checks import await_state
from dev002_drive import Client, click_panel, target_practice
from flight001_pointer_drive import angle


def run(g):
    g.foreground()
    ready = g.shot("rx93-ready")
    assert ready["airframe"] == "RX-93", ready.get("airframe")
    assert len(ready["thrusters"]) == 14
    g.key("G")
    target_practice(g)
    targets = g.shot("both-targets")
    g.key("G")
    initial = g.shot("forward-start")
    g.hold(["W"], 3.3)
    straight = g.shot("forward")
    assert straight["position"][2] < initial["position"][2] - 21
    assert abs(straight["position"][0] - initial["position"][0]) < .08
    assert abs(straight["position"][1] - initial["position"][1]) < .08
    assert angle(initial["hull_forward"], straight["hull_forward"]) < .10

    brake = "X" if "boost_input" in ready else "Shift"
    g.edge(brake, True)
    stopped = await_state(g, lambda s: s["speed"] < .9, "brake after W", timeout=14)
    g.edge(brake, False)
    looked_from = g.state()
    g.mouse("right", True)
    g.move_mouse(-185, -30)
    time.sleep(.35)
    looked = g.shot("free-look")
    assert looked["look"] and angle(looked_from["hull_forward"], looked["hull_forward"]) < .1
    g.mouse("right", False)
    g.move_mouse(167, -48)
    time.sleep(2.0)
    follow = g.shot("mouse-changed-heading")
    assert angle(looked["reference_forward"], follow["reference_forward"]) > 10
    assert angle(looked["hull_forward"], follow["hull_forward"]) > 10
    g.key("M","G")
    before_aim = g.shot("gun-mode")
    g.key("Tab")
    g.edge("W", True)
    g.move_mouse(-160, 32)
    time.sleep(1.35)
    while_aiming = g.shot("side-aim-while-advancing")
    g.edge("W", False)
    assert while_aiming["independent_aim"]
    assert angle(before_aim["reference_forward"], while_aiming["reference_forward"]) < .05
    assert angle(before_aim["muzzle_direction"], while_aiming["muzzle_direction"]) > 8
    g.click()
    await_state(g, lambda s: s["shots"] > targets["shots"], "independent gun fired", timeout=3)

    time.sleep(.4)
    coast = g.shot("coast")
    time.sleep(.7)
    later = g.shot("coast-same-velocity")
    assert not coast["coupled"] and math.dist(coast["velocity"], later["velocity"]) < .08
    g.hold(["D"],1.0)
    strafe = g.shot("strafe")
    assert math.dist(strafe["velocity"], later["velocity"]) > .8
    g.edge(brake,True)
    await_state(g, lambda s: s["speed"] < .9,"brake after strafe",timeout=14)
    g.edge(brake,False)
    g.key("Tab","F3")
    exterior = g.shot("external-stowed-funnels")
    assert exterior["exterior"]
    g.mouse("right", True)
    g.move_mouse(-820,10,steps=48,interval=.034)
    g.mouse("right", False)
    time.sleep(.8)
    g.shot("external-frontal")
    g.mouse("right", True)
    g.move_mouse(340,20,steps=20,interval=.031)
    g.mouse("right", False)
    time.sleep(.45)
    g.edge("W",True)
    time.sleep(.62)
    burn = g.shot("external-burn")
    assert max(jet["actual_force"] for jet in burn["thrusters"]) > 10000
    g.edge("W",False)
    time.sleep(.52)
    g.shot("external-brake")
    time.sleep(.85)
    g.key("F3","F5","F6")
    fault = g.shot("cabin-faults")
    assert not fault["exterior"] and fault["thruster_fault"] and fault["arm_fault"]
    assert math.degrees(fault["aim_limit"]) < 7.1
    g.edge("W",True)
    time.sleep(.66)
    damaged = g.shot("damaged-advance")
    g.edge("W",False)
    assert damaged["speed"] > 1.4 and damaged["thrusters"][0]["health"] < .2
    g.key("B","B","F7")
    before_touch = g.state()["avionics"]["contact_count"]
    g.edge("F",True)
    click_panel(g,1,.875,.92)
    touched = await_state(g,lambda s:s["avionics"]["contact_count"] > before_touch,"physical screen touch",timeout=4)
    g.edge("F",False)
    time.sleep(.7)
    g.shot("restored")
    return {
        "airframe": ready["airframe"], "targets": targets["task_hits"],
        "pure_forward_displacement_m": [b-a for a,b in zip(initial["position"],straight["position"])],
        "pure_forward_after_release_speed_mps": straight["speed"],
        "pure_forward_hull_change_deg": angle(initial["hull_forward"], straight["hull_forward"]),
        "active_brake_speed_mps": stopped["speed"],
        "follow_mouse_heading_deg": angle(looked["reference_forward"],follow["reference_forward"]),
        "independent_reference_change_deg": angle(before_aim["reference_forward"],while_aiming["reference_forward"]),
        "independent_muzzle_change_deg": angle(before_aim["muzzle_direction"],while_aiming["muzzle_direction"]),
        "coast_velocity_change_mps": math.dist(coast["velocity"],later["velocity"]),
        "strafe_velocity_change_mps": math.dist(strafe["velocity"],later["velocity"]),
        "failed_thrust_capacity_percent": fault["components"][1]["value"],
        "arm_limit_deg": math.degrees(fault["aim_limit"]),
        "screen_touch_count": touched["avionics"]["contact_count"],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--exe", type=Path, required=True)
    parser.add_argument("--film", action="store_true")
    args = parser.parse_args()
    args.width, args.fps, args.tour = 1920, 90, args.film
    g = Client(args)
    try:
        result = run(g)
    finally:
        g.close()
    (args.out/"checks.json").write_text(json.dumps(result,indent=2),encoding="utf-8")
    print(json.dumps(result,indent=2))


if __name__ == "__main__":
    main()
