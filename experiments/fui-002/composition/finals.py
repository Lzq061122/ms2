"""Final plates. Keep independent remote faults next to the register they refer to."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *
from composition.screens import mast,condition,badge,perc,footer,witness,section_mark
from composition.editions import scope
from graphics.instruments import bus,thermal,reservoir
from mechanical.finishes import finish
def remote(p,d):
    lost=[i for i in range(1,7) if d["parts"][f"fin{i}"]["status"]!="ok"]
    c=p["fault"] if lost else p["good"]
    s=[cap(1034,102,"REMOTE UNITS",17,p["muted"]),
       div("remote-annunciator",txt(1033,153,"04 link lost" if lost==[4] else f"{6-len(lost)} linked",37,c,"Barlow Condensed","600"),"parts.fin4.status"),
       line(1035,171,1219,171,c,2),path("M1219 170v52l-25 25h-143v23","none",p["line"],1.4),
       cap(1033,278,"LINK REGISTER",16,p["muted"]),line(1033,298,1033,710,p["line"],1.4)]
    for j in range(6):
        i=j+1;y=319+j*69;failed=i in lost;t=p["fault"] if failed else p["good"]
        glyph=plate("ft-fin",1050,y-12,45,40,"draft" if failed else "paper",uid=f"remote-shape-{i}",outline=failed)
        if failed:glyph+=path(f"M1053 {y-8}l28 27m0 -28l-27 28","none",t,2.4)
        dot=circ(1033,y+5,4,p["bg"],t,1.3)+line(1038,y+5,1047,y+5,t)
        s.append(div(f"remote-{i}",dot+glyph+num(1100,y+14,f"{i:02}",29,t)+cap(1146,y+9,"LOST" if failed else "LINK",17,t)+line(1050,y+36,1227,y+36,p["line"],.8),f"parts.fin{i}.status"))
    return "".join(s)
def services(p,d):
    s=[line(43,791,1238,791,p["ink"],1.8),cap(45,820,"SYSTEM RESOURCES",15,p["muted"]),cap(716,820,"EXTERNAL STORES   /   FT–01 FIXTURE",15,p["muted"])]
    for name,fn,x in [("energy",bus,45),("temp",thermal,258),("propellant",reservoir,476)]:s.append(at(x,849,fn(p,d[name])))
    s.append(line(681,813,681,944,p["line"]))
    for i,(name,label) in enumerate([("rifle","Rifle"),("launcher","Launcher"),("shield","Shield")]):
        x=716+i*174
        s.append(div("store-"+name,plate("ft-"+name,x,841,141,62,"paper",uid="asset-"+name)+txt(x,934,label,21,p["ink"]),f"parts.{name}.status"))
    return "".join(s)
def atlas(case,view="overview",old=False):
    p=PAPER;q=NIGHT;d=FIX[case];st,c,status=condition(p,d);_,dc,_=condition(q,d);v=d["parts"]["r_arm"]["value"];ink=p["ink"];mu=p["muted"]
    s=[mast(p,"FT–01" if old else "OP3",view),cap(44,105,"DRIVE DIAGNOSTICS",17,mu),num(40,185,"Right arm",88,ink),
       badge(340,142,st,c,"fault-icon"),div("fault-label",txt(377,163,status,30,c,"Barlow Condensed","600"),"parts.r_arm.status"),
       line(651,90,651,192,p["line"]),cap(681,107,"AVAILABLE OUTPUT",17,mu),perc(676,190,v,c,98,"output"),
       line(43,210,1004,210,ink,2),line(1007,91,1007,757,p["line"]),remote(p,d)]
    frame="M42 232H386L458 304V648L360 746H42Z"
    s.extend([path(frame,q["bg"]),path("M49 731h308l89 -89","none",q["line"],1.4),
              cap(61,266,"A    /    "+("EXPOSED FRAME" if view=="structure" else "ASSEMBLY LOCATOR"),18,q["muted"])])
    body=("ft-frame" if view=="structure" else "ft-front") if old else ("cutaway" if view=="structure" else "oblique")
    bx=(69,283,338,427)
    s.append(plate(body,*bx,"night",st,"locator"))
    key="r_arm" if old else "r_el_link";ax,ay=anchor(body,key,*bx)
    s += [div("locator-marker",witness(ax,ay,19,dc)+path(f"M{n(ax-16)} {n(ay-9)}L78 {n(ay-24)}H61","none",dc,1.8)+
              cap(61,n(ay-35),"R. ARM",17,dc),"parts.r_arm.status"),
          cap(64,710,"FT–01" if old else "OP3",18,q["muted"]),
          section_mark(478,249,"A",p),cap(523,263,"SEPARATED LINKS",17,mu),
          path("M461 318l50 -40h328","none",p["line"],1.2)]
    detail="ft-arm" if old else "exploded"
    box=(483,310,430,367) if view!="detail" else (463,295,478,415)
    s.append(plate(detail,*box,"paper","ok","detail"))
    if not old:
        for key,idx,label,ex,ey in [("r_sho_pitch_link","A1","Shoulder pitch",844,326),("r_sho_roll_link","A2","Shoulder roll",808,483),("r_el_link","A3","Elbow link",708,633)]:
            u,w=anchor(detail,key,*box)
            if idx=="A1":
                ex,ey=777,313
                mark=leader(u,w,ex,ey,p["muted"],-1)+cap(ex-8,ey-6,idx,15,mu,"end")+txt(ex-8,ey+18,label,23,ink,anchor="end")
            else:
                mark=leader(u,w,ex,ey,p["muted"])+cap(ex+8,ey-5,idx,15,mu)+txt(ex+8,ey+20,label,23,ink)
            s.append(div("label-"+idx,mark))
    else:s.append(txt(752,555,"FT–01 assembly",22,ink))
    s.extend([line(458,744,985,744,p["line"]),txt(478,769,"Output is measured for the whole arm.",20,mu),
              services(p,d),footer(p,case)])
    return svg("".join(s),p)
def principle(case,view="overview"):
    art=scope(case,view,iteration=3)
    if view!="structure":
        marker='<g id="section"'
        start=art.index(marker)
        insert=art.index('</g></g>',start)+len('</g></g>')
        box=(475,168,696,525) if view!="detail" else (412,146,788,572)
        art=art[:insert]+finish(box)+art[insert:]
    return art.replace(">Isolation<",">Bearing study<").replace('font-size="82"', 'font-size="66"',1).replace(">RIGHT ARM   /   DRIVE<",">MECHANISM LIBRARY<").replace(">Illustrative mechanism<",">Original section • independent of OP3<").replace(">AVAILABLE OUTPUT<",">OP3 RIGHT ARM  /  OUTPUT<").replace(">ASSEMBLY LOCATOR<",">RIGHT ARM  /  LOCATOR<")
if __name__=="__main__":
    for case in "ABCD":
        save("composition/final/atlas-"+case,atlas(case))
        save("composition/final/bearing-"+case,principle(case))
    for view in ("structure","detail"):
        save("composition/final/atlas-C-"+view,atlas("C",view))
    save("composition/controls/atlas-ft01-B",atlas("B",old=True))
