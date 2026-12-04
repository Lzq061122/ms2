"""Assemble signed-in-independent local Rive preview from its editable station and shared assets."""
from pathlib import Path
import json
import shutil
from PIL import Image, ImageOps
from station.reticle import make_scale

here = Path(__file__).resolve().parent
out = here / ".preview"
shared = here.parents[1] / "shared"
out.mkdir(exist_ok=True)
shutil.copyfile(here / "station" / "scene.rml", out / "scene.rml")
(out / "rive.yaml").write_text("name: service-station\n", encoding="utf8")
for font in ("Barlow-Regular.ttf", "BarlowCondensed-SemiBold.ttf", "OFL.txt"):
    shutil.copyfile(shared / "fonts" / font, out / font)
for key in ("arm", "front", "frame"):
    with Image.open(shared / "art" / f"{key}.png") as im:
        im = ImageOps.contain(im, (500, 450), method=Image.Resampling.LANCZOS)
        im.save(out / f"{key}.png")
make_scale(out / "reticle.png")
arm_color = tuple(json.loads((shared / "art" / "regions.json").read_text())["r_arm"]) + (255,)
for plate in ("front", "frame"):
    with Image.open(shared / "art" / f"{plate}_id.png") as source:
        source = source.convert("RGBA")
        for kind, color in (("limited", (255,178,110)), ("failed", (250,103,132))):
            overlay = Image.new("RGBA", source.size)
            dst, ids = overlay.load(), source.load()
            for y in range(source.height):
                for x in range(source.width):
                    if ids[x,y] == arm_color:
                        dst[x,y] = (*color, 152 if (x+y)%14<4 else 74)
            ImageOps.contain(overlay,(500,450), method=Image.Resampling.LANCZOS).save(out/f"{kind}-{plate}.png")
rows = []
for key in "ABCD":
    fixture = json.loads((shared / "fixture.json").read_text(encoding="utf-8-sig"))["states"][key]
    part = fixture["parts"]["r_arm"]
    bus = f"ENERGY  {fixture['energy']}%      THERMAL  {fixture['temp']} C      PROP  {fixture['propellant']}%"
    other = "  /  ".join(name.upper() + "   " + part_data["effect"] for name,part_data in fixture["parts"].items() if name != "r_arm" and part_data["status"] != "ok")
    rows.append("{value=%d,status=%s,effect=%s,bus=%s,other=%s}," % (part["value"], json.dumps(part["status"]), json.dumps(part["effect"]), json.dumps(bus), json.dumps(other)))
source = (here / "station" / "control.luau").read_text(encoding="utf8")
(out / "control.luau").write_text(source.replace("-- FIXTURE_ROWS", "\n".join(rows)),encoding="utf8")
print(out)
