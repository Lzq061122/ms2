from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *
from graphics.instruments import bus,thermal,reservoir,relays,ring,selector

def rough(kind):
    p=NIGHT if kind=="sweep" else PAPER
    s=[cap(46,52,"OP3    /    SYSTEM MONITOR",20,p["muted"]),line(46,73,1230,73,p["line"],2)]
    if kind=="folio":
        s += [num(44,155,"Actuator survey",80,p["ink"]),cap(48,197,"RIGHT ARM   /   OUTPUT LIMITED",22,p["accent"]),
              plate("oblique",52,240,590,613,state="limited",uid="main"),
              line(695,230,695,861,p["line"]),cap(740,265,"RIGHT ARM",22,p["ink"]),
              num(730,417,"62%",155,p["accent"]),plate("exploded",763,444,387,375,uid="detail"),
              line(48,870,1230,870,p["ink"]),at(55,914,bus(p,91)),at(345,914,thermal(p,57)),
              at(654,914,reservoir(p,85)),cap(931,914,"REMOTE LINK",18,p["muted"]),at(930,917,g(relays(p,FIX["B"]), 'transform="scale(.8)"'))]
    if kind=="sweep":
        s += [num(47,160,"Drive monitor",78,p["ink"]),arc(640,490,270,0,359.9,p["line"],2),
              arc(640,490,254,130,358,p["faint"],12),plate("elevation",443,218,390,560,"night","limited","main"),
              cap(60,330,"AVAILABLE OUTPUT",22,p["muted"]),num(55,440,"62%",108,p["accent"]),
              cap(60,485,"RIGHT ARM",25,p["accent"]),plate("arm",948,377,237,310,"night",uid="detail"),
              line(55,825,1225,825,p["line"]),at(62,880,bus(p,91)),at(313,880,thermal(p,57)),at(555,880,reservoir(p,85)),at(834,872,relays(p,FIX["B"]))]
    if kind=="sequence":
        s += [num(44,158,"Drive isolation",80,p["ink"]),cap(48,204,"FROM ASSEMBLY TO JOINT",20,p["muted"]),
              path("M65 673L430 673 653 462 1028 462","none",p["line"],7)]
        for name,box,k,word in [("elevation",(55,308,310,478),"01","Locate"),("arm",(434,292,315,358),"02","Isolate"),("exploded",(844,240,323,329),"03","Inspect")]:
            x,y,w,h=box
            s.extend([plate(name,*box,state="limited",uid="sequence-"+k),num(x,y+h+69,k,54,p["accent"]),txt(x+66,y+h+60,word,31,p["ink"])])
        s.extend([cap(842,780,"AVAILABLE OUTPUT",21,p["muted"]),num(835,897,"62%",118,p["accent"]),at(58,918,selector(p,"detail"))])
    save("composition/explorations/"+kind,svg("".join(s),p))
if __name__=="__main__":
    for name in ("folio","sweep","sequence"): rough(name)
