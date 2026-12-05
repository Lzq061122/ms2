"""Four B-condition renders. Replace the registered whole-assembly plate and its matching ID mask."""
import io,json,os,subprocess,tempfile,zipfile,shutil
from pathlib import Path
import sys
import numpy as np
from PIL import Image
from lxml import etree as ET
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *
from composition.finals import atlas

FIXED="e067731afa";OUT=ROOT/"composition/controls"
def change_locator():
    old=ET.fromstring(atlas("B",old=True).encode())
    fresh=ET.fromstring(atlas("B").encode())
    for node in fresh.xpath('//*[local-name()="text"]'):
        if node.text:node.text=node.text.replace("OP3","TEST RIG")
    save("composition/controls/new-layout-new-body",ET.tostring(fresh,encoding="unicode"))
    for id_ in ("locator","locator-marker"):
        target=fresh.xpath(f'//*[@id="{id_}"]')[0];repl=old.xpath(f'//*[@id="{id_}"]')[0]
        target.getparent().replace(target,repl)
    save("composition/controls/new-layout-old-body",ET.tostring(fresh,encoding="unicode"))

def old_layout():
    engine=os.environ["GODOT"];root=ROOT.parents[1]
    with tempfile.TemporaryDirectory(prefix="op3-layout-control-") as work:
        w=Path(work);prefix="experiments/fui-001/"
        archive=subprocess.check_output(["git","-C",str(root),"archive","--format=zip",FIXED,
            prefix+"project.godot",prefix+"routes/D",prefix+"shared/art",prefix+"shared/fonts",prefix+"shared/fixture.json"])
        with zipfile.ZipFile(io.BytesIO(archive)) as z:z.extractall(w)
        project=w/prefix
        observe=project/"routes/D/observe.gd"
        # Only the observer is replaced. It freezes the presentation clock for a matched pair.
        observe.write_text('''extends Node
var destination:String
var lab
func _ready():
    await get_tree().process_frame
    var screen=lab.instrument
    screen.set_process(false)
    screen.boot_time=5.0
    screen.phase=0.5
    screen.change_state("B")
    screen.time_in_state=1.
    screen.selected="r_arm"
    screen.update_highlight()
    screen.queue_redraw()
    for i in 4: await RenderingServer.frame_post_draw
    lab.display.get_texture().get_image().save_png(destination)
    get_tree().quit()
'''.replace('    ','\t'))
        for case in ("old","new"):
            if case=="new":
                src=ROOT/"mechanical/passes"
                visible=Image.open(src/"elevation-form.png").convert("RGBA")
                ids=np.array(Image.open(src/"elevation-links.png").convert("RGBA"))
                parts=json.loads((src/"links.json").read_text())["elevation"]
                region=json.loads((project/"shared/art/regions.json").read_text())
                mask=np.zeros_like(ids)
                for link,data in parts.items():
                    key="head" if link.startswith("head") else "torso" if link=="body_link" else ("r_" if link.startswith("r_") else "l_")+("arm" if "sho" in link or "_el_" in link else "leg")
                    take=(ids[:,:,0]==data["id"]) & (ids[:,:,3]>127);mask[take]=[*region[key],255]
                bounds=visible.getbbox()
                for name,im,method in [("front",visible,Image.Resampling.LANCZOS),("front_id",Image.fromarray(mask),Image.Resampling.NEAREST)]:
                    im=im.crop(bounds);im.thumbnail((700,792),method)
                    target=Image.new("RGBA",(720,840));target.paste(im,((720-im.width)//2,(840-im.height)//2));target.save(project/"shared/art"/(name+".png"))
            base=[engine,"--path",str(project)]
            subprocess.run(base+["--headless","--editor","--import"],check=True,stdout=subprocess.DEVNULL)
            subprocess.run(base+["--resolution","1280x1024","--","--observe="+str(OUT/f"old-layout-{case}-body.png")],check=True,stdout=subprocess.DEVNULL,timeout=45)
if __name__=="__main__":
    change_locator();old_layout()
