"""Rebuild only the editable instrument scales, reference plates and ID passes."""
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps
from layout import FRAMES, OUT, PARTS, PLATE, SHARED

def optic(width,height,compass=False):
    scale=2
    im=Image.new("RGBA",(width*scale,height*scale))
    d=ImageDraw.Draw(im)
    def line(points,color,width_=1):
        d.line([(round(x*scale),round(y*scale)) for x,y in points],fill=color,width=width_*scale)
    cx,cy=width/2,height/2
    color=(144,177,165,128) if compass else (34,63,55,112)
    faint=(121,161,151,54) if compass else (37,68,61,44)
    radius=min(width,height)*.415
    for k in range(144):
        a=k*math.tau/144
        r=radius-(11 if k%12==0 else 6 if k%3==0 else 3)
        line([(cx+radius*math.cos(a),cy+radius*math.sin(a)),(cx+r*math.cos(a),cy+r*math.sin(a))],color)
    for factor in ([.33,.66,1] if compass else [.78,1,1.035]):
        r=radius*factor
        for a,b in ([(0,360)] if compass else [(11,58),(122,169),(191,238),(302,349)]):
            d.arc(tuple(int(i*scale) for i in (cx-r,cy-r,cx+r,cy+r)),a,b,fill=color if factor==1 else faint,width=scale)
    for i in range(8 if compass else 4):
        a=i*math.tau/(8 if compass else 4)
        line([(cx+math.cos(a)*radius*.07,cy+math.sin(a)*radius*.07),(cx+math.cos(a)*radius*.94,cy+math.sin(a)*radius*.94)],faint)
    if not compass:
        for y in range(32,height-22,22):
            line([(9,y),(23 if y%44==32 else 15,y)],color)
            line([(width-9,y),(width-(23 if y%44==32 else 15),y)],color)
        for x in range(36,width-16,22): line([(x,height-12),(x,height-17)],color)
    return im.resize((width,height),Image.Resampling.LANCZOS)

def glass():
    w,h=556,554
    im=Image.new("RGB",(w,h))
    pixels=im.load()
    for y in range(h):
        for x in range(w):
            distance=((x-w*.48)/(w*.75))**2+((y-h*.40)/(h*.92))**2
            value=max(0.,1.-distance)
            grain=((x*31+y*19)%7-3)*.19
            pixels[x,y]=tuple(round(a+(b-a)*value+grain) for a,b in [(119,176),(143,188),(132,169)])
    d=ImageDraw.Draw(im)
    for y in [10,h-11]:
        d.line((11,y,128,y),fill=(86,115,101))
        d.line((w-100,y,w-14,y),fill=(98,123,111))
    for x,y,sx,sy in [(9,9,1,1),(w-10,9,-1,1),(9,h-10,1,-1),(w-10,h-10,-1,-1)]:
        d.line([(x,y+sy*35),(x,y),(x+sx*24,y)],fill=(63,90,81),width=2)
    return im

def tonal(im):
    alpha=im.getchannel("A")
    gray=ImageOps.grayscale(im).filter(ImageFilter.UnsharpMask(radius=1.3,percent=155,threshold=4))
    result=ImageOps.colorize(gray,"#102323","#f6f0d6",mid="#4f6b61",midpoint=131).convert("RGBA")
    result.putalpha(alpha)
    return result

