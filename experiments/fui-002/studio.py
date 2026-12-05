"""Plate drawing primitives. All dimensions are in the native drawing coordinate system."""
from pathlib import Path
import json
import math
import re
from html import escape
from functools import lru_cache
import resvg_py

ROOT=Path(__file__).resolve().parent
REG=json.loads((ROOT/"mechanical/plates/registration.json").read_text())
FIX=json.loads((ROOT/"composition/fixture.json").read_text())["states"]
PAPER={"bg":"#eeeada","ink":"#202c39","muted":"#51606a","line":"#a6ad9f","faint":"#d7d7c6","panel":"#e5e2cf","accent":"#a74712","fault":"#b72f28","lit":"#f4f1df","good":"#176a68"}
NIGHT={"bg":"#101a2b","ink":"#e3f1e9","muted":"#9cb9bf","line":"#405c72","faint":"#26374b","panel":"#19283c","accent":"#ffbc67","fault":"#ff796b","lit":"#e7f5ef","good":"#71dfd3"}
TONES={"paper":["#26363b","#4b5e5e","#778a83","#acb8a6","#d0d4bd","#eff0d9"],
       "night":["#16283c","#2d4b63","#496f86","#72a2ab","#acd1c9","#def0de"],
       "ghost":["#849289","#97a397","#a7b2a2","#b8c1b0","#c7cebc","#d6d9c8"],
       "limited":["#422e31","#824837","#bc6742","#d98e50","#e8b26e","#f9d39b"],
       "failed":["#4c2536","#804051","#ad5160","#d46a63","#e79176","#f7b694"],
       "draft":["#344452","#566570","#75848b","#97a3a4","#b9c1bb","#d6d9c9"]}
def n(v): return f"{v:.2f}".rstrip("0").rstrip(".")
def path(d,fill="none",stroke="none",width=1,extra=""):
    return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{width}" stroke-linejoin="round" {extra}/>'
def rect(x,y,w,h,c,extra=""):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{c}" {extra}/>'
def line(x,y,x2,y2,c,w=1,extra=""):
    return path(f"M{n(x)},{n(y)} L{n(x2)},{n(y2)}","none",c,w,extra)
def circ(x,y,r,c,stroke="none",w=1):
    return f'<circle cx="{n(x)}" cy="{n(y)}" r="{n(r)}" fill="{c}" stroke="{stroke}" stroke-width="{w}"/>'
def g(body,attrs=""): return f'<g {attrs}>{body}</g>'
def at(x,y,body): return g(body,f'transform="translate({n(x)} {n(y)})"')
def txt(x,y,s,size,c,font="Barlow",weight="normal",space=0,anchor="start"):
    return f'<text x="{x}" y="{y}" fill="{c}" font-family="{font}" font-size="{size}" font-weight="{weight}" letter-spacing="{space}" text-anchor="{anchor}">{escape(str(s))}</text>'
def cap(x,y,s,size,c,anchor="start"):
    return txt(x,y,s,size,c,"Barlow Condensed","600",1.45,anchor)
def num(x,y,s,size,c,anchor="start"):
    return txt(x,y,s,size,c,"Barlow Condensed","600",-size*.024,anchor)
def point(x,y,r,ang):
    a=math.radians(ang);return (x+r*math.cos(a),y+r*math.sin(a))
def arc(x,y,r,a,b,stroke,w=1):
    u,v=point(x,y,r,a);s,t=point(x,y,r,b)
    return path(f'M{n(u)} {n(v)} A{r} {r} 0 {int(abs(b-a)>180)} {int(b>a)} {n(s)} {n(t)}',"none",stroke,w)
def div(obj,body,field=None):
    return g(body,f'id="{obj}"'+(f' data-field="{field}"' if field else ''))
