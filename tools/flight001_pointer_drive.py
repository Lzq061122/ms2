"""Normal-clock Windows play and quantitative checks for the two mouse modes."""
import argparse
import json
import math
import time
from pathlib import Path

from dev002_drive import Client
from dev002_device_checks import lose_focus, await_state


def angle(a, b):
    dot = sum(x*y for x, y in zip(a, b))/(math.hypot(*a)*math.hypot(*b))
    return math.degrees(math.acos(max(-1., min(1., dot))))


def sensor_axis(s):
    return [-v for v in s["sensor"]["basis"][2]]


def require(value, label, actual):
    if not value:
        raise AssertionError(f"{label}: {actual}")


def matched_trial(g, independent):
    # The same physical mouse travel, translation and timing are used for both fresh starts.
    g.foreground()
    g.key("M")
    if independent:
        g.key("G")
    time.sleep(.55)
    entry = g.shot("begin")
    assert entry["independent_aim"] == independent
    g.edge("W", True)
    time.sleep(.25)
    g.move_mouse(168,-60,steps=14,interval=.024)
    during = g.shot("mouse-and-W")
    time.sleep(.48)
    g.edge("W", False)
    settle = g.shot("release-W")
    time.sleep(1.6)
    final = g.shot("settled")
    rows = {"reference_degrees":angle(entry["reference_forward"],final["reference_forward"]),
            "hull_degrees":angle(entry["hull_forward"],final["hull_forward"]),
            "muzzle_degrees":angle(entry["muzzle_direction"],final["muzzle_direction"]),
            "sensor_degrees":angle(sensor_axis(entry),sensor_axis(final)),
            "transient_hull_degrees":angle(entry["hull_forward"],during["hull_forward"]),
            "transient_sensor_degrees":angle(sensor_axis(entry),sensor_axis(during)),
            "travel_speed":settle["speed"],"mode":independent}
    require(rows["travel_speed"]>10,"translation stayed active",rows)
    if independent:
        require(rows["reference_degrees"]<.05 and rows["hull_degrees"]<.18,"gun motion steered hull",rows)
        require(rows["sensor_degrees"]<.7 and rows["muzzle_degrees"]>10,"head versus arm separation",rows)
    else:
        require(rows["reference_degrees"]>12 and rows["hull_degrees"]>12,"mouse steering",rows)
        require(rows["transient_hull_degrees"]<rows["reference_degrees"]-1,"finite hull follow",rows)
        require(rows["sensor_degrees"]>10,"crown followed",rows)
    return rows


def transitions(g):
    g.foreground()
    g.key("M")
    g.shot("follow-default")
    g.edge("W",True)
    g.move_mouse(-118,-55)
    g.shot("following")
    time.sleep(.65)
    g.edge("W",False)
    time.sleep(1.5)
    g.key("G")
    g.shot("entered-gun")
    g.key("Tab")
    g.edge("W",True)
    time.sleep(.65)
    g.edge("W",False)
    time.sleep(.7)
    before=g.shot("coast-before-aim")
    g.move_mouse(185,-30,steps=22,interval=.035)
    time.sleep(.45)
    side=g.shot("coast-side-aim")
    assert side["independent_aim"] and side["speed"]>10
    assert math.dist(side["velocity"],before["velocity"])<.12
    assert angle(before["reference_forward"],side["reference_forward"])<.03
    assert angle(before["hull_forward"],side["hull_forward"])<.12
    assert angle(sensor_axis(before),sensor_axis(side))<.8
    g.click()
    time.sleep(.24)
    firing=g.shot("side-fired")
    assert firing["shots"] == before["shots"]+1
    g.move_mouse(370,-45,steps=20)
    time.sleep(.45)
    limit=g.shot("healthy-limit")
    require(limit["aim_limited"],"healthy boundary",limit["aim_input"])
    g.edge("Shift",True)
    try:
        await_state(g,lambda s:s["brake_input"] and s["speed"]<1.,"held brake",4.)
    finally:
        g.edge("Shift",False)
    g.key("Tab","F6")
    time.sleep(.75)
    g.move_mouse(90,0)
    time.sleep(.3)
    damaged=g.shot("damaged-limit")
    assert damaged["aim_limited"] and damaged["arm_fault"]
    g.move_mouse(-32,0)
    time.sleep(.35)
    reverse=g.shot("inward-after-limit")
    inward=angle(damaged["muzzle_direction"],reverse["muzzle_direction"])
    require(inward>1,"first inward motion after saturation",inward)
    g.key("F7")
    time.sleep(.4)
    g.move_mouse(-116,16)
    time.sleep(.55)
    pre=g.shot("before-return")
    for _ in range(3):
        g.key("G","G")
    g.key("G")
    time.sleep(.55)
    post=g.shot("returned-follow-no-input")
    assert not post["independent_aim"]
    switch_jump=angle(pre["muzzle_direction"],post["muzzle_direction"])
    require(switch_jump<1.,"muzzle retained across toggles",switch_jump)
    assert angle(pre["reference_forward"],post["reference_forward"])<.05
    assert angle(sensor_axis(pre),sensor_axis(post))<.5
    assert post["shots"]==firing["shots"] and post["reference_id"]==pre["reference_id"]
    g.move_mouse(38,0)
    time.sleep(.8)
    resumed=g.shot("fresh-follow-input")
    require(angle(post["reference_forward"],resumed["reference_forward"])>1.,"fresh input steers",resumed["reference_forward"])
    g.key("G")
    g.hold(["Right","PgUp","Q"],.55)
    time.sleep(.9)
    keys=g.shot("active-attitude-in-gun")
    assert keys["independent_aim"]
    require(angle(resumed["reference_forward"],keys["reference_forward"])>6,"keyboard rotation retained",keys["reference_forward"])
    return {"coast_speed":side["speed"],"coast_velocity_delta":math.dist(side["velocity"],before["velocity"]),
            "coast_hull_degrees":angle(before["hull_forward"],side["hull_forward"]),
            "coast_sensor_degrees":angle(sensor_axis(before),sensor_axis(side)),
            "coast_muzzle_degrees":angle(before["muzzle_direction"],side["muzzle_direction"]),
            "healthy_limit_deg":math.degrees(limit["aim_limit"]),"damaged_limit_deg":math.degrees(damaged["aim_limit"]),
            "inward_degrees":inward,"exit_muzzle_change_deg":switch_jump,"shots":keys["shots"]}


