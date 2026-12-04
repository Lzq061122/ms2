from PIL import Image, ImageDraw, ImageFont, ImageOps
from layout import EVIDENCE, SHARED
EVIDENCE.mkdir(parents=True,exist_ok=True)
bold=ImageFont.truetype(str(SHARED/"fonts/BarlowCondensed-SemiBold.ttf"),24)
for variant in ["inspection-rack","service-bench"]:
    canvas=Image.new("RGB",(640,512),"#101b20"); d=ImageDraw.Draw(canvas)
    d.text((18,10),"FT / 01     SYSTEMS MONITOR",font=bold,fill="#dceadd")
    boxes=[(16,70,380,359,"front"),(396,70,622,272,"arm"),(396,284,622,359,"side")] if variant=="inspection-rack" else [(16,70,192,315,"front"),(205,70,622,240,"arm"),(205,252,622,315,"back")]
    for l,t,r,b,key in boxes:
        d.rectangle((l,t,r,b),fill="#99ac9f")
        src=Image.open(SHARED/"art"/(key+".png")).convert("RGBA")
        src=ImageOps.contain(src,(r-l,b-t-8)); canvas.paste(src,(l+(r-l-src.width)//2,t+4),src)
    for j,k in enumerate(["rifle","launcher","shield","fin"]):
        x=16+j*153;d.line((x,389,x+137,389),fill="#c6a771")
        d.text((x,396),k.upper(),font=bold,fill="#bdcbbf")
    canvas.save(EVIDENCE/(variant+".png"))
