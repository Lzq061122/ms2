"""Register the studio-light photograph to the ink separations, maintaining one editable finish per part."""
from pathlib import Path
import sys,base64,io,json
import numpy as np
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *
D=ROOT/"mechanical"
def make_finishes():
    name="bearing-open";src=D/"passes"
    form=np.array(Image.open(src/(name+"-form.png")).convert("RGBA"))
    ids=np.array(Image.open(src/(name+"-links.png")).convert("RGBA"))
    photo=np.array(Image.open(src/(name+"-beauty.png")).convert("RGBA"))
    y,x=np.where(form[:,:,3]>127);x0=max(0,x.min()-4);y0=max(0,y.min()-4)
    spec=json.loads((src/"bearing-links.json").read_text())[name]
    imgs=[]
    for key,rec in spec.items():
        if rec["role"] not in ("ball","spindle","race","fastener","cage"):continue
        mask=(ids[:,:,0]==rec["id"]) & (ids[:,:,3]>127) & (photo[:,:,3]>127)
        y,x=np.where(mask)
        if len(x)<5:continue
        a,b,c,e=x.min(),y.min(),x.max()+1,y.max()+1
        chip=photo[b:e,a:c].copy();chip[:,:,3]=mask[b:e,a:c]*255
        enc=io.BytesIO();Image.fromarray(chip).save(enc,"PNG",optimize=True)
        data=base64.b64encode(enc.getvalue()).decode()
        opacity=.87 if rec["role"] in ("ball","race") else .70
        imgs.append(f'<image id="finish-{key}" data-part="{key}" x="{a-x0}" y="{b-y0}" width="{c-a}" height="{e-b}" opacity="{opacity}" href="data:image/png;base64,{data}"/>')
    (D/"plates/bearing-finish.fragment").write_text("".join(imgs))
def finish(box,uid="studio-finish"):
    x,y,w,h=box;sw,sh=REG["bearing-open"]["size"];s=min(w/sw,h/sh)
    raw=(D/"plates/bearing-finish.fragment").read_text()
    return g(raw,f'id="{uid}" transform="translate({n(x+(w-sw*s)/2)} {n(y+(h-sh*s)/2)}) scale({s:.7f})"')
def standalone():
    p=NIGHT;mu=p["muted"];ink=p["ink"];gr=p["good"];s=[]
    s.extend([cap(60,64,"REGZ    /    MECHANISM LIBRARY",23,mu),cap(1738,64,"ORIGINAL MODEL    /    PLATE 02",22,mu,"end"),
              line(60,87,1738,87,p["line"],2),cap(63,172,"SECTION     B – B",23,gr),num(57,288,"Rolling contact",112,ink),
              txt(63,340,"Housing, raceways and spindle",34,mu)])
    b=(433,123,1020,861)
    s.append(guide_line(258,896,1534,149,p))
    s.append(plate("bearing-open",*b,"night",uid="cut-assembly"));s.append(finish(b))
    for key,label,x,y,side in [("outer-race","Outer race",326,596,-1),("ball-13","Rolling element",343,793,-1),("inner-race","Inner race",1251,876,1),("splined-sleeve","Hollow spindle",1456,304,1)]:
        if key not in REG["bearing-open"]["anchors"]:continue
        a,b0=anchor("bearing-open",key,*b);s+= [leader(a,b0,x,y,p["muted"],side),txt(x+side*12,y+7,label,27,ink,anchor="start" if side>0 else "end")]
    s += [line(60,992,1738,992,p["line"],2),cap(62,1034,"AS ASSEMBLED",20,mu),
          plate("bearing-closed",64,1053,237,157,"night",uid="assembled"),
          cap(389,1042,"CUT SURFACE",20,mu),rect(389,1075,79,47,"#cb9668"),rect(389,1075,79,47,"url(#cut-ink)"),
          txt(389,1168,"Open sector",23,ink),cap(739,1042,"RETAINED ELEMENTS",20,mu),num(735,1129,"16",80,ink),
          txt(739,1168,"Balls in one cage",23,ink),cap(1141,1042,"ILLUSTRATIVE ASSEMBLY",20,mu),
          txt(1141,1105,"Original section geometry",31,ink),txt(1141,1145,"Independent of the OP3 link model",23,mu)]
    save("mechanical/rolling-contact",svg("".join(s),p,1800,1250))
def guide_line(x,y,x2,y2,p):return line(x,y,x2,y2,p["line"],1.5,'stroke-dasharray="12 7 2 7"')
if __name__=="__main__":make_finishes();standalone()
