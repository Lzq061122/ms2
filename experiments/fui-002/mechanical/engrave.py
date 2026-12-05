"""Turn registered Blender surface and link passes into independently editable compound paths."""
from pathlib import Path
import json
import cv2
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parent
LINKS=json.loads((ROOT/"passes/links.json").read_text())
if (ROOT/"passes/bearing-links.json").exists():
    LINKS.update(json.loads((ROOT/"passes/bearing-links.json").read_text()))
def paths(mask, min_area, error=.7):
    contours,_=cv2.findContours(mask.astype("uint8"),cv2.RETR_LIST,cv2.CHAIN_APPROX_SIMPLE)
    result=[]
    for loop in contours:
        if abs(cv2.contourArea(loop))<min_area: continue
        xy=cv2.approxPolyDP(loop,error,True)[:,0,:]
        if len(xy)>=3: result.append("M"+" ".join(f"{x},{y}" for x,y in xy)+"Z")
    return "".join(result)

def plate(view, rgba, labels, parts):
    alpha=rgba[:,:,3]>127
    y,x=np.where(alpha)
    x0,x1=max(0,x.min()-4),min(alpha.shape[1],x.max()+5)
    y0,y1=max(0,y.min()-4),min(alpha.shape[0],y.max()+5)
    rgba=rgba[y0:y1,x0:x1]; labels=labels[y0:y1,x0:x1]
    alpha=alpha[y0:y1,x0:x1]
    lum=cv2.cvtColor(rgba[:,:,:3],cv2.COLOR_RGB2GRAY)
    # A small bilateral kernel preserves the rim of a screw while suppressing tessellation chatter.
    lum=cv2.bilateralFilter(lum,5,13,4)
    base=paths(alpha,3)
    layers=[f'<path class="outer" fill-rule="evenodd" d="{base}"/>']
    anchors={}
    for name,code in parts.items():
        region=(labels==code)&alpha
        y,x=np.where(region)
        if len(x)<9: continue
        # Use the deepest interior pixel for leaders on parts with holes or concave contours.
        _,_,_,pole=cv2.minMaxLoc(cv2.distanceTransform(region.astype("uint8"),cv2.DIST_L2,3))
        anchors[name]=list(pole)
        if view=="bearing-open" and name=="inner-race":
            distance=cv2.distanceTransform(region.astype("uint8"),cv2.DIST_L2,5)
            yy,xx=np.where(distance>8)
            pos=np.argmax(xx*.52+yy*.85)
            anchors["inner-race-leader"]=[int(xx[pos]),int(yy[pos])]
        group=[f'<g data-link="{name}" fill-rule="evenodd">']
        levels=[0,43,66,94,133,167] if view.startswith("ft-") else [0,93,146,182,215,238]
        for i,cut in enumerate(levels):
            island=paths(region&(lum>=cut),3 if i==0 else 7)
            if island: group.append(f'<path class="tone{i}" d="{island}"/>')
        rim=paths(region,7)
        group.append(f'<path class="seam" d="{rim}"/></g>')
        layers.extend(group)
    width=x1-x0;height=y1-y0
    out=ROOT/"plates";out.mkdir(exist_ok=True)
    (out/(view+".svg")).write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}"><style>.outer{{fill:#16242a;stroke:#16242a;stroke-width:4}}.seam{{fill:none;stroke:#263637;stroke-width:1.25}}.tone0{{fill:#25383c}}.tone1{{fill:#435957}}.tone2{{fill:#768b80}}.tone3{{fill:#aab8a2}}.tone4{{fill:#d0d7bf}}.tone5{{fill:#f2efda}}</style>'+ ''.join(layers)+'</svg>',encoding="utf8")
    return {"size":[int(width),int(height)],"anchors":anchors}
def run():
    manifest={}
    for name,parts in LINKS.items():
        src=ROOT/"passes"
        rgba=np.array(Image.open(src/(name+"-form.png")).convert("RGBA"))
        labels=np.array(Image.open(src/(name+"-links.png")).convert("RGBA"))[:,:,0]
        manifest[name]=plate(name,rgba,labels,{k:v["id"] for k,v in parts.items()})
    old=ROOT/"frozen"
    colors=json.loads((old/"regions.json").read_text())
    for name in ("front","frame","arm","rifle","launcher","shield","fin"):
        rgba=np.array(Image.open(old/(name+".png")).convert("RGBA"))
        labels=np.ones(rgba.shape[:2],np.int32)
        parts={name:1}
        if name in ("front","frame"):
            ids=np.array(Image.open(old/(name+"_id.png")).convert("RGB"))
            parts={k:i for i,k in enumerate(colors,2)}
            for key,col in colors.items(): labels[(ids==col).all(axis=2)]=parts[key]
        manifest["ft-"+name]=plate("ft-"+name,rgba,labels,parts)
    (ROOT/"plates/registration.json").write_text(json.dumps(manifest,indent=2))
if __name__=="__main__": run()