def plate(name,x,y,w,h,palette="paper",state="ok",uid="assembly",outline=False):
    sw,sh=REG[name]["size"]; scale=min(w/sw,h/sh); ox=x+(w-sw*scale)/2;oy=y+(h-sh*scale)/2
    raw=contents(name)
    def render(match):
        key,inner=match.groups()
        colored=key.startswith(("r_sho","r_el")) or key in ("r_arm","arm")
        colors=TONES[state] if colored and state in ("limited","failed") else TONES[palette]
        study=name.startswith("bearing-")
        if study and key.startswith(("retainer","cage-spacer","cut-")):
            colors=["#442f31","#745044","#a5704c","#c19162","#e4b681","#ffe3a6"]
        if study and key.startswith("ball-"):
            colors=["#343849","#6a7689","#95a4b1","#b9c4c7","#dce6dc","#f7f8e7"]
        if study and key.startswith(("spindle-ring","seal-ring")):
            colors=["#111d2b","#1e2b38","#30424c","#495b62","#647378","#83918f"]
        def style(m):
            klass=m.group(1)
            if klass=="seam": return f'fill="none" stroke="{colors[0]}" stroke-width="1.4"'
            if outline: return f'fill="none" stroke="{colors[1]}" stroke-width="{1.2 if klass=="tone0" else .65}"'
            return f'fill="{colors[int(klass[-1])]}"'
        painted=re.sub(r'class="(tone\d|seam)"',style,inner)
        if study and key.startswith("cut-") and not outline:
            cut=re.search(r'<path class="tone0" d="([^"]+)"',inner)
            if cut:painted+=path(cut[1],"url(#cut-ink)")
        return g(painted,f'id="{uid}-{key}" data-link="{key}" fill-rule="evenodd"')
    raw=re.sub(r'<g data-link="([^"]+)" fill-rule="evenodd">(.*?)</g>',render,raw)
    edge=TONES[palette][0]
    raw=raw.replace('class="outer"',f'fill="{"none" if outline else edge}" stroke="{edge}" stroke-width="3.6"')
    return g(raw,f'id="{uid}" transform="translate({n(ox)} {n(oy)}) scale({scale:.7f})"')
@lru_cache(maxsize=40)
def contents(name):
    return (ROOT/"mechanical/plates"/(name+".svg")).read_text().split("</style>")[1].split("</svg>")[0]
def anchor(name,key,x,y,w,h):
    sw,sh=REG[name]["size"];s=min(w/sw,h/sh);a,b=REG[name]["anchors"][key]
    return x+(w-s*sw)/2+s*a,y+(h-s*sh)/2+s*b
def leader(x,y,ex,ey,c,side=1):
    elbow=ex-18*side
    return path(f"M{n(x)} {n(y)} L{n(x+14*side)} {n(y)} L{n(elbow)} {n(ey)} H{n(ex)}","none",c,1.6)+circ(x,y,3.4,c)
def hatch(pid,color,spacing=6):
    return f'<pattern id="{pid}" width="{spacing}" height="{spacing}" patternUnits="userSpaceOnUse"><path d="M-{spacing/2} {spacing/2}l{spacing} -{spacing} M0 {spacing}l{spacing} -{spacing} M{spacing/2} {1.5*spacing}l{spacing} -{spacing}" stroke="{color}" stroke-width=".8"/></pattern>'
def svg(body,p,w=1280,h=1024):
    defs=hatch("hatch",p["line"],7)+hatch("alarmhatch",p["accent"],6)+hatch("fault-hatch",p["fault"],6)+hatch("cut-ink","#634c3f",9)
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs>{defs}</defs>'+rect(0,0,w,h,p["bg"])+body+'</svg>'
def save(name,art):
    dest=ROOT/name;dest.parent.mkdir(exist_ok=True,parents=True)
    dest.with_suffix(".svg").write_text(art,encoding="utf8")
    dest.with_suffix(".png").write_bytes(resvg_py.svg_to_bytes(svg_string=art,font_dirs=[str(ROOT/"graphics/fonts")],skip_system_fonts=True))