def devices(g):
    g.foreground()
    g.key("Z","2","Enter")
    selected=g.shot("target-selected")
    assert selected["reference_id"]=="SILT-2" and selected["lock_id"]=="SILT-2"
    g.key("G","G")
    retained=g.shot("area-lock-after-toggle")
    assert retained["reference_id"]==selected["reference_id"] and retained["lock_id"]==selected["lock_id"]
    assert retained["shots"]==0
    g.key("G","M")
    g.move_mouse(60,-15)
    time.sleep(.6)
    start=g.shot("gun-before-device")
    g.edge("F",True)
    g.key("G")
    g.move_mouse(95,40)
    g.shot("F-cursor-move")
    g.edge("F",False)
    time.sleep(.55)
    end=g.shot("F-released")
    assert end["independent_aim"] and angle(start["aim_direction"],end["aim_direction"])<.05
    g.edge("W",True)
    time.sleep(.25)
    lose_focus(g)
    recovered=g.shot("regain-focus")
    assert recovered["independent_aim"] and not any(recovered["move_input"]) and not any(recovered["keys"])
    assert angle(end["aim_direction"],recovered["aim_direction"])<.12
    g.edge("W",False)
    g.mouse("right",True)
    g.move_mouse(-140,0)
    look=g.shot("free-look")
    assert look["look"] and angle(end["reference_forward"],look["reference_forward"])<.05
    g.mouse("right",False)
    g.key("F3","G")
    exterior=g.shot("external-follow")
    assert exterior["exterior"] and not exterior["independent_aim"]
    g.key("G","F3")
    g.edge("V",True)
    g.key("G")
    loan=g.shot("loan-blocks-switch")
    g.edge("V",False)
    assert loan["independent_aim"] and loan["avionics"]["borrowed"]
    g.key("F8","G")
    result=g.shot("G-with-shortcuts-off")
    assert not result["independent_aim"] and result["shots"]==0
    return {"selection_and_area_lock_preserved":True,"F_no_residual":True,"actual_focus_loss":True,"exterior_switch":True,
            "free_look_separate":True,"loan_exclusion":True,"G_with_F8_off":True}


if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("out",type=Path)
    p.add_argument("--case",choices=["follow","gun","transfer","devices"],required=True)
    p.add_argument("--exe",type=Path)
    p.add_argument("--width",type=int,default=1920)
    p.add_argument("--fps",type=int,default=90)
    p.add_argument("--film",action="store_true")
    p.add_argument("--multiview",action="store_true")
    a=p.parse_args()
    a.tour=a.film
    a.game_args=["--multiview"] if a.multiview else []
    g=Client(a)
    try:
        if a.case in ("follow","gun"):
            report=matched_trial(g,a.case=="gun")
        else:
            report=transitions(g) if a.case=="transfer" else devices(g)
        (g.out/"checks.json").write_text(json.dumps(report,indent=2)+"\n")
        print(json.dumps(report,indent=2))
    finally:
        g.close()
