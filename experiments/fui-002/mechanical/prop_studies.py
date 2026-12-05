"""Exterior-only fictional equipment illustrations drawn as layered planar reliefs."""
from pathlib import Path
import sys,math
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *
# A common axonometric recession direction unites the four otherwise different silhouettes.
P=["#192c39","#334c58","#54727a","#87a39a","#b6c6ac","#e1e4c9"]
O=["#52362f","#8d5641","#bd7956","#edb779"]
def poly(pts,fill,stroke=None,w=1):return path("M"+" ".join(f"{x},{y}" for x,y in pts)+"Z",fill,stroke or fill,w)
def slab(points,z,face,side=P[1],top=P[3],uid="plate"):
    dx,dy=z,-z*.67;s=[]
    s.append(poly([(x+dx,y+dy) for x,y in points],top,P[0],1))
    for i,(x,y) in enumerate(points):
        nx,ny=points[(i+1)%len(points)]
        s.append(poly([(x,y),(nx,ny),(nx+dx,ny+dy),(x+dx,y+dy)],top if nx>x else side,P[0],.9))
    s.append(poly(points,face,P[0],1.7))
    return g("".join(s),f'data-part="{uid}"')
def boss(x,y,r):
    return circ(x,y,r,P[1],P[0],1)+arc(x,y,r-1.6,182,316,P[5],1)+circ(x,y,r*.43,P[0],P[3],.8)
def stamped(x,y,scale=1):
    return at(x,y,g(path("M0 7l7 -7h4l-7 7zm8 0l7 -7h4l-7 7z",P[5]),f'transform="scale({scale})"'))
def vees(x,y,count,pitch,skew=1):
    return "".join(path(f"M{x+i*pitch} {y}l6 -7h7l-6 7Z",P[0],P[3],.7) for i in range(count))
def rifle():
    s=[]
    s+=[slab([(22,99),(67,76),(113,79),(133,68),(201,68),(224,80),(291,78),(294,99),(169,115),(120,106),(67,107),(34,125),(20,122)],11,P[2],uid="spine"),
        slab([(100,104),(131,107),(116,150),(98,158),(88,151)],10,P[1],uid="grip"),
        slab([(133,112),(161,111),(150,132),(123,136),(124,129),(145,124)],6,P[3],uid="lower-frame"),
        slab([(166,70),(235,64),(278,67),(298,80),(282,96),(190,98),(161,88)],13,P[4],uid="forward-mantle"),
        slab([(262,73),(347,67),(380,70),(379,83),(278,89)],8,P[2],uid="emitter-shroud"),
        slab([(337,65),(382,60),(398,67),(397,84),(380,88),(339,85)],8,P[3],uid="tip-shell"),
        slab([(57,78),(97,68),(154,69),(168,79),(153,97),(109,102),(59,95)],12,P[3],uid="central-cheek"),
        slab([(108,65),(113,48),(144,46),(152,53),(146,67)],7,P[1],uid="dorsal-case"),
        slab([(181,96),(230,94),(244,104),(232,119),(194,120),(173,109)],8,P[2],uid="under-panel"),
        path("M65 83l29 -9h32l-8 8H87l-11 8Z",P[2]),path("M186 76l45 -4 19 3 -8 5 -54 6z",P[5]),
        path("M345 72l35 -4 9 4 -43 5z",P[1]),vees(192,92,6,12),stamped(134,77,.85)]
    for x,y,r in [(64,91,3),(150,88,3),(178,84,2.4),(227,110,3),(276,80,3),(348,80,2.3)]:s.append(boss(x,y,r))
    return "".join(s)
def launcher():
    s=[slab([(21,72),(61,53),(250,50),(340,59),(365,76),(354,102),(92,111),(31,99)],16,P[2],uid="outer-body"),
        slab([(51,60),(86,51),(138,49),(152,58),(149,90),(133,103),(83,107),(55,98)],15,P[4],uid="rear-sleeve"),
        slab([(150,56),(223,54),(249,62),(241,90),(163,101),(152,87)],11,P[1],uid="bridge"),
        slab([(236,59),(289,58),(311,67),(304,91),(286,99),(239,95)],12,P[3],uid="front-sleeve"),
        slab([(302,63),(337,60),(363,67),(374,84),(360,101),(320,103),(301,92)],13,P[4],uid="front-collar"),
        slab([(118,103),(148,98),(156,107),(138,139),(115,137)],9,P[1],uid="grip"),
        slab([(165,98),(215,95),(224,102),(213,117),(176,125),(160,116)],10,P[3],uid="mount"),
        slab([(27,75),(49,66),(51,96),(34,102),(18,93)],8,P[3],uid="aft-cap"),
        path("M76 74l8 -11 49 -5 -11 11z",P[5]),path("M75 94l12 -4 40 -4 -7 7 -39 4z",P[2]),
        path("M166 68l64 -4 -3 4 -59 7z",O[2]),vees(167,88,6,10),stamped(272,73)]
    for x,y in [(62,87),(138,80),(247,85),(292,87),(323,92),(355,84)]:s.append(boss(x,y,3.1))
    return "".join(s)
