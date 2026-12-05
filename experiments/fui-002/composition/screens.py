"""Two native-size art directions, drawn directly as selectable vector layers."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *
from graphics.instruments import bus,thermal,reservoir,relays,selector

def condition(p,record):
    st=record["parts"]["r_arm"]["status"]
    return st,{"ok":p["good"],"limited":p["accent"],"failed":p["fault"]}[st],{"ok":"Nominal","limited":"Output limited","failed":"Drive offline"}[st]
def wordmark(p):
    # Three folds share the same baseline and 45-degree chamfer as the section witness.
    return path("M0 14L13 1H23L10 14ZM15 14L28 1H38L25 14ZM30 14L43 1H53L40 14Z",p["ink"])
def mast(p,unit,view):
    return (at(43,29,wordmark(p))+cap(112,42,"REGZ  /  SYSTEMS",19,p["ink"])+
        cap(426,42,unit+"    /    TEST ASSEMBLY",18,p["muted"])+
        at(869,40,selector(p,view))+line(42,69,1238,69,p["ink"],2))
def badge(x,y,st,c,uid):
    icon=path("M0 11L7 -2h11l7 13 -7 12H7Z","none",c,2)
    if st=="failed":icon+=path("M8 5l9 12m0 -12L8 17","none",c,2.5)
    elif st=="limited":icon+=path("M13 3v10m0 3v2","none",c,2.5)
    else:icon+=path("M6 11l5 5 9 -11","none",c,2.5)
    return div(uid,at(x,y,icon),"parts.r_arm.status")
def section_mark(x,y,label,p):
    return at(x,y,path("M0 0h37l-10 18H0Z",p["ink"])+cap(10,14,label,14,p["bg"]))
def fid(x,y,p):
    return (line(x-7,y,x-2,y,p["line"])+line(x+2,y,x+7,y,p["line"])+line(x,y-7,x,y-2,p["line"])+line(x,y+2,x,y+7,p["line"]))
def witness(x,y,r,c):
    s=arc(x,y,r,-42,43,c,2)+arc(x,y,r,138,222,c,2)+line(x-r-6,y,x-r+5,y,c,2)+line(x+r-5,y,x+r+6,y,c,2)
    return s
def stores(p,state,x,y,w,uid="stores",compact=False):
    body=[cap(0,0,"AUXILIARY STORES",16,p["muted"])]
    for i,(name,label) in enumerate([("rifle","Rifle"),("launcher","Launcher"),("shield","Shield")]):
        xx=i*w/3
        body += [div(uid+"-"+name,plate("ft-"+name,xx+2,11,w/3-18,48,"night" if p==NIGHT else "paper",uid=uid+"-draw-"+name)+
                    txt(xx,80,label,17,p["ink"]),f"parts.{name}.status")]
    return at(x,y,"".join(body))
def aux(p,d,y,night=False,rev=1):
    s=[line(42,y,1238,y,p["line"],1.5)]
    for k,widget,x in [("energy",bus,46),("temp",thermal,220),("propellant",reservoir,401)]:
        s.append(at(x,y+37,widget(p,d[k])))
    s.extend([line(585,y+22,585,y+138,p["line"]),stores(p,d,612,y+37,279),
              line(896,y+22,896,y+138,p["line"]),cap(922,y+37,"REMOTE LINK",16,p["muted"]),
              at(923,y+34,g(relays(p,d,mode="signal" if night else "plate"),'transform="scale(.88)"'))])
    return g("".join(s),'id="aux-systems"')
def indexed_grid(x,y,w,h,p):
    # Drawing-space reference marks at quarter stations. Deliberately leave the body of the field empty.
    s=[]
    for i in range(5):
        for j in range(4): s.append(fid(x+w*i/4,y+h*j/3,p))
    return "".join(s)
def footer(p,case):
    return line(42,963,1238,963,p["ink"],2)+cap(43,994,"ASSEMBLY STUDY     /     OPERATOR DISPLAY",16,p["muted"])+cap(1238,994,"FIXTURE "+case+"     /     "+{"A":"NOMINAL","B":"OUTPUT LIMIT","C":"DUAL FAULT","D":"RESTORED"}[case],16,p["muted"],"end")
def perc(x,y,v,color,size,uid):
    return div(uid,num(x,y,f"{v}%",size,color),"parts.r_arm.value")
def atlas(case,old=False,view="overview",revision=1):
    p=PAPER;d=FIX[case];st,c,status=condition(p,d);v=d["parts"]["r_arm"]["value"];ink=p["ink"];mu=p["muted"];thin=p["line"]
    name=("ft-frame" if view=="structure" else "ft-front") if old else ("cutaway" if view=="structure" else "oblique")
    detail="ft-arm" if old else "links-detail"
    s=[mast(p,"FT–01" if old else "OP3",view),
       num(42,156,"Right arm",88,ink),cap(45,192,"ARTICULATED DRIVE    /    SHOULDER TO ELBOW",17,mu),
       section_mark(557,111,"A",p),cap(605,125,"SELECTED CHAIN",17,mu),
       badge(556,153,st,c,"drive-warning"),txt(594,170,status,31,c,"Barlow Condensed","600"),
       line(905,90,905,193,thin),cap(932,109,"AVAILABLE OUTPUT",17,mu),perc(929,188,v,c,91,"drive-percent"),
       line(42,215,1238,215,ink,2)]
    field="M42 239H446L514 307V711L447 778H42Z"
    s+= [path(field,p["panel"]),indexed_grid(67,263,406,485,p),
         path("M42 239H446L514 307V337","none",thin,1.4),path("M420 778h27l67 -67v-53","none",thin,1.4),
         cap(61,268,"A   /   ASSEMBLY",16,mu)]
    bx=(72,281,391,465) if view!="detail" else (72,302,355,414)
    s.append(plate(name,*bx,"paper",st,"locator"))
    ax,ay=anchor(name,"r_arm" if old else "r_el_link",*bx)
    s.extend([witness(ax,ay,22,c),path(f"M{n(ax-20)} {n(ay+8)}L58 {n(ay+31)}V705L111 758H341","none",c,1.6),
              cap(117,751,"A    RIGHT ARM",18,c),cap(550,265,"A – A    /    SEPARATED LINKS",17,mu)])
    # Two aligned baselines carry the two projections across the fold of the plate.
    s.extend([path("M500 707l32 32h704","none",thin),path("M490 721l33 33h208","none",thin),
              path("M528 342l72 -72h201","none",p["faint"],12)])
    dx=(546,299,422,402) if revision==1 else (532,282,438,450)
    if view=="detail":dx=(515,271,492,478)
    s.append(plate(detail,*dx,"paper","ok","isolated-links"))
    if old:
        s += [cap(957,386,"A1   /   ARM",21,ink),txt(957,418,"Test assembly",22,mu)]
    else:
        items=[("r_sho_pitch_link","A1","Shoulder pitch",335),("r_sho_roll_link-island-01","A2","Shoulder roll",411),
               ("r_el_link-island-00","A3","Elbow link",608)]
        for key,code,label,y in items:
            x0,y0=anchor(detail,key,*dx)
            s.extend([leader(x0,y0,957,y-6,thin),cap(968,y,code,17,c),txt(1009,y,label,22,ink)])
    s+= [cap(965,707,"INDICATION",15,mu),txt(965,734,"Assembly output",21,ink)]
    s+= [aux(p,d,795),footer(p,case)]
    return svg("".join(s),p)
def sector_scale(p,x,y,r,v,c):
    start,end=-144,104; span=end-start
    s=[arc(x,y,r,start,end,p["faint"],15),arc(x,y,r-13,start,end,p["line"],1),
       arc(x,y,r+23,start,end,p["line"],1)]
    if v:s.append(arc(x,y,r,start,start+span*v/100,c,8))
    for i in range(51):
        a=start+span*i/50;long=i%5==0
        s.append(line(*point(x,y,r+11,a),*point(x,y,r+(22 if long else 16),a),p["muted"] if long else p["line"],2 if long else 1))
    for i in (0,25,50,75,100):
        a=start+span*i/100;u,w=point(x,y,r+41,a);s.append(num(n(u),n(w+5),i,17,p["muted"],"middle"))
    a=start+span*v/100;xx,yy=point(x,y,r,a)
    s.extend([circ(xx,yy,7,p["bg"],c,2.4),circ(xx,yy,2.4,c)])
    return div("sector-output","".join(s),"parts.r_arm.value")
def signal(case,view="overview",revision=1):
    p=NIGHT;d=FIX[case];st,c,status=condition(p,d);v=d["parts"]["r_arm"]["value"];ink=p["ink"];mu=p["muted"]
    s=[mast(p,"OP3",view),num(42,158,"Drive monitor",82,ink),cap(45,194,"RIGHT ARM    /    OUTPUT CHANNEL",18,mu)]
    # The dark inset follows the swept region and opens onto the locator at the left.
    s += [path("M435 222L540 115H1018L1238 334V652L1113 777H572L435 640Z",p["panel"]),
          path("M434 639l137 139h543l124 -124","none",p["line"],2),indexed_grid(491,229,692,456,p)]
    s += [sector_scale(p,850,440,257,v,c),cap(1110,171,"OUTPUT  /  %",15,mu)]
    detail="links-profile" if view!="detail" else "links-detail"
    bx=(623,224,416,422)
    s.append(plate(detail,*bx,"night","ok","detail"))
    k="r_sho_pitch_link";u,w=anchor(detail,k,*bx)
    s.extend([leader(u,w,1003,243,p["line"]),cap(1014,248,"A1",16,mu),
              cap(797,689,"A    /    JOINT CHAIN",17,mu,"middle")])
    s += [badge(48,257,st,c,"arm-warning"),txt(87,278,status,31,c,"Barlow Condensed","600"),
          cap(48,328,"AVAILABLE OUTPUT",18,mu),perc(42,437,v,c,117,"arm-percent")]
    name="cutaway" if view=="structure" else "oblique";box=(63,469,307,282)
    s+= [plate(name,*box,"night",st,"locator")]
    ax,ay=anchor(name,"r_el_link",*box)
    s.extend([witness(ax,ay,14,c),leader(ax,ay,59,655,c,-1),cap(48,683,"R. ARM",17,c),
              path("M329 597h58l52 -52h136","none",p["line"],1.5),circ(575,545,3,p["line"]),
              aux(p,d,795,True),footer(p,case)])
    return svg("".join(s),p)
def produce(folder,rev):
    for case in "BC":
        for name,fn in [("atlas",atlas),("signal",signal)]:
            save(f"composition/{folder}/{name}-{case}",fn(case,revision=rev))
if __name__=="__main__": produce("r1",1)
