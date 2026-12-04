"""Compare two status-screen compositions at equal scale, prior to UI construction."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
folder = Path(__file__).resolve().parents[2] / "evidence" / "D"
folder.mkdir(parents=True, exist_ok=True)
font = ImageFont.truetype("arial.ttf", 18)
for name, panels in {
    "axial": [(18,60,105,385,"LIVE"),(118,60,438,385,"FRONT"),(450,60,620,385,"DETAIL"),(18,405,620,486,"STORES")],
    "bench": [(18,60,260,270,"FRONT"),(275,60,620,270,"ARM SECTION"),(18,287,620,410,"SYSTEM STRIP"),(18,425,620,486,"STORES")],
}.items():
    im = Image.new("RGB",(640,512),"#14131f")
    dr=ImageDraw.Draw(im)
    dr.text((18,17),"FT-01   /   STATUS",font=font,fill="#cfcbe3")
    for x,y,r,b,t in panels:
        dr.rectangle((x,y,r,b), fill="#242135",outline="#5c5876")
        dr.text((x+9,y+8),t,font=font,fill="#aca7c3")
        if t=="FRONT":
            cx=(x+r)//2; cy=(y+b)//2; s=(b-y)/260
            pts=[(-10,-67),(9,-67),(9,-55),(28,-49),(36,-32),(38,3),(32,14),(26,10),(21,-17),(17,-1),(21,20),(17,48),(19,68),(6,68),(3,30),(-3,30),(-5,68),(-20,68),(-17,45),(-21,18),(-17,-2),(-21,-17),(-25,8),(-33,14),(-37,2),(-34,-34),(-26,-50),(-9,-54)]
            dr.polygon([(cx+a*s,cy+v*s) for a,v in pts], fill="#938baf")
        if t=="ARM SECTION":
            dr.ellipse((x+76,y+62,r-136,b-62),outline="#b19ca7",width=4)
            dr.line((x+143,y+125,r-60,b-55),fill="#9d91aa",width=19)
    im.save(folder/f"sketch-{name}.png")
