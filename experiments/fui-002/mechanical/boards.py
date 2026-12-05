from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *

def board():
    p=PAPER; ink=p["ink"];mu=p["muted"];r=p["accent"];s=[]
    s += [cap(64,55,"ROBOTIS OP3    /    MECHANICAL SURVEY",21,ink),cap(1736,55,"ASSEMBLY DRAWING     01 / 02",20,mu,"end"),
          line(64,74,1736,74,ink,3),num(61,155,"Link architecture",82,ink),
          txt(66,193,"Manufacturer geometry   /   exterior and exposed links",25,mu)]
    for x in (64,632,1142,1736):
        s.append(line(x,233,x,1012,p["faint"]))
    for x,title,sub in [(64,"A   /   OBLIQUE","Assembled"),(642,"B   /   ELEVATION","Front projection"),(1160,"C   /   LINKS","Outer trunk panels removed")]:
        s.extend([cap(x,238,title,20,r),txt(x,269,sub,23,mu)])
    for key,box,uid in [("oblique",(77,300,525,675),"body-a"),("elevation",(680,304,400,666),"body-b"),("cutaway",(1170,303,508,670),"body-c")]:
        s.append(plate(key,*box,uid=uid,outline=key=="elevation"))
        s.append(line(box[0],981,box[0]+box[2],981,p["line"]))
    s.extend([line(64,1011,1736,1011,ink,2),cap(64,1055,"D  /  RIGHT SHOULDER AND ELBOW",22,r),
              txt(64,1107,"Assembled",29,ink),txt(64,1152,"Three joints on the right-arm chain.",20,mu),
              plate("arm",380,1020,270,310,uid="assembled-arm"),
              plate("exploded",740,1019,320,311,uid="separated-arm")])
    for key,label,yy in [("r_sho_pitch_link","01   Shoulder pitch",1086),("r_sho_roll_link","02   Shoulder roll",1160),("r_el_link","03   Elbow link",1231)]:
        ax,ay=anchor("exploded",key,740,1019,320,311)
        s.extend([leader(ax,ay,1124,yy-7,r),txt(1142,yy,label,25,ink)])
    s.extend([line(64,1352,1736,1352,ink,2),cap(64,1390,"REGZ    /    ART STUDY",17,mu),
              txt(1736,1390,"Test assembly • geometry courtesy of ROBOTIS • no fictional internal construction inferred",19,mu,anchor="end")])
    save("mechanical/link-architecture",svg("".join(s),p,1800,1420))
def equipment():
    p=NIGHT;s=[cap(54,53,"FT–01    /    EXTERNAL STORES",21,p["good"]),num(52,132,"Equipment register",78,p["ink"]),
             txt(56,174,"Isolated silhouettes from the frozen test fixture",24,p["muted"]),line(54,207,1226,207,p["line"])]
    for j,(name,label) in enumerate([("ft-rifle","Rifle"),("ft-launcher","Launcher"),("ft-shield","Shield")]):
        x=52+398*j
        s.extend([cap(x,251,f"0{j+1}   /   FIXED STORE",17,p["muted"]),plate(name,x,278,355,225,"night",uid=f"store-{j}"),
                  num(x,555,label,43,p["ink"]),line(x,578,x+365,578,p["line"])])
    s.extend([cap(54,644,"INDEPENDENT REMOTE UNITS",24,p["ink"]),cap(1226,644,"LINK BUS    /    CONDITION C",19,p["muted"],"end")])
    for i in range(6):
        x=54+198*i; color=p["fault"] if i==3 else p["good"]
        mark=(path(f"M{x+67} 748l36 -37m-36 0l36 37","none",p["fault"],5) if i==3 else "")
        s.append(div(f"fin{i+1}",plate("ft-fin",x,678,166,135,"draft" if i==3 else "night",uid=f"unit-{i+1}",outline=i==3)+mark+
                     line(x,846,x+162,846,color,2)+num(x,907,f"{i+1:02}",48,color)+
                     cap(x+58,896,"LOST" if i==3 else "LINK",17,color),f"parts.fin{i+1}.status"))
    save("mechanical/equipment",svg("".join(s),p))
def arm_states():
    p=PAPER;s=[cap(50,54,"LINK STUDY   /   RIGHT ARM",20,p["muted"]),num(48,134,"Local isolation",76,p["ink"])]
    for i,(state,label,pct) in enumerate([("ok","NOMINAL","100%"),("limited","LIMITED","62%"),("failed","OFFLINE","0%")]):
        x=50+i*410; c=p["good"] if i==0 else p["accent"] if i==1 else p["fault"]
        s.extend([line(x,179,x+365,179,c,4),cap(x,220,label,24,c),plate("exploded",x,253,354,505,"paper",state,f"arm-{i}"),num(x,855,pct,92,c),txt(x,906,"Available output",25,p["muted"])])
    save("mechanical/arm-states",svg("".join(s),p))
if __name__=="__main__": board();equipment();arm_states()
