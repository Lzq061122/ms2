"""Reproject telemetry into captured framebuffer pixels and inspect the actual symbol strokes."""
import argparse
import json
import math
from pathlib import Path
from statistics import median

import numpy as np
from PIL import Image


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def angle(a,b):
    a,b=np.asarray(a),np.asarray(b)
    return math.degrees(math.atan2(np.linalg.norm(np.cross(a,b)),np.dot(a,b)))


def check_frame(path):
    s=read(path)
    pixels=np.array(Image.open(path.with_suffix(".png")).convert("RGB"))
    height,width=pixels.shape[:2]
    def project(ray):
        if "display_basis" in s:
            lens=np.array(s["world_camera"]["basis"])@ray
            lens[:2]*=s["zoom"]
            x,y,z=np.array(s["seat_camera"]["basis"])@np.array(s["display_basis"]["basis"]).T@lens
        else:
            x,y,z=np.array(s["sight_basis"]["basis"])@ray
        focal=height*.5/math.tan(math.radians(s["fov"])*.5)
        return np.array([width*.5-focal*x/z,height*.5+focal*y/z])

    def lit(point,color,offsets):
        count=0
        scale=height/s["canvas_size"][1]
        for dx,dy in offsets:
            x,y=np.round(point+np.array([dx,dy])*scale).astype(int)
            patch=pixels[max(0,y-2):y+3,max(0,x-2):x+3].astype(float)
            if patch.size and np.linalg.norm(patch-color,axis=2).min()<32:
                count+=1
        return count

    h=s["avionics"]["flight_hud"]
    if not h: return {"pixels":[width,height],"controller":"001A","speed":s["speed"]}
    if s["exterior"] or s["inspection"] or s["diagnostic_view"]:
        return {"pixels":[width,height],"path":"CABIN HUD HIDDEN"}
    a=s["avionics"]["aim_projection"]
    row={"pixels":[width,height],"speed":s["speed"],"limit":s["speed_limit"],
         "hull_velocity_angle_deg":angle(s["hull_forward"],s["velocity"]) if s["speed"]>.15 else None,
         "path":h["path_state"]}
    if h.get("path_px") is not None:
        p=project(s["velocity"])
        row["path_error_px"]=float(np.linalg.norm(h["path_px"]-p))
        arm=h.get("path_radius",6)+5
        row["path_wings_of_2"]=lit(p,[128,228,221],[(-arm,0),(arm,0)])
    if a.get("actual_px") is not None:
        axis=np.array(s["muzzle_impact_point"])-s["muzzle_position"]
        p=project(np.array(s["muzzle_impact_point"])-s["world_camera"]["origin"])
        row["muzzle_error_px"]=float(np.linalg.norm(a["actual_px"]-p))
        row["muzzle_ray_deg"]=angle(axis,s["muzzle_direction"])
        row["muzzle_strokes_of_3"]=lit(p,[227,241,221],[(-10,0),(10,0),(0,10)])
    if "tape_y" in h:
        actual,limit,y0,top=h["tape_y"]
        maximum=s.get("max_speed",120)
        def tape(y):
            fraction=(y-y0)/(top-y0)
            if maximum==1200:
                return np.interp(fraction,[0,.25,.5,1],[0,60,300,1200])
            return maximum*fraction
        row["actual_tape_error_mps"]=abs(tape(actual)-min(s["speed"],maximum))
        row["limit_tape_error_mps"]=abs(tape(limit)-s["speed_limit"])
        gross=sum(j["actual_force"] for j in s["thrusters"])
        total=sum(j["rated_force"]*(1 if maximum==1200 else j["health"]) for j in s["thrusters"])
        row["load_fraction_error"]=abs(h["load_fraction"]-gross/total)
    return row


def sample_summary(folder):
    entries=[json.loads(x) for x in (folder/"states.jsonl").read_text(encoding="utf-8").splitlines()]
    draw=[s["avionics"]["flight_hud"]["draw_us_previous"] for s in entries
          if not (s["exterior"] or s["inspection"] or s["diagnostic_view"]) and s["avionics"].get("flight_hud",{}).get("draw_us_previous",0)>0 and s["avionics"]["flight_hud"].get("advanced")]
    frames=np.loadtxt(folder/"frames-us.csv")
    return {"median_render_fps":float(1e6/np.median(frames[1:])),
            "advanced_draw_cpu_median_us":median(draw) if draw else None,
            "advanced_draw_cpu_p95_us":float(np.percentile(draw,95)) if draw else None}


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("acceptance",type=Path)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    report={}
    for folder in sorted(args.acceptance.iterdir()):
        if not (folder/"shots.json").exists(): continue
        report[folder.name]={"frames":{shot["name"]:check_frame(folder/Path(shot["image"]).with_suffix(".json"))
                              for shot in read(folder/"shots.json")},"timing":sample_summary(folder)}
    args.output.write_text(json.dumps(report,indent=2),encoding="utf-8")
