"""Check native HUD pixels against the head/seat transforms and actual firing ray."""
import argparse
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image


def project(state, point, window):
    # Rows of the serialized basis are the world directions of the seated eye axes.
    eye = state["sight_basis"]
    right, up, back = np.asarray(eye["basis"]) @ (point - np.asarray(eye["origin"]))
    focal = window[1] / (2 * math.tan(math.radians(state["fov"]) / 2))
    return window / 2 + np.array([right, -up]) * focal / -back


def near_color(image, center, offsets, scale, color):
    count = 0
    for offset in offsets:
        x, y = np.rint(center + np.array(offset) * scale).astype(int)
        crop = image[max(0,y-2):y+3,max(0,x-2):x+3]
        if crop.size and (np.max(np.abs(crop - color),axis=2) <= 18).any():
            count += 1
    return count


def check(folder):
    report = {}
    for shot in json.loads((folder/"shots.json").read_text()):
        stem = Path(shot["image"]).stem
        s = json.loads((folder/f"{stem}.json").read_text())
        hud = s["avionics"].get("aim_projection", {})
        if not hud.get("visible"):
            continue
        image = np.asarray(Image.open(folder/shot["image"]).convert("RGB"),dtype=np.int16)
        window = np.array([image.shape[1],image.shape[0]])
        scale = window / s["canvas_size"]
        origin = np.array(s["muzzle_position"])
        impact = np.array(s["muzzle_impact_point"])
        distance = np.linalg.norm(impact-origin)
        hit_axis = (impact-origin)/distance
        row = {"mode":hud["mode"],"limited":hud["limited"],"range_m":round(distance,3),
               "arm_damaged":s["arm_fault"],"ray_vs_actual_deg":round(math.degrees(math.acos(
                   np.clip(np.dot(hit_axis,s["muzzle_direction"]),-1,1))),4)}
        for prefix, point, offsets, color in [
            ("actual",impact,[[-10,0],[10,0],[0,10]], [227,241,221]),
            ("request",origin + distance*np.array(s["pointer_request_world"]),
             [[-2.5,-2.5],[2.5,-2.5],[-2.5,2.5],[2.5,2.5]],
             [255,209,147] if hud["limited"] else [181,245,216]),
        ]:
            if hud.get(prefix+"_px") is None:
                continue
            px = project(s,point,window)
            row[prefix+"_error_px"] = round(float(np.linalg.norm(px - hud[prefix+"_px"])),3)
            row[prefix+"_colored_strokes"] = near_color(image,px,offsets,scale,np.array(color))
        report[shot["name"]] = row
    return report


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("capture",type=Path)
    ap.add_argument("--out",type=Path)
    args = ap.parse_args()
    result = check(args.capture)
    print(json.dumps(result,indent=2))
    if args.out:
        args.out.write_text(json.dumps(result,indent=2)+"\n",encoding="utf8")
    if not result or any(row.get("actual_colored_strokes",0)<2 or row.get("request_colored_strokes",4)<2
                         or row.get("actual_error_px",0)>1 or row.get("request_error_px",0)>1
                         or row.get("ray_vs_actual_deg",0)>.1 for row in result.values()):
        raise SystemExit("Physics ray or independent projection diverged")
