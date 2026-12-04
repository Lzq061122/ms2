"""Inspect published assets and simulation contract; Python 3.12+ and Pillow."""
import json
from collections import Counter
from pathlib import Path
from PIL import Image

here=Path(__file__).resolve().parent
def read(p):return json.loads((here/p).read_text(encoding="utf-8"))
states=read("fixture.json")["states"]
schema=read("schema.json")
part_ids=schema["$defs"]["state"]["properties"]["parts"]["required"]
assert set(states)==set("ABCD") and states["A"]==states["D"]
for key,s in states.items():
    assert set(s["parts"])==set(part_ids)
    for field in ("energy","propellant"):
        assert 0<=s[field]<=100
    assert isinstance(s["temp"],(int,float))
    assert all(0<=p["value"]<=100 and p["effect"] for p in s["parts"].values())
    alarm={k:p["status"] for k,p in s["parts"].items() if p["status"]!="ok"}
    assert alarm=={"A":{},"B":{"r_arm":"limited"},"C":{"r_arm":"failed","fin4":"failed"},"D":{}}[key]
    print(key, "arm",s["parts"]["r_arm"]["value"], "alerts",alarm)
assert states["B"]["parts"]["r_arm"]["value"]==62
for name in ("front","side","back","frame"):
    im=Image.open(here/"art"/(name+".png"))
    assert im.size==(720,840)
    bounds=im.getchannel("A").getbbox()
    assert bounds and min(bounds[:2])>0 and all(b<m for b,m in zip(bounds[2:],im.size))
    print(name,"alpha bounds",bounds)
palette=read("art/regions.json")
masks={}
for key in ("front","frame"):
    im=Image.open(here/"art"/(key+"_id.png")).convert("RGBA")
    masks[key]=im
    colors=im.getcolors(im.width*im.height)
    counts=Counter()
    for n,px in colors:
        if px[3]>127: counts[px[:3]]+=n
    assert set(counts)==set(map(tuple,palette.values()))
    print(key,"visible picking pixels", {k:counts[tuple(v)] for k,v in palette.items()})
assert masks["front"].getpixel((158,379))==tuple(palette["r_arm"])+(255,)
assert masks["frame"].getpixel((158,379))[3]==0
print("Arm cover sample (158,379): external armor; clear air in the structural view.")
print("PASS: fixture agreement, registered colors, clear image margins.")

