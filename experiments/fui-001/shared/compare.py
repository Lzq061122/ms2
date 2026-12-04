"""Project two route captures through the SAME screen at two sizes on a 1080p raster.
This optical comparison is supplementary to live input on the Godot 3D bench."""
from pathlib import Path
from math import sin,cos,radians
import numpy as np
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parents[1]
out=root/"evidence"/"comparison"
out.mkdir(parents=True,exist_ok=True)
f=ImageFont.truetype(str(root/"shared/fonts/BarlowCondensed-SemiBold.ttf"),25)
thumb=Image.new("RGB",(1440,576),"#111520")
for j,(key,path) in enumerate([("D","D/final/arm.png"),("Web","Web/limited.png"),
                              ("D-C","D/final/C-airframe.png"),("Web-C","Web/failure.png")]):
    im=Image.open(root/"evidence"/path).convert("RGB")
    assert im.size==(1280,1024)
    if j<2:
        thumb.paste(im.resize((720,576),Image.Resampling.LANCZOS),(720*j,0))
    src=np.array([(0,0),(1280,0),(1280,1024),(0,1024)],float)
    for width in (480,720):
        yaw,pitch = radians(-15),radians(6)
        X=(src[:,0]-640)/640;Y=(src[:,1]-512)/640
        x=X*cos(yaw);z=-X*sin(yaw);y=Y*cos(pitch)-z*sin(pitch);z=Y*sin(pitch)+z*cos(pitch)
        dst=np.column_stack([x/(3.1-z),y/(3.1-z)])
        dst=(dst-dst.mean(axis=0))*(width/np.ptp(dst[:,0]))+[960,540]
        system=[];rhs=[]
        for (u,v),(sx,sy) in zip(dst,src):
            system.extend([[u,v,1,0,0,0,-sx*u,-sx*v],[0,0,0,u,v,1,-sy*u,-sy*v]])
            rhs.extend([sx,sy])
        coeff=np.linalg.solve(system,rhs)
        warp=im.convert("RGBA").transform((1920,1080),Image.Transform.PERSPECTIVE,coeff,Image.Resampling.BICUBIC)
        base=Image.new("RGB",warp.size,"#0e1019");base.paste(warp,mask=warp.getchannel("A"))
        draw=ImageDraw.Draw(base);draw.text((44,1008),f"{key}    /    1280 × 1024 source    /    {width} px projected width",font=f,fill="#cad1de")
        base.save(out/f"{key}-{width}.png",optimize=True)
thumb.save(out/"side-by-side.jpg",quality=94,subsampling=0)