def prepare_lenses(alert_modes):
    art=SHARED/"art"
    colors=json.loads((art/"regions.json").read_text(encoding="utf8"))
    colored={tuple(v):k for k,v in colors.items()}
    image_places={}
    anchors={}
    map_strings={}
    alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    for view in FRAMES:
        im=Image.open(art/(view+".png")).convert("RGBA")
        im=tonal(im)
        im.resize(PLATE[2:],Image.Resampling.LANCZOS).save(OUT/f"{view}.png")
        ids=Image.open(art/(view+"_id.png")).convert("RGBA")
        masks={k:Image.new("L",ids.size) for k in colors}
        pixels=ids.load()
        outs={k:v.load() for k,v in masks.items()}
        rows=[]
        for y in range(ids.height):
            seg=[]; last=0
            for x in range(ids.width):
                r,g,b,a=pixels[x,y]
                key=colored.get((r,g,b)) if a>=128 else None
                value=PARTS.index(key)+1 if key else 0
                if key: outs[key][x,y]=255
                if value!=last:
                    seg.append(alphabet[x//64]+alphabet[x%64]+chr(97+last))
                    last=value
            seg.append(alphabet[ids.width//64]+alphabet[ids.width%64]+chr(97+last))
            rows.append("".join(seg))
        map_strings[view]=rows
        for key,mask in masks.items():
            if not mask.getbbox(): continue
            x0,y0,x1,y1=mask.getbbox()
            cy=(y0+y1)//2; center=(x0+x1)//2
            # Use a visible ID texel, even when the part surrounds an empty joint.
            anchor=None
            for radius in range(max(y1-y0,2)):
                yy=min(y1-1,cy+radius//2) if radius%2==0 else max(y0,cy-radius//2-1)
                xs=[xx for xx in range(x0,x1) if mask.getpixel((xx,yy))]
                if xs:
                    anchor=(min(xs,key=lambda xx:abs(xx-center)),yy);break
            if anchor:
                anchors[(view,key)]=(PLATE[0]+(anchor[0]+.5)*PLATE[2]/720,PLATE[1]+(anchor[1]+.5)*PLATE[3]/840)
            for mode,color in [("pick",(48,132,117)),("limited",(212,107,16)),("failed",(205,38,49))]:
                if mode!="pick" and mode not in alert_modes.get(key,[]): continue
                scaled=mask.resize(PLATE[2:],Image.Resampling.NEAREST)
                rim=ImageChops.subtract(scaled,scaled.filter(ImageFilter.MinFilter(5)))
                layer=Image.new("RGBA",scaled.size,color+(0,))
                hatch=Image.new("L",scaled.size,44 if mode=="pick" else 79)
                d=ImageDraw.Draw(hatch)
                for offset in range(-scaled.height,scaled.width,11):
                    d.line((offset,0,offset+scaled.height,scaled.height),fill=108 if mode=="pick" else 154,width=2)
                layer.putalpha(ImageChops.lighter(ImageChops.multiply(scaled,hatch),rim))
                bounds=layer.getbbox()
                name=f"{view}-{key}-{mode}"
                crop=layer.crop(bounds)
                crop.save(OUT/(name+".png"))
                image_places[name]=(PLATE[0]+bounds[0]+crop.width/2,PLATE[1]+bounds[1]+crop.height/2)
    for key in ["side","back","arm","rifle","launcher","shield","fin"]:
        src=Image.open(art/(key+".png")).convert("RGBA")
        size=(238,187) if key=="arm" else PLATE[2:] if key in ["side","back"] else (98,59)
        if key in ("side","back"): src=tonal(src)
        ImageOps.contain(src,size,method=Image.Resampling.LANCZOS).save(OUT/(key+".png"))
    # Small component photographs use the shared registered pick pass as the cutout.
    raw=Image.open(art/"front.png").convert("RGBA")
    ids=Image.open(art/"front_id.png").convert("RGBA")
    for key in PARTS:
        if key in ("r_arm","rifle","launcher","shield") or key.startswith("fin"):
            source=Image.open(art/(("arm" if key=="r_arm" else "fin" if key.startswith("fin") else key)+".png")).convert("RGBA")
        else:
            rgb=tuple(colors[key])
            mask=Image.new("L",ids.size)
            mask.putdata([255 if p[:3]==rgb and p[3]>=128 else 0 for p in ids.getdata()])
            source=raw.copy();source.putalpha(mask);source=source.crop(mask.getbbox())
        ImageOps.contain(tonal(source),(213,183),method=Image.Resampling.LANCZOS).save(OUT/(key+"-detail.png"))
    glass().save(OUT/"inspection-glass.png")
    optic(556,554).save(OUT/"inspection-scale.png")
    optic(556,554,compass=True).save(OUT/"network-scale.png")
    return image_places,map_strings,anchors
