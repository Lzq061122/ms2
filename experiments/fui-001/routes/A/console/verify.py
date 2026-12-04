"""One real Rive runtime instance. Send pointer input and compare dumped bindings to the shared fixture."""
import argparse
import json
import math
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
from PIL import Image, ImageFilter
from layout import *

def executable():
    return shutil.which("rive") or str(Path.home()/".rive/bin/rive.exe")

def call_checks(destination):
    destination.mkdir(parents=True,exist_ok=True)
    states=json.loads((SHARED/"fixture.json").read_text(encoding="utf8"))["states"]
    expected=[]
    commands=[]
    checks=[]
    def advance(frames=2):commands.append(f"advance {frames}")
    def click(x,y):commands.append(f"pointer click@{round(x)},{round(y)}");advance()
    def snapshot(name):commands.append("screenshot "+str(destination/name))
    def check(label,**fields):
        filename=f"sample-{len(expected):03}.json"
        commands.append("data-dump "+filename)
        expected.append((filename,label,fields))
    def select_case(i):
        click(173+i*68,962)
        key="ABCD"[i]
        row=states[key]
        check("fixture "+key,**{"case"+key:1,"energy":str(row["energy"])+"%","temp":str(row["temp"])+"°C","propellant":str(row["propellant"])+"%"})
    advance(24);snapshot("boot.png");check("startup active",bootOn=1)
    click(822,732);check("skip self-test",bootOn=0,statusOn=1)
    snapshot("A.png");select_case(1)
    check("right arm output limitation",value="62%",effect=states["B"]["parts"]["r_arm"]["effect"],front_r_arm_limited=1)
    snapshot("B.png")
    for i,key in enumerate(PARTS):
        if i<8: click(86,239+i*56)
        elif i<11: click(78+(i-8)*201,857)
        else: click(699+(i-11)*100,857)
        info=states["B"]["parts"][key]
        check("index selection "+key,partName=NAMES[i],value=f"{info['value']}%",effect=info["effect"])
    colors=json.loads((SHARED/"art/regions.json").read_text(encoding="utf8"))
    def source_point(px,py):
        return (PLATE[0]+(px+.5)*PLATE[2]/720, PLATE[1]+(py+.5)*PLATE[3]/840)
    for view in FRAMES:
        click(290 if view=="front" else 420,744)
        im=Image.open(SHARED/"art"/(view+"_id.png")).convert("RGBA")
        pixels=list(im.getdata())
        for key,rgb in colors.items():
            color=tuple(rgb)+(255,)
            mask=Image.new("L",im.size);mask.putdata([255 if value==color else 0 for value in pixels])
            inside=mask.filter(ImageFilter.MinFilter(5))
            bounds=inside.getbbox()
            if not bounds:continue
            yy=(bounds[1]+bounds[3])//2
            points=[x for x in range(bounds[0],bounds[2]) if inside.getpixel((x,yy))]
            if not points:
                xx,yy=next((x,y) for y in range(bounds[1],bounds[3]) for x in range(bounds[0],bounds[2]) if inside.getpixel((x,y)))
            else: xx=points[len(points)//2]
            click(*source_point(xx,yy))
            check(f"{view} map {key}",partName=NAMES[PARTS.index(key)],**{view+"On":1})
    click(268,744); click(92,466)
    click(*source_point(158,379));check("exterior plate receives right arm",partName="Right arm")
    click(421,744); click(92,466);click(*source_point(158,379))
    check("removed plate becomes an empty hit",partName="Left arm",frameOn=1)
    click(84,414);snapshot("structure.png")
    click(558,744);check("side plate",sideOn=1,plateName="LATERAL");snapshot("side.png")
    click(695,744);check("back plate",backOn=1,plateName="POSTERIOR");snapshot("back.png")
    click(268,744);select_case(2)
    check("independent faults C",front_r_arm_failed=1,front_fin4_failed=1,st_fin4="FAIL",st_fin3="OK",value="0%")
    snapshot("C.png")
    click(1100,50);check("tactical page",tacticalOn=1,statusOn=0);snapshot("tactical.png")
    for i,key in enumerate(FINS):
        click(954,281+i*75)
        check("tactical row "+key,partName=NAMES[11+i],**{"sel_"+key:1})
    x=400+math.cos(3*math.tau/6-.8)*130;y=463+math.sin(3*math.tau/6-.8)*130
    click(x,y);check("scope beacon 04",partName="Fin 04",lv_fin4="0%")
    click(939,55);snapshot("fin04.png")
    select_case(3);check("restoration",warn=0,fail=0,st_fin4="OK",front_fin4_failed=0,value="100%")
    snapshot("D.png")
    select_case(0);click(493,963)
    for key in "BCDA":
        advance(241);check("auto reaches "+key,**{"case"+key:1,"autoText":"AUTO  /  ON"})
    click(1129,963);check("self-test restarts",bootOn=1);advance(149);check("self-test completes",bootOn=0,statusOn=1,caseA=1)
    commands.append("quit")
    with tempfile.TemporaryDirectory(prefix="rive-full-verification-",ignore_cleanup_errors=True) as tmp:
        folder=Path(tmp);(folder/"commands.txt").write_text("\n".join(commands),encoding="utf8")
        start=time.perf_counter()
        run=subprocess.run([executable(),str(OUT),"--commands=commands.txt"],cwd=folder,encoding="utf8",errors="replace",capture_output=True)
        duration=time.perf_counter()-start
        logs=run.stdout+run.stderr
        errors=[v for v in logs.splitlines() if v.startswith("err ") or "[error]" in v]
        if run.returncode or errors:raise RuntimeError("\n".join(errors+logs.splitlines()[-16:]))
        for file,label,fields in expected:
            info=json.loads((folder/file).read_text(encoding="utf8"))["viewModel"]["properties"]
            got={v["name"]:v.get("value") for v in info}
            mismatches={k:{"expected":v,"observed":got.get(k)} for k,v in fields.items() if got.get(k)!=v}
            checks.append({"check":label,"pass":not mismatches,"readback":{k:got.get(k) for k in fields},"mismatch":mismatches})
        result={"duration_seconds":round(duration,3),"pointer_events":sum(x.startswith("pointer") for x in commands),"checked_snapshots":len(checks),"passed":sum(bool(c["pass"]) for c in checks),"checks":checks}
        (destination/"runtime.json").write_text(json.dumps(result,indent=2,ensure_ascii=False),encoding="utf8")
        if result["passed"]!=len(checks):raise RuntimeError(str([c for c in checks if not c["pass"]]))
        print(f"{len(checks)} snapshots passed, {result['pointer_events']} native pointer events in {duration:.2f} wall seconds")

if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--output",type=Path,default=EVIDENCE/"final")
    call_checks(parser.parse_args().output.resolve())
