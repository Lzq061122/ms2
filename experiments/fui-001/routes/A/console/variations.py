"""Run a clean rebuild, a user-interface edit and a moved fault in isolated Rive project folders."""
import json, os, shutil, subprocess, sys, tempfile, time
from pathlib import Path
from PIL import Image,ImageChops
from layout import HERE,SHARED,EVIDENCE
from verify import executable

def run(cmd,**opts):
    return subprocess.run(cmd,check=True,capture_output=True,text=True,encoding="utf8",errors="replace",**opts)

def main():
    out=EVIDENCE/"variation";out.mkdir(exist_ok=True)
    summary={}
    with tempfile.TemporaryDirectory(prefix="ft01-rive-variants-",ignore_cleanup_errors=True) as tmp:
        root=Path(tmp);env=os.environ.copy();env["PYTHONUTF8"]="1"
        # Recreate the normal package structure from source and its declared inputs.
        clean=root/"source"
        author=clean/"routes/A/console"
        shutil.copytree(HERE,author,ignore=shutil.ignore_patterns("__pycache__"))
        shutil.copytree(SHARED/"art",clean/"shared/art")
        shutil.copytree(SHARED/"fonts",clean/"shared/fonts")
        shutil.copy2(SHARED/"fixture.json",clean/"shared/fixture.json")
        start=time.perf_counter()
        run([sys.executable,str(author/"prepare.py")],env=env)
        run([sys.executable,str(author/"verify.py"),"--output",str(root/"clean-shots")],env=env)
        clean_result=json.loads((root/"clean-shots/runtime.json").read_text(encoding="utf8"))
        summary["clean"]={"checks":clean_result["passed"],"elapsed_s":round(time.perf_counter()-start,3),"preexisting_preview":False}
        start=time.perf_counter()
        variant=out/"edit";variant.mkdir(exist_ok=True)
        env["FUI_RIVE_PREVIEW"]=str(root/"edit-project")
        run([sys.executable,str(HERE/"prepare.py"),"--stress"],env=env)
        run([sys.executable,str(HERE/"verify.py"),"--output",str(root/"edit-shots")],env=env)
        for name in ["B.png","runtime.json"]:shutil.copy2(root/"edit-shots"/name,variant/name)
        normal=Image.open(EVIDENCE/"final/B.png").convert("RGB")
        edit=Image.open(variant/"B.png").convert("RGB")
        rect=(360,255,604,630)
        equal=ImageChops.difference(normal.crop(rect),edit.crop(rect)).getbbox() is None
        assert equal
        summary["local_edit"]={"elapsed_s":round(time.perf_counter()-start,3),"checks":json.loads((variant/"runtime.json").read_text(encoding="utf8"))["passed"],"same_model_pixels":equal,"crop":rect}
        fixture=json.loads((SHARED/"fixture.json").read_text(encoding="utf8"))
        cparts=fixture["states"]["C"]["parts"]
        cparts["fin2"], cparts["fin4"]=dict(cparts["fin4"]),dict(cparts["fin2"])
        variant_fixture=root/"fin02.json";variant_fixture.write_text(json.dumps(fixture),encoding="utf8")
        env["FUI_RIVE_PREVIEW"]=str(root/"fault-project")
        run([sys.executable,str(HERE/"prepare.py"),"--fixture",str(variant_fixture)],env=env)
        frame=out/"alternate-C.png";dump=out/"alternate-bindings.json"
        run([executable(),env["FUI_RIVE_PREVIEW"],"--advance=3s","--pointer=click@311,962","--advance=2","--screenshot="+str(frame),"--data-dump="+str(dump)],env=env)
        props={v["name"]:v.get("value") for v in json.loads(dump.read_text(encoding="utf8"))["viewModel"]["properties"]}
        check={"banner":props["banner"],"fin02_slot":props["st_fin2"],"fin04_slot":props["st_fin4"],"fin02_plate":props["front_fin2_failed"],"fin04_plate_present":"front_fin4_failed" in props}
        assert "FIN 02" in check["banner"] and "FIN 04" not in check["banner"] and check["fin02_slot"]=="FAIL" and check["fin04_slot"]=="OK" and check["fin02_plate"]==1 and not check["fin04_plate_present"]
        # The post-composite optical image must change at both specific fins.
        normal=Image.open(EVIDENCE/"final/C.png").convert("RGB");alternate=Image.open(frame).convert("RGB")
        base=Image.open(SHARED/"art/front_id.png").convert("RGBA")
        colors=json.loads((SHARED/"art/regions.json").read_text(encoding="utf8"))
        for key in ["fin2","fin4"]:
            # Measure all sufficiently interior sampled ID locations at actual final resolution.
            changed=total=0
            for y in range(171,703):
                for x in range(241,697):
                    sx=int((x-241)*720/456);sy=int((y-171)*840/532)
                    if base.getpixel((sx,sy))!=tuple(colors[key])+(255,):continue
                    total+=1
                    a=normal.getpixel((x,y));b=alternate.getpixel((x,y))
                    if sum(abs(i-j) for i,j in zip(a,b))>35:changed+=1
            check[key+"_changed_optical_pixels"]=changed
            assert changed>75
        summary["fault_transfer"]=check
    (out/"results.json").write_text(json.dumps(summary,indent=2),encoding="utf8")
    print(json.dumps(summary,indent=2))

if __name__=="__main__":main()
