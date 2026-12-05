"""Build only the original material and exterior layers. No screen contains baked instrument data."""
from pathlib import Path
import math
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ART = Path(__file__).resolve().parents[1] / "art"
rng = random.Random(173)
noise = np.random.default_rng(173)
W, H = 2880, 520
yy, xx = np.mgrid[0:H, 0:W]
def grain(w, h, scale):
    field = noise.normal(128, 36, (max(2,h//scale), max(2,w//scale))).clip(0,255).astype("uint8")
    return np.asarray(Image.fromarray(field).resize((w,h),Image.Resampling.BICUBIC),dtype=float)-128
def bitmap(arr):
    return Image.fromarray(np.clip(arr,0,255).astype("uint8"))
progress = np.clip(yy / 410, 0, 1) ** 1.8
sky = np.array([16,30,45]) + progress[:,:,None]*[101,100,86]
wisp = grain(W,H,84)*.23 + grain(W,H,27)*.08 + noise.normal(0,1.4,(H,W))
sky += wisp[:,:,None]
# Terminator across a stony satellite, lit from the upper left.
px, py, rad = 1760, 107, 86
sx, sy = (xx-px)/rad,(yy-py)/rad
rr=sx*sx+sy*sy
sz=np.sqrt(np.maximum(0,1-rr))
illum=np.maximum(0,-.85*sx-.38*sy+.12*sz)
rock = grain(W,H,9)*.35+grain(W,H,29)*.65
disk = np.array([32,50,62])+illum[:,:,None]*(np.array([191,174,144])+rock[:,:,None])
sky=np.where((rr<=1)[:,:,None], disk*.84+sky*.16,sky)
pan=bitmap(sky)
p=ImageDraw.Draw(pan)
for _ in range(320):
    x,y=rng.randrange(W),rng.randrange(255)
    if (x-px)**2+(y-py)**2>rad**2:
        v=rng.randrange(75,163)
        p.point((x,y),fill=(v,v+5,v+9))
for layer,(base,amp,col,facets) in enumerate([(342,45,(105,113,116),22),(374,53,(86,96,104),20),(393,65,(68,76,85),18),(451,78,(46,54,63),26)]):
    ridge=[]
    for x in range(-32,W+64,16):
        height=base+amp*(.37*math.sin(x/151+layer)+.34*math.sin(x/72+layer*2)+.19*math.sin(x/31)+.09*math.sin(x/13))+rng.uniform(-5,5)
        ridge.append((x,int(height)))
    p.polygon(ridge+[(W+40,H+4),(-40,H+4)],fill=col)
    for (x,y),(x2,y2) in zip(ridge,ridge[1:]):
        v=rng.uniform(-8,9) + (y2-y)*.4
        tail=(x+rng.randint(-facets,facets),y+rng.randint(15,48))
        p.polygon([(x,y),(x2,y2),tail],fill=tuple(int(c+v) for c in col))
# An original abandoned survey gantry gives the exterior a recognizable scale.
for x,base,height in [(1210,386,50),(1234,383,72),(1260,384,40),(2085,407,63)]:
    p.polygon([(x-4,base),(x+2,base-height),(x+6,base-height),(x+9,base)],fill=(45,55,64))
    p.line((x-17,base-height+17,x+24,base-height+4),fill=(52,63,71),width=3)
    p.line((x+4,base-height-9,x+4,base-height+4),fill=(76,85,88),width=2)
    p.point((x+4,base-height-9),fill=(255,198,127))
pan=bitmap(np.asarray(pan,float)+noise.normal(0,1.5,(H,W,1)))
pan.save(ART/"range.jpg",quality=93,subsampling=0)

W,H=1440,900
base=Image.new("RGBA",(W,H))
d=ImageDraw.Draw(base)
def plate(points, fill, lip=(103,108,100)):
    d.polygon(points,fill=fill)
    d.line(points+[points[0]],fill=(17,23,23),width=7)
    d.line(points[:-1],fill=lip,width=2)
plate([(0,0),(95,0),(42,106),(0,210)],(49,58,57))
plate([(W,0),(W-95,0),(W-42,106),(W,210)],(49,58,57))
plate([(0,341),(134,397),(392,420),(482,379),(958,379),(1048,420),(1306,397),(1440,341),(1440,900),(0,900)],(52,60,58))
plate([(0,386),(386,435),(431,469),(423,798),(369,835),(0,794)],(70,75,69))
plate([(1440,386),(1054,435),(1009,469),(1017,798),(1071,835),(1440,794)],(70,75,69))
plate([(431,440),(470,391),(970,391),(1009,440),(1002,807),(955,842),(485,842),(438,807)],(81,83,72))
# Edge polish, seam grime, rivets and recessed air returns follow actual plates.
for x,y in [(19,411),(399,451),(440,429),(475,416),(963,416),(1002,429),(1041,451),(1421,411),(21,780),(403,793),(452,796),(984,796),(1035,793),(1417,780),(57,38),(1383,38)]:
    d.ellipse((x-7,y-7,x+7,y+7),fill=(22,27,26),outline=(118,118,99),width=1)
    d.ellipse((x-4,y-5,x+4,y+3),fill=(74,78,71))
    d.line((x-3,y+2,x+3,y-2),fill=(26,31,31),width=2)
for side in [0,1]:
    for j in range(12):
        x=50+j*13 if side==0 else 1238+j*13
        y=827+int((x if side==0 else W-x)*.056)
        d.polygon([(x,y),(x+7,y+1),(x+1,y+15),(x-6,y+14)], fill=(23,29,29))
    for j in range(4):
        x=272+12*j if side==0 else 1117+12*j
        d.polygon([(x,855),(x+8,855),(x,869),(x-8,869)], fill=(156,125,72))
font=ImageFont.truetype(str(ART/"BarlowCondensed-SemiBold.ttf"),18)
d.text((46,866),"FT–01    /    SERVICE ACCESS",font=font,fill=(172,173,151))
d.text((1190,866),"RANGE INSTRUMENT GROUP",font=font,fill=(172,173,151))
arr=np.array(base,dtype=float)
surface=grain(W,H,42)*.11+grain(W,H,6)*.10+noise.normal(0,2.8,(H,W))
arr[:,:,:3]+=surface[:,:,None]
base=bitmap(arr)
# Clip wear to the physical structure.
wear=Image.new("RGBA",(W,H))
wd=ImageDraw.Draw(wear)
for _ in range(4000):
    x=rng.randrange(W);y=rng.randrange(H)
    if base.getpixel((x,y))[3]:
        wd.line((x,y,x+rng.randrange(1,8),y-rng.randrange(0,3)),fill=(202,198,164,rng.randrange(8,40)))
base=Image.alpha_composite(base,wear)
base.save(ART/"casting.png")

# Each colour in the frozen ID pass identifies one visible mesh, including occlusion.
import json
ids = np.array(Image.open(ART/"front_id.png").convert("RGB"), dtype=float)
key = json.loads((ART/"regions.json").read_text())["r_arm"]
selected = np.sum((ids-key)**2, axis=2) < 160
rgba = np.zeros((*selected.shape,4),dtype="uint8")
rgba[selected] = [255,145,79,157]
Image.fromarray(rgba).save(ART/"arm-lit.png")

