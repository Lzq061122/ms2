"""Recomposed sheets after independent readings of the native-size and thumbnail images."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *
from composition.screens import mast,condition,badge,perc,aux,footer,witness,section_mark
from graphics.instruments import ring

def secondary(p,d,x,y,uid="remote-summary"):
    lost=d["parts"]["fin4"]["status"]=="failed"
    c=p["fault"] if lost else p["muted"]
    glyph=path("M0 8h9m8 0h9m-17 -4l6 8m-1 -10l-4 10","none",c,2) if lost else path("M0 8h25","none",c,2)+circ(13,8,3,p["bg"],c,1.8)
    return div(uid,at(x,y,glyph+cap(35,14,"04  LINK LOST" if lost else "REMOTE BUS  /  6 ONLINE",19,c)),"parts.fin4.status")
def terminal(x,y,ref,c,p):
    return g(circ(x,y,12,p["bg"],c,1.7)+cap(x,y+4,ref,11,c,"middle"))
def paired(x,y,k,p):
    return at(x,y,section_mark(0,-14,k,p))
def guide(x1,y1,x2,y2,p):
    return line(x1,y1,x2,y2,p["line"],1,'stroke-dasharray="6 5 1 5"')
def atlas(case,view="overview",old=False):
    p=PAPER;q=NIGHT;d=FIX[case];st,c,status=condition(p,d);v=d["parts"]["r_arm"]["value"];_,dc,_=condition(q,d)
    ink=p["ink"];mu=p["muted"]
    s=[mast(p,"FT–01" if old else "OP3",view),
       cap(44,104,"DRIVE DIAGNOSTICS",16,mu),num(40,185,"Right arm",88,ink),
       badge(493,105,st,c,"primary-alert"),txt(533,124,status,33,c,"Barlow Condensed","600"),
       secondary(p,d,491,153),line(861,91,861,192,p["line"]),cap(888,109,"AVAILABLE OUTPUT",17,mu),
       perc(883,190,v,c,97,"output"),line(43,211,1238,211,ink,2)]
    # A physically adjacent reverse field separates the registered whole machine from the extracted arm.
    frame="M42 233H473L557 317V658L461 754H42Z"
    s += [path(frame,q["bg"]),path("M41 232h431l85 85v37","none",p["ink"],3),
          path("M50 741h404l87 -88","none",q["line"],1),cap(65,269,"A    /    "+("EXPOSED FRAME" if view=="structure" else "ASSEMBLY LOCATOR"),18,q["muted"])]
    for y0 in (313,398,483,568,653):
        s.append(line(62,y0,74,y0,q["line"],2))
    body=("ft-frame" if view=="structure" else "ft-front") if old else ("cutaway" if view=="structure" else "oblique")
    b=(106,280,373,451)
    s.append(plate(body,*b,"night",st,"locator"))
    key="r_arm" if old else "r_el_link";ax,ay=anchor(body,key,*b)
    s.extend([witness(ax,ay,20,dc),path(f"M{n(ax-17)} {n(ay+9)}L94 {n(ay+39)}H67","none",dc,1.8),
              cap(69,n(ay+61),"R. ARM",18,dc),cap(65,720,"OP3" if not old else "FT–01",18,q["muted"])])
    s+= [paired(587,263,"A",p),cap(637,263,"RIGHT ARM    /    EXPLODED VIEW",18,mu),
          path("M570 281h540l29 29h98","none",p["line"],1)]
    # A three-link exploded projection keeps the axes and slope of the assembled arm.
    component="ft-arm" if old else "exploded"
    b2=(602,307,438,417) if view!="detail" else (577,292,509,452)
    s.append(plate(component,*b2,"paper","ok","right-arm-study"))
    if not old:
        for code,key,label,y0 in [("A1","r_sho_pitch_link","Shoulder pitch",347),("A2","r_sho_roll_link","Shoulder roll",455),("A3","r_el_link","Elbow link",595)]:
            u,w=anchor(component,key,*b2)
            # The horizontal label end is quiet; the filled dot picks precisely one connected piece.
            s += [leader(u,w,1042,y0+2,p["muted"]),cap(1053,y0,code,15,mu),txt(1053,y0+29,label,26,ink)]
    else:s.extend([cap(1053,365,"A    /    RIGHT ARM",18,mu),txt(1053,395,"FT–01 fixture",23,ink)])
    s += [guide(574,730,1229,730,p),cap(582,757,"ASSEMBLY-LEVEL READING",15,mu),
          txt(1227,757,"Individual joint condition unmeasured",19,mu,anchor="end"),
          aux(p,d,795),footer(p,case)]
    return svg("".join(s),p)

def scope(case,view="overview",iteration=2):
    p=NIGHT;d=FIX[case];st,c,status=condition(p,d);v=d["parts"]["r_arm"]["value"];ink=p["ink"];mu=p["muted"]
    s=[mast(p,"OP3",view)]
    # The optical field is clipped along the exploded spindle axis, rather than boxing four independent panels.
    field="M361 234L525 78H1238V569L1024 781H494L361 648Z"
    s.extend([path(field,p["panel"]),path("M360 244l167 -167h709","none",p["line"],1.6),
              path("M487 780h536l215 -211","none",p["line"],2)])
    for i in range(13):
        x=1027+i*15;y=778-i*15
        s.append(line(x,y,x+5,y+5,p["line"],1.4))
    s.extend([cap(44,113,"RIGHT ARM   /   DRIVE",19,mu),num(40,183,"Isolation",82,ink),
         badge(46,226,st,c,"drive-alert"),txt(87,247,status,31,c,"Barlow Condensed","600"),
         cap(46,299,"AVAILABLE OUTPUT",17,mu),perc(39,411,v,c,125,"drive-percent"),
         secondary(p,d,48,442),line(45,485,306,485,p["line"]),cap(46,515,"ASSEMBLY LOCATOR",16,mu)])
    name="cutaway" if view=="structure" else "oblique";bx=(85,528,225,228)
    s.append(plate(name,*bx,"night",st,"locator"))
    u,w=anchor(name,"r_el_link",*bx)
    s.extend([witness(u,w,12,c),leader(u,w,49,687,c,-1),cap(48,712,"R. ARM",15,c)])
    # The output scale is complete even at zero; it is intentionally distinct from the object's spindle axis.
    s.extend([line(48,422,294,422,p["line"],3),
              div("output-scale",line(48,422,48+246*v/100,422,c,3) if v else path("M44 418l8 8m0 -8l-8 8","none",c,2),"parts.r_arm.value")])
    for i in range(11):s.append(line(48+24.6*i,425,48+24.6*i,430 if i%5==0 else 427,p["line"]))
    s += [cap(562,113,"SECTION STUDY     /     ROLLING BEARING",19,mu),cap(1218,113,"B – B",17,p["good"],"end"),
          txt(561,145,"Illustrative mechanism",23,ink)]
    mech="bearing-open" if view!="structure" else "bearing-closed"
    b=(475,168,696,525) if view!="detail" else (412,146,788,572)
    # Registration witness follows the coaxial separation; all coding is outside the rolling surface.
    s.append(guide(398,622,1171,196,p))
    s.append(plate(mech,*b,"night","ok","section"))
    for key,label,endx,endy,side in [("outer-race","OUTER RACE",506,512,-1),("inner-race","INNER RACE",930,681,1),("splined-sleeve","SPINDLE",1150,199,1)]:
        a,b0=anchor(mech,key,*b)
        if iteration>=3 and key=="inner-race" and mech=="bearing-open":
            # See the point picked from the visible lower-right quadrant of the per-part mask.
            sw,sh=REG[mech]["size"];scale=min(b[2]/sw,b[3]/sh)
            xx,yy=REG[mech]["anchors"]["inner-race-leader"]
            a=b[0]+(b[2]-sw*scale)/2+xx*scale
            b0=b[1]+(b[3]-sh*scale)/2+yy*scale
        s += [leader(a,b0,endx,endy,p["muted"],side),cap(endx+(8 if side>0 else -8),endy+5,label,15,mu,"start" if side>0 else "end")]
        if iteration>=3 and key=="inner-race":s.append(circ(a,b0,4.2,p["bg"],p["lit"],1.6))
    s.append(cap(546,749,"EXPLANATORY SECTION  /  INDEPENDENT OF OP3 GEOMETRY",16,mu))
    s.extend([aux(p,d,795,True),footer(p,case)])
    return svg("".join(s),p)
def run():
    for case in "ABCD":
        for name,fn in (("atlas",atlas),("scope",scope)):
            save(f"composition/r2/{name}-{case}",fn(case))
if __name__=="__main__":run()