def shield():
    s=[slab([(103,17),(168,32),(201,65),(183,153),(127,245),(74,207),(43,122),(50,58)],13,P[2],uid="backing"),
        slab([(100,24),(126,37),(115,105),(87,133),(55,100),(62,61)],10,P[4],uid="upper-port"),
        slab([(134,40),(166,44),(190,68),(176,122),(140,136),(119,104)],10,P[3],uid="upper-starboard"),
        slab([(63,116),(96,143),(115,201),(123,230),(88,198),(68,153)],9,P[3],uid="left-skirt"),
        slab([(104,143),(140,143),(175,130),(158,169),(129,226),(119,187)],10,P[4],uid="lower-keel"),
        slab([(100,51),(116,56),(106,99),(95,113),(89,100)],5,O[2],uid="identification-flash"),
        path("M142 55l18 4 15 15 -7 26 -10 -8 3 -15 -22 -11z",P[2]),
        path("M131 152l21 -6 -20 46 -8 6 3 -27z",P[2]),stamped(68,77,.88)]
    for x,y in [(72,65),(87,117),(151,117),(161,76),(104,165),(134,161)]:s.append(boss(x,y,3.3))
    return "".join(s)
def fin():
    s=[slab([(35,34),(60,23),(84,29),(93,49),(84,158),(65,200),(43,192),(33,153)],12,P[2],uid="root"),
        slab([(40,39),(60,31),(77,36),(81,53),(67,127),(45,137),(39,124)],7,P[4],uid="outer-leaf"),
        slab([(74,116),(88,100),(86,178),(64,209),(54,198)],7,P[3],uid="sliding-leaf"),
        slab([(32,122),(49,116),(62,123),(60,148),(39,157),(29,147)],5,P[1],uid="hinge"),
        path("M48 52l12 -7 10 3 -5 27 -6 5 2 -21 -14 7z",P[2]),
        path("M47 92l15 -7 -2 9 -13 9z",O[2]),boss(45,137,7),boss(62,42,2.3),stamped(42,113,.64)]
    return "".join(s)
def layout():
    p=PAPER;ink=p["ink"];mu=p["muted"];s=[cap(52,54,"EXTERNAL EQUIPMENT   /   EXTERIOR FORM STUDIES",20,mu),num(48,146,"Field equipment",86,ink),
        txt(52,185,"Independent prop studies for the test display",25,mu),line(52,214,1548,214,ink,2)]
    for name,fn,box,loc in [("Rifle",rifle,(425,195),(55,256,1.40)),("Launcher",launcher,(413,176),(722,250,1.30)),("Shield",shield,(242,270),(69,655,1.26)),("Remote unit",fin,(125,230),(448,663,1.36))]:
        x,y,scale=loc
        s.extend([g(fn(),f'transform="translate({x} {y}) scale({scale})"'),cap(x,y+box[1]*scale+24,name.upper(),20,ink)])
        standalone=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {box[0]} {box[1]}" width="{box[0]*3}" height="{box[1]*3}">'+fn()+'</svg>'
        save("mechanical/props/"+name.lower().replace(" ","-"),standalone)
    s.extend([line(52,605,1548,605,p["line"]),cap(728,669,"REMOTE BANK   /   CONDITION C",20,mu)])
    for i in range(6):
        x=740+131*i;fail=i==3;col=p["fault"] if fail else p["good"]
        art=g(fin(),f'transform="translate({x} 712) rotate({[-11,-7,-3,2,6,10][i]} 46 130) scale(.80)" opacity="{.38 if fail else 1}"')
        cross=path(f"M{x+23} 807l46 -48m-47 0l46 48","none",col,4) if fail else ""
        s.append(div(f"fin{i+1}",art+cross+line(x,909,x+106,909,col,2)+num(x,960,f"{i+1:02}",43,col)+cap(x+44,954,"LOST" if fail else "LINK",16,col),f"parts.fin{i+1}.status"))
    s.extend([line(52,1031,1548,1031,ink,2),cap(52,1071,"GRAPHIC DEVELOPMENT   /   ORIGINAL EXTERIORS",17,mu),cap(1548,1071,"REGZ   /   EQUIPMENT PLATE",17,mu,"end")])
    save("mechanical/field-equipment",svg("".join(s),p,1600,1100))
if __name__=="__main__": layout()
