"""Pack separately selectable SVG objects into texture atlases. No finished screen is used as a texture."""
from pathlib import Path
import sys,copy,hashlib,io,json
from collections import defaultdict
from functools import lru_cache
from lxml import etree as E
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *
from composition.finals import atlas
OUT=Path(__file__).resolve().parent
NS="{http://www.w3.org/2000/svg}"
def flatten(node,slot,parents=(),group=None,field=None):
    kind=E.QName(node).localname;uid=node.get("id",slot);field=node.get("data-field",field)
    if kind=="g" and (uid in ("locator","detail") or not node.get("id") and any(ch.get("data-field") for ch in node.iterdescendants())):
        attrs=dict(node.attrib);attrs.pop("id",None)
        for i,ch in enumerate(node):
            yield from flatten(ch,slot+"."+str(i),parents+(attrs,),uid if uid in ("locator","detail") else group,field)
        return
    el=copy.deepcopy(node)
    for attrs in reversed(parents):
        wrapper=E.Element(NS+"g",attrib=attrs);wrapper.append(el);el=wrapper
    if group=="locator":field="parts.r_arm.status" if uid.startswith(("locator-r_sho","locator-r_el")) else None
    yield slot,uid,group,field,E.tostring(el,encoding="unicode")
def entries(case,view):
    root=E.fromstring(atlas(case,view).encode())
    for i,node in enumerate(root):
        if node.tag==NS+"defs" or i==1:continue  # the paper is a live ColorRect
        yield from flatten(node,str(i))
@lru_cache(None)
def render(markup):
    raw=resvg_py.svg_to_bytes(svg_string=markup,font_dirs=[str(ROOT/"graphics/fonts")],skip_system_fonts=True)
    im=Image.open(io.BytesIO(raw)).convert("RGBA");b=im.getbbox()
    if not b:return None
    chip=im.crop(b);key=hashlib.sha256(str(chip.size).encode()+chip.tobytes()).hexdigest()[:20]
    chips.setdefault(key,chip)
    return [key,b[0],b[1]]
def field_value(case,field):
    if field=="case":return case
    data=FIX[case]
    for k in field.split("."):data=data[k]
    return str(data)
def bake():
    global chips
    chips={};views={};defs=E.tostring(E.fromstring(atlas("A").encode())[0],encoding="unicode")
    for view in ("overview","structure","detail"):
        rows=defaultdict(dict)
        for case in "ABCD":
            for slot,uid,group,field,el in entries(case,view):
                res=render(f'<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="1024">{defs}{el}</svg>')
                rows[slot][case]=(uid,group,field,res)
        view_rows=[]
        for slot,variants in rows.items():
            uid,group,field,_=next(iter(variants.values()))
            cases={k:v[3] for k,v in variants.items()}
            if all(x==next(iter(cases.values())) for x in cases.values()):
                if cases["A"] is not None:view_rows.append({"name":uid,"group":group,"tile":cases["A"]})
                continue
            if not field:
                # These ungrouped elements are secondary decoration for the remote alarm or the fixture caption.
                field="parts.fin4.status" if cases["A"]==cases["B"]==cases["D"] else "case"
            lut={}
            for k,v in cases.items():
                key=field_value(k,field)
                if key in lut and lut[key]!=v:raise ValueError(f"ambiguous field {uid} {field} {k}")
                lut[key]=v
            view_rows.append({"name":uid,"group":group,"field":field,"variants":lut})
        views[view]=view_rows
    pages=[];index={};side=2048;x=y=rowheight=0
    page=Image.new("RGBA",(side,side))
    for key,chip in sorted(chips.items(),key=lambda item:-item[1].height):
        w,h=chip.size
        if x+w+2>side:x=0;y+=rowheight+2;rowheight=0
        if y+h+2>side:pages.append(page);page=Image.new("RGBA",(side,side));x=y=rowheight=0
        page.paste(chip,(x,y));index[key]=[len(pages),x,y,w,h]
        x+=w+2;rowheight=max(rowheight,h)
    pages.append(page)
    for i,im in enumerate(pages):im.save(OUT/f"sheet-{i}.png",optimize=True)
    manifest={"background":PAPER["bg"],"pages":len(pages),"regions":index,"views":views}
    (OUT/"layers.json").write_text(json.dumps(manifest,separators=(",",":")))
    (OUT/"fixture.json").write_bytes((ROOT/"composition/fixture.json").read_bytes())
    print(len(chips),"distinct regions;",len(pages),"sheets;",{k:len(v) for k,v in views.items()})
if __name__=="__main__":bake()
