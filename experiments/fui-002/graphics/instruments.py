"""Editable meter, relay and selection glyphs shared with the two screen studies."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from studio import *

def bus(p,v,uid="energy"):
    ink=p["ink"];c=p["good"]
    s=[cap(0,0,"ENERGY",16,p["muted"]),num(0,48,v,48,ink),txt(58,45,"%",21,p["muted"])]
    for i in range(12):
        x=1+i*12;level=max(0,min(1,v/100*12-i))
        s.append(path(f"M{x} 65h9l-4 17h-9z",p["faint"]))
        if level: s.append(path(f"M{x} 65h{9*level:.2f}l-4 17h{-9*level:.2f}z",c))
    s.append(line(-2,88,139,88,p["line"]))
    return div(uid,"".join(s),"energy")
def thermal(p,v,uid="thermal",revision=1):
    s=[cap(0,0,"CORE TEMP",16,p["muted"]),num(0,48,v,48,p["ink"]),txt(57,45,"°C",21,p["muted"])]
    for i in range(21):
        x=i*7;s.append(line(x,73,x,82 if i%5==0 else 78,p["line"],1.4))
    s.append(line(0,72,140,72,p["line"]))
    x=v*1.4
    s += [path(f"M{x-5} 60h10l-5 9z",p["ink"]),line(x,70,x,84,p["ink"],2)]
    if revision: s.extend([txt(0,101,"0",13,p["muted"]),txt(140,101,"100 °C",13,p["muted"],anchor="end")])
    return div(uid,"".join(s),"temp")
def reservoir(p,v,uid="propellant"):
    s=[cap(0,0,"PROPELLANT",16,p["muted"]),num(0,48,v,48,p["ink"]),txt(55,45,"%",21,p["muted"])]
    shape="M12 63H125Q137 63 137 74Q137 85 125 85H12Q0 85 0 74Q0 63 12 63Z"
    s.extend([f'<defs><clipPath id="{uid}-tank"><path d="{shape}"/></clipPath></defs>',path(shape,p["faint"],p["line"],1.5),
              rect(0,64,137*v/100,20,p["good"],f'clip-path="url(#{uid}-tank)"'),line(137,70,143,70,p["line"],2),
              line(137,78,143,78,p["line"],2)])
    for j in range(1,4):s.append(line(j*34,64,j*34,72,p["bg"],2))
    return div(uid,"".join(s),"propellant")
def ring(p,v,status,size=1,uid="output",annotate=True):
    c=p["accent"] if status=="limited" else p["fault"] if status=="failed" else p["good"]
    s=[arc(0,0,64,142,398,p["faint"],8)]
    if v>0:s.append(arc(0,0,64,142,142+2.56*v,c,8))
    else:s.extend([line(-53,36,-65,45,c,4),line(-64,34,-55,46,c,4)])
    for i in range(21):
        a=142+i*12.8;u=point(0,0,78 if i%5==0 else 73,a);z=point(0,0,69,a)
        s.append(line(*u,*z,p["muted"] if i%5==0 else p["line"],1.4))
    if annotate:s.extend([num(0,10,f"{v}%",43,c,"middle"),cap(0,35,"OUTPUT",12,p["muted"],"middle")])
    return div(uid,g("".join(s),f'transform="scale({size})"'),"parts.r_arm.value")
def relays(p,state,uid="rack",revision=1,mode="plate"):
    """Six separate paths tap one common trunk; the fourth breaks only when offline."""
    s=[line(0,24,342,24,p["line"],1.6)]
    for i in range(6):
        x=10+i*59;offline=state["parts"][f"fin{i+1}"]["status"]=="failed";col=p["fault"] if offline else p["good"]
        cell=[circ(x,24,2.8,p["bg"],p["line"],1.3),line(x,29,x,34,p["line"],1.8)]
        if mode=="plate":
            cell.append(path(f"M{x-5} 37l6 -4 12 5 -3 5 -11 -1z",p["panel"],col,1.5))
            cell.append(path(f"M{x+5} 40l8 2 -7 16 -7 -2z",col if not offline else "none",col,1.4))
        else:
            cell.extend([line(x-8,42,x+8,42,col,2),circ(x,51,6,"none",col,1.8)])
        if offline and revision:
            cell.append(path(f"M{x-7} 44l15 14m-1 -16l-13 15","none",col,2.5))
        cell.append(cap(x,81,f"{i+1:02}",18,col,"middle"))
        if offline and revision:cell.append(cap(x,101,"LOST",13,col,"middle"))
        s.append(div(f"{uid}-fin{i+1}","".join(cell),f"parts.fin{i+1}.status"))
    return g("".join(s))
def selector(p,selected,uid="tabs"):
    body=[]
    for j,(key,label,w) in enumerate([("overview","Overview",100),("structure","Structure",112),("detail","Joint detail",133)]):
        x=[0,105,223][j];active=key==selected
        body.append(div(uid+"-"+key,txt(x,0,label,20,p["ink"] if active else p["muted"])+line(x,12,x+w-10,12,p["good"] if active else p["line"],3 if active else 1)))
    return g("".join(body))
def chart(p,mode,revision):
    a=p["ink"];b=p["muted"];k=p["accent"];s=[]
    s += [cap(54,49,"GRAPHIC STUDY    /    02",20,b),num(52,136,"Section notation" if mode=="plate" else "Signal notation",80,a),
          line(54,167,1226,167,p["line"],2),cap(54,226,"OUTPUT / JOINT DRIVE",20,b)]
    for i,(v,st) in enumerate([(100,"ok"),(62,"limited"),(0,"failed")]):
        x=239+i*400;c=p["good"] if i==0 else k if i==1 else p["fault"]
        if mode=="signal":s.append(at(x,402,ring(p,v,st,1.56,"drive"+str(i))))
        else:
            for j in range(11):
                xx=x-137+26*j;yy=437-j*8
                s.append(line(xx,yy,xx+15,yy-5,c if j*10<=v and (v>0 or revision<2) else p["line"],5))
            if revision>=2 and v==0:s.append(path(f"M{x-145} 426l14 14m0 -14l-14 14","none",c,3))
            s.extend([num(x-140,387,f"{v}%",76,c),path(f"M{x-139} 455h286","none",p["line"],1)])
        s.append(cap(x,550,["NOMINAL","LIMITED","OFFLINE"][i],20,c,"middle"))
    s.extend([line(54,592,1226,592,p["line"]),at(65,663,bus(p,84)),at(315,663,thermal(p,68,revision=revision)),
              at(560,663,reservoir(p,80)),at(842,665,relays(p,FIX["C"],revision=revision,mode=mode)),
              cap(842,665,"REMOTE LINK",16,b),line(54,810,1226,810,p["line"]),
              cap(54,870,"DISPLAY SELECTION",16,b),at(54,923,selector(p,"detail"))])
    save(f"graphics/{mode}-r{revision}",svg("".join(s),p))
if __name__=="__main__":
    for rev in (0,1,2):
        chart(PAPER,"plate",rev);chart(NIGHT,"signal",rev)
