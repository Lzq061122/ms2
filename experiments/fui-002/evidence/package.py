"""Make comparison sheets from the actual art, archived input and Godot window captures."""
from pathlib import Path
import sys,io,hashlib,json,subprocess,shutil
import numpy as np
from PIL import Image,ImageOps,ImageDraw,ImageFont
import imageio_ffmpeg
R=Path(__file__).resolve().parents[1];E=R/"evidence"
def loadfile(p):return Image.open(R/p).convert("RGB")
def frozen(rel):
    data=subprocess.check_output(["git","-C",str(R),"show","13d36a03a7d74ca034dd13d36877ae271568b66e:experiments/fui-001/"+rel])
    return Image.open(io.BytesIO(data)).convert("RGB")
def sheet(name,rows,cols=2,width=620,height=496):
    out=Image.new("RGB",(cols*width,((len(rows)+cols-1)//cols)*(height+45)),"#1b2531")
    font=ImageFont.truetype(str(R/"graphics/fonts/BarlowCondensed-SemiBold.ttf"),25)
    for i,(im,label) in enumerate(rows):
        draw=ImageDraw.Draw(out);x=i%cols*width;y=i//cols*(height+45)
        draw.text((x+12,y+7),label,font=font,fill="#e5eadf");im=ImageOps.contain(im,(width,height))
        out.paste(im,(x+(width-im.width)//2,y+45+(height-im.height)//2))
    out.save(E/(name+".jpg"),quality=94,subsampling=0,optimize=True)
def clip(temp):
    d=temp/"accepted720";times=json.loads((d/"frame-times.json").read_text())
    frames=d/"frames";manifest=frames/"timed.ffconcat"
    entries=["ffconcat version 1.0"]
    for (stamp,name),(end,_) in zip(times,times[1:]):
        entries.extend([f"file '{name}'",f"duration {(end-stamp)/1000:.4f}"])
    entries.append(f"file '{times[-1][1]}'")
    manifest.write_text("\n".join(entries)+"\n")
    subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(),"-v","error","-y","-f","concat","-safe","0","-i",str(manifest),"-vf","fps=30","-c:v","libx264","-crf","17","-pix_fmt","yuv420p","-movflags","+faststart",str(E/"native/interaction.mp4")],check=True)
    return {"captures":len(times),"elapsed_seconds":(times[-1][0]-times[0][0])/1000}
def run(temp):
    (E/"native").mkdir(exist_ok=True)
    for case in "BC":
        prior=frozen("evidence/A/console/final/"+case+".png")
        sheet("frozen-to-final-"+case,[(prior,"ART-001   /   RIVE   /   "+case),(loadfile(f"composition/final/atlas-{case}.png"),"ART-002   /   ATLAS   /   "+case)])
        sheet("final-pair-"+case,[(loadfile(f"composition/final/atlas-{case}.png"),"ATLAS   /   DIAGNOSTIC DISPLAY   /   "+case),(loadfile(f"composition/final/bearing-{case}.png"),"SECTION   /   MECHANISM STUDY   /   "+case)])
    sheet("controls",[(loadfile("composition/controls/"+k+".png"),l) for k,l in [
        ("old-layout-old-body","Frozen layout + frozen body"),("old-layout-new-body","Frozen layout + substitute body"),
        ("new-layout-old-body","New layout + frozen body"),("new-layout-new-body","New layout + substitute body")]])
    seq=[("composition/explorations/folio","1   /   Rough field"),("composition/r1/atlas-B","2   /   Indexed assembly"),
         ("composition/r2/atlas-B","3   /   Reverse field"),("composition/final/atlas-B","4   /   Separate link register"),
         ("composition/explorations/sweep","1   /   Centered sweep"),("composition/r1/signal-B","2   /   Output sector"),
         ("composition/r2/scope-B","3   /   Section reconstruction"),("composition/final/bearing-B","4   /   Material & identity")]
    sheet("iterations-B",[(loadfile(k+".png"),l) for k,l in seq],4,410,328)
    crops=[("mechanical/passes/bearing-open-form.png",(370,380,865,775),"Workbench  /  shading"),
           ("mechanical/passes/bearing-open-beauty.png",(370,380,865,775),"Cycles  /  studio lighting"),
           ("composition/final/atlas-C.png",(451,265,998,704),"Atlas  /  link connections"),
           ("composition/final/bearing-C.png",(540,260,1000,620),"Section  /  race and cage")]
    sheet("detail-crops",[(loadfile(k).crop(box),l) for k,box,l in crops],2,550,410)
    sheet("local-retouch",[(loadfile(path).crop(box),label) for path,box,label in [
        ("evidence/graded/atlas-C.png",(535,266,1020,489),"Graded   /   A1"),
        ("composition/final/atlas-C.png",(535,266,1020,489),"Retouched   /   A1"),
        ("evidence/graded/bearing-C.png",(574,390,1010,701),"Graded   /   inner race"),
        ("composition/final/bearing-C.png",(574,390,1010,701),"Retouched   /   inner race")]],2,545,318)
    facts={}
    for size in (1280,720,480):
        src=temp/f"accepted{size}"; dest=E/f"native/{size}";dest.mkdir(exist_ok=True)
        for f in src.iterdir():
            if f.is_file() and f.suffix in (".json",".png",".log"):shutil.copy2(f,dest/f.name)
        b=Image.open(dest/"02-C-overview.png").convert("RGB");a=loadfile("composition/final/atlas-C.png").resize(b.size,Image.Resampling.LANCZOS)
        diff=np.abs(np.array(a).astype(int)-np.array(b).astype(int))
        facts[size]={"actual_size":b.size,"mean_absolute_rgb_error_0_255":round(float(diff.mean()),5),"fraction_pixels_any_channel_error_above_8":round(float((diff.max(2)>8).mean()),7)}
    facts["film"]=clip(temp)
    (E/"native/measurements.json").write_text(json.dumps(facts,indent=2))
    sheet("source-and-engine",[(loadfile("composition/final/atlas-C.png"),"Editable art   /   C"),(loadfile("evidence/native/1280/02-C-overview.png"),"Godot viewport   /   C")])
    sheet("mechanical-revisions",[(loadfile("evidence/mechanical-r0.png"),"First omission study"),(loadfile("mechanical/link-architecture.png"),"Revised shell isolation")],2,690,545)
    sheet("graphic-revisions",[(loadfile("graphics/plate-r0.png"),"Section marks   /   initial"),(loadfile("graphics/plate-r2.png"),"Section marks   /   revised"),(loadfile("graphics/signal-r0.png"),"Signal marks   /   initial"),(loadfile("graphics/signal-r1.png"),"Signal marks   /   revised")])
if __name__=="__main__":run(Path(sys.argv[1]))
