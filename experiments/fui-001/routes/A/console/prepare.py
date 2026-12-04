"""Assemble an editable RML instrument from shared observations, not full-screen images."""
import argparse
import json
import shutil
import xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image
from layout import *
from lenses import prepare_lenses

def el(tag,**attrs):
    return ET.Element(tag,{key:str(value) for key,value in attrs.items()})

def child(parent,tag,**attrs):
    node=el(tag,**attrs);parent.append(node);return node

class Scene:
    def __init__(self,stress=False):
        self.next_id=200
        self.stress=stress
        self.vm=el("ViewModel",defaultInstanceId="0:41",name="Instrument",id="0:40")
        self.instance=el("ViewModelInstance",exports="true",name="Central display",id="0:41")
        self.props={}
        self.assets={}
        self.root=el("Rive",version="1",kind="fragment")
        self.board=child(self.root,"Artboard",width=1280,height=1024,name="FT 01 Inspection Console",id="0:2",styleId="0:5",viewModelId="0:40",viewModelInstanceId="0:41",defaultStateMachineId="0:7")
        self.solid(self.board,INK)
        child(self.board,"LayoutComponentStyle",id="0:5")
        receiver=child(self.board,"LayoutComponent",width=1280,height=1024,styleId="0:11",name="Pointer receiver",id="0:10")
        child(receiver,"LayoutComponentStyle",layoutWidthScaleType=1,layoutHeightScaleType=1,widthUnitsValue=3,heightUnitsValue=3,id="0:11")
        child(receiver,"ScriptedLayout",scriptAssetId="0:80",name="Station controller")
        self.stack=[]
    def ident(self):
        self.next_id+=1
        return f"0:{self.next_id}"
    def solid(self,node,color):
        child(child(node,"Fill"),"SolidColor",colorValue="FF"+color)
    def bind(self,node,name,key,kind="Number",initial=0):
        if name not in self.props:
            self.props[name]=self.ident()
            child(self.vm,"ViewModelProperty"+kind,name=name,id=self.props[name])
            child(self.instance,"ViewModelInstance"+kind,viewModelPropertyId=self.props[name],propertyValue=initial)
        child(node,"DataBindContext",sourcePathIds="0:40-"+self.props[name],propertyKey=key)
    def text(self,group,x,y,label,size,color=PALE,width=490,property_=None,regular=False):
        font_size=round(size*(1.07 if self.stress else 1))
        node=el("Text",x=x,y=y,width=width,height=round(font_size*1.65),name=property_ or label)
        style_id=self.ident()
        style=child(node,"TextStylePaint",fontSize=font_size,fontAssetId="0:31" if regular else "0:30",id=style_id)
        self.solid(style,color)
        run=child(node,"TextValueRun",styleId=style_id,text=label)
        if property_:self.bind(run,property_,268,"String",label)
        group.append(node)
    def box(self,group,x,y,w,h,color,name="Rule",width_prop=None,alpha=None,x_prop=None,angle=None,shape="Rectangle"):
        node=el("Shape",name=name,x=x,y=y)
        if x_prop:self.bind(node,x_prop,13,initial=x)
        if angle:self.bind(node,angle,15)
        if alpha:self.bind(node,alpha,18)
        form=child(node,shape,originX=0,originY=0,width=w,height=h)
        if width_prop:self.bind(form,width_prop,20,initial=w)
        self.solid(node,color);group.append(node)
    def pic(self,group,name,x,y,alpha=None):
        if name not in self.assets:self.assets[name]=self.ident()
        node=el("Image",x=x,y=y,assetId=self.assets[name],name=name)
        if alpha:self.bind(node,alpha,18)
        group.append(node)
    def group(self,name,items,parent,alpha=None):
        node=el("Node",name=name)
        if alpha:self.bind(node,alpha,18)
        node.extend(reversed(items));parent.append(node)
    def leader(self,parent,x,y,part,binding,tone):
        left=x<477
        end=254 if left else 728
        elbow=291 if left else 690
        offset=-18 if y>224 else 20
        line_y=y+offset
        grp=[]
        path=el("Shape",name="Registered leader "+part)
        points=child(path,"PointsPath",isClosed="false")
        for xx,yy in [(x,y),(elbow,line_y),(end,line_y)]:
            child(points,"StraightVertex",x=round(xx,2),y=round(yy,2))
        child(child(path,"Stroke",thickness=1.6,join="round"),"SolidColor",colorValue="FF"+tone)
        grp.append(path)
        self.box(grp,x-2.5,y-2.5,5,5,tone,"Indexed texel",shape="Ellipse")
        idx=PARTS.index(part)+1
        locator=f"F{int(part[3:]):02}" if part.startswith('fin') else f"{idx:02}"
        self.text(grp,end-12 if left else end-27,line_y-26,locator,21,tone,48)
        self.group("Part locator "+part,grp,parent,binding)
    def finish(self):
        self.board.extend(reversed(self.stack))
        machine=child(self.board,"StateMachine",name="Telemetry and input",id="0:7")
        layer=child(machine,"StateMachineLayer",name="Bound instrumentation",id="0:8")
        for index,tag in enumerate(["EntryState","AnyState","ExitState"]):child(layer,tag,x=index*155,y=0)
        self.vm.append(self.instance);self.root.append(self.vm)
        for name,id_ in self.assets.items():child(self.root,"ImageAsset",file=name+".png",name=name,id=id_)
        for name,id_ in [("BarlowCondensed-SemiBold","0:30"),("Barlow-Regular","0:31")]:child(self.root,"FontAsset",file=name+".ttf",name=name,id=id_)
        child(self.root,"ScriptAsset",file="control.luau",name="Input and telemetry",id="0:80")
        ET.indent(self.root)
        ET.ElementTree(self.root).write(OUT/"scene.rml",encoding="utf8")

def draw(scene,positions,anchors,alert_modes):
    s=scene;t=s.text;b=s.box;p=s.pic
    common=[]; status=[]; tactical=[]; boot=[]
    # Chief strip: letterform, identification rule and two persistent page selectors.
    b(common,32,34,15,49,TEAL,"Serial bar");b(common,53,34,5,49,TEAL)
    t(common,72,18,"FT / 01",61,PALE,195)
    b(common,255,33,2,47,RIB)
    t(common,276,27,"FLIGHT TEST ARTICLE",18,DIM,250)
    t(common,275,47,"SYSTEMS MONITOR",30,PALE,311)
    for x,title,key in [(881,"01   STATUS","statusTab"),(1054,"02   TACTICAL","tacticalTab")]:
        b(common,x,28,168,54,PANEL)
        b(common,x,79,168,3,TEAL,alpha=key)
        t(common,x+13,42,title,25,PALE,155)
    b(common,32,101,1216,2,RIB)
    t(common,34,113,"01  /  AIRFRAME INSPECTION",27,PALE,540,"pageName")
    for binding,tone in [("normalLamp",TEAL),("warn",LIMIT),("fail",FAULT)]:
        layer=[]
        t(layer,796,115,"ALL SYSTEMS ONLINE",29,tone,455,"banner")
        s.group("Annunciation "+binding,layer,common,binding)
    b(common,775,120,6,28,TEAL,"Annunciator")
    b(common,775,120,6,28,LIMIT,"Restrict",alpha="warn")
    b(common,775,120,6,28,FAULT,"Fault",alpha="fail")
    if s.stress:
        b(common,775,150,452,3,LIMIT,"Modified caution edge",alpha="warn")
        b(common,775,150,452,3,FAULT,"Modified fault edge",alpha="fail")
    # Sight glass, direct movement of the plate is deliberately independent of inspector keys.
    b(status,*BOX,LIGHT,"Survey glass backplate")
    p(status,"inspection-glass",BOX[0]+BOX[2]/2,BOX[1]+BOX[3]/2)
    p(status,"inspection-scale",BOX[0]+BOX[2]/2,BOX[1]+BOX[3]/2)
    p(status,"front",PLATE[0]+PLATE[2]/2,PLATE[1]+PLATE[3]/2,"frontOn")
    p(status,"frame",PLATE[0]+PLATE[2]/2,PLATE[1]+PLATE[3]/2,"frameOn")
    for view in ["side","back"]:p(status,view,PLATE[0]+PLATE[2]/2,PLATE[1]+PLATE[3]/2,view+"On")
    for name,pos in positions.items():p(status,name,*pos,name.replace("-","_"))
    for (view,key),(xx,yy) in anchors.items():
        s.leader(status,xx,yy,key,view+"_"+key+"_pick",DARK)
        for mode in alert_modes.get(key,[]):
            tone="994D0F" if mode=="limited" else "941C31"
            s.leader(status,xx,yy,key,view+"_"+key+"_"+mode,tone)
    t(status,230,178,"A–A",24,DARK,83);t(status,663,667,"FT / 01",21,DARK,96)
    t(status,230,667,"ANTERIOR",20,DARK,296,"plateName")
    b(status,32,160,162,554,PANEL,"Component index")
    t(status,44,172,"COMPONENTS",22,DIM,146)
    for i,key in enumerate(BODY_NAMES):
        y=218+i*56
        b(status,41,y+42,143,1,RIB)
        b(status,37,y+3,3,31,TEAL,alpha="sel_"+key)
        for mode in alert_modes.get(key,[]):
            b(status,37,y+3,4,31,LIMIT if mode=="limited" else FAULT,alpha="condition_"+key+"_"+mode)
        t(status,47,y+2,f"{i+1:02}",18,DIM,28)
        t(status,77,y,NAMES[i].upper(),20,PALE,111)
    for i,key in enumerate(["front","frame","side","back"]):
        x=213+i*140
        b(status,x,719,134,43,PANEL)
        b(status,x,757,133,3,TEAL,alpha=key+"On")
        t(status,x+11,727,["ARMOR","STRUCTURE","SIDE","BACK"][i],23,PALE,124)
    # Diagnostic instrument. Live readout and isolated component are separate Rive items.
    dx=-9 if s.stress else 0;dy=7 if s.stress else 0
    g=[]
    b(g,795,160,453,326,PANEL,"Selected channel")
    b(g,810,172,6,37,TEAL)
    t(g,828,174,"ASSEMBLY READBACK",18,DIM,245)
    t(g,826,201,"Right arm",51,PALE,400,"partName")
    b(g,813,266,413,1,RIB)
    b(g,1009,272,209,186,"536C5F","Microscope field")
    for y in [272,457]:
        b(g,1009,y,20,1,DIM);b(g,1199,y,20,1,DIM)
    for x in [1009,1218]:
        b(g,x,272,1,16,DIM);b(g,x,443,1,15,DIM)
    for key in PARTS:p(g,key+"-detail",1103,365,"sel_"+key)
    t(g,817,288,"RETURN",21,DIM,162)
    t(g,813,316,"100%",73,PALE,218,"value")
    t(g,819,413,"Nominal",23,DIM,212,"effect",regular=True)
    for mode,tone in [("partWarn",LIMIT),("partFail",FAULT)]:
        reading=[]
        t(reading,813,316,"100%",73,tone,218,"value")
        t(reading,819,413,"Nominal",23,tone,212,"effect",regular=True)
        b(reading,810,172,6,37,tone)
        s.group("Readback severity "+mode,reading,g,mode)
    b(g,816,465,400,7,RIB)
    b(g,816,465,400,7,TEAL,width_prop="returnBar")
    b(g,816,465,400,7,LIMIT,width_prop="returnBar",alpha="partWarn")
    b(g,816,465,400,7,FAULT,width_prop="returnBar",alpha="partFail")
    if s.stress:
        t(g,1154,179,"TEST",18,LIMIT,68);b(g,1211,187,7,7,LIMIT)
    # Move the diagnostic as a single editable group in the pressure test.
    diag=el("Node",name="Component microscope",x=dx,y=dy)
    diag.extend(reversed(g));status.append(diag)
    t(status,796,504,"SUPPLY READBACK",25,PALE,400)
    for i,(label,prop,units) in enumerate([("ENERGY","energy","%"),("CORE","temp","°C"),("PROPELLANT","propellant","%")]):
        y=547+i*69
        t(status,797,y,label,22,DIM,160)
        b(status,942,y+13,181,7,RIB)
        b(status,942,y+13,181,7,TEAL,width_prop=prop+"Bar")
        t(status,1143,y-11,"00"+units,37,PALE,105,prop)
        b(status,797,y+45,451,1,RIB)
    # Lower bank shares the same data selectors in both pages.
    b(common,32,779,1216,1,RIB)
    t(common,33,785,"EQUIPMENT BAY",20,DIM,325)
    t(common,658,785,"REMOTE LINKS",20,DIM,339)
    for i,key in enumerate(STORES):
        x=32+i*201
        b(common,x,820,193,77,PANEL)
        p(common,key,x+50,857)
        t(common,x+109,828,NAMES[8+i].upper(),21,PALE,83)
        t(common,x+109,861,"OK",18,TEAL,82,"st_"+key)
        b(common,x+2,893,188,3,TEAL,alpha="sel_"+key)
    for i,key in enumerate(FINS):
        x=655+i*100
        b(common,x,820,94,77,PANEL)
        p(common,"fin",x+21,857)
        t(common,x+41,825,f"{i+1:02}",29,PALE,50)
        t(common,x+40,862,"OK",17,DIM,54,"st_"+key)
        fail_label=[];t(fail_label,x+40,862,"FAIL",17,FAULT,54);s.group("Lost "+key,fail_label,common,"fault_"+key)
        b(common,x+2,893,90,3,TEAL,alpha="sel_"+key)
        b(common,x,820,4,77,FAULT,alpha="fault_"+key)
    # Mode strip is deliberately confined to the last 90 px.
    b(common,32,923,1216,2,RIB)
    t(common,33,943,"FIXTURE",25,DIM,131)
    for i,letter in enumerate("ABCD"):
        x=145+i*68
        b(common,x,936,61,54,PANEL)
        t(common,x+20,945,letter,32,PALE,45)
        b(common,x,987,61,3,TEAL,alpha="case"+letter)
    b(common,435,936,170,54,PANEL);t(common,449,946,"AUTO  /  OFF",25,PALE,155,"autoText")
    t(common,682,947,"TEST SEQUENCE A–D",22,DIM,340)
    b(common,1090,936,158,54,PANEL);t(common,1104,948,"SELF TEST",23,PALE,141)
    # A native tactical plate. Marker labels and health table update from each individual fin.
    b(tactical,32,160,736,602,PANEL)
    p(tactical,"network-scale",400,463)
    b(tactical,400,463,228,2,TEAL,"Network scan",angle="sweep")
    t(tactical,53,182,"LOCAL / RELATIVE",23,DIM,279)
    t(tactical,62,713,"SIMULATED LINK POSITIONS",20,DIM,395)
    import math
    for i,key in enumerate(FINS):
        angle=i*math.tau/6-.8
        x=400+math.cos(angle)*(130+i%3*22);y=463+math.sin(angle)*(130+i%3*22)
        b(tactical,x-5,y-5,10,10,TEAL,"Beacon",shape="Ellipse")
        b(tactical,x-6,y-6,12,12,FAULT,"Lost beacon",alpha="fault_"+key,shape="Ellipse")
        t(tactical,x+11,y-20,f"{i+1:02}",22,PALE,55)
    t(tactical,797,176,"LINK MONITOR",48,PALE,440)
    for i,key in enumerate(FINS):
        y=255+i*75
        b(tactical,795,y,451,63,PANEL)
        b(tactical,795,y,4,63,TEAL,alpha="sel_"+key)
        t(tactical,811,y+12,f"FIN   {i+1:02}",28,PALE,156)
        t(tactical,1020,y+16,"OK",21,DIM,92,"st_"+key)
        fail_label=[];t(fail_label,1020,y+16,"FAIL",21,FAULT,92);s.group("Fail "+key,fail_label,tactical,"fault_"+key)
        t(tactical,1150,y+10,"100%",28,PALE,94,"lv_"+key)
    # Boot film uses live animation and real artwork, never a whole-screen PNG.
    b(boot,0,0,1280,1024,INK)
    p(boot,"frame",401,513)
    t(boot,697,241,"FT / 01",78,PALE,426)
    t(boot,701,345,"INSTRUMENT SELF TEST",30,TEAL,460)
    t(boot,700,409,"DISPLAY BUS",34,PALE,455,"bootName")
    b(boot,702,490,474,9,RIB);b(boot,702,490,474,9,TEAL,width_prop="bootBar")
    t(boot,701,554,"00%",72,PALE,330,"bootPercent")
    t(boot,701,709,"PRESS TO SKIP",24,DIM,360)
    s.group("Status workstation",status,s.stack,"statusOn")
    s.group("Relative link plot",tactical,s.stack,"tacticalOn")
    s.group("Shared input strip",common,s.stack)
    s.group("Power on test",boot,s.stack,"bootOn")

def to_luau(obj):
    if isinstance(obj,dict):return "{"+",".join("["+json.dumps(k)+"]="+to_luau(v) for k,v in obj.items())+"}"
    if isinstance(obj,list):return "{"+",".join(to_luau(v) for v in obj)+"}"
    if isinstance(obj,str):return json.dumps(obj,ensure_ascii=False)
    return str(obj).lower()

def main(stress=False,fixture=None):
    OUT.mkdir(parents=True,exist_ok=True)
    for key in ["Barlow-Regular.ttf","BarlowCondensed-SemiBold.ttf","OFL.txt","OFL-BarlowCondensed.txt"]:shutil.copy2(SHARED/"fonts"/key,OUT/key)
    rows=json.loads((fixture or SHARED/"fixture.json").read_text(encoding="utf8"))["states"]
    alert_modes={key:sorted({row["parts"][key]["status"] for row in rows.values()}-{"ok"}) for key in PARTS}
    pos,maps,anchors=prepare_lenses(alert_modes)
    s=Scene(stress);draw(s,pos,anchors,alert_modes);s.finish()
    replacements={"ALERT_MODES":alert_modes,"STATES":rows,"PARTS":PARTS,"NAMES":NAMES,"MAPS":maps,"BODY":list(PLATE)}
    source=(HERE/"control.luau").read_text(encoding="utf8")
    for key,value in replacements.items():source=source.replace("--!"+key,to_luau(value))
    (OUT/"control.luau").write_text(source,encoding="utf8")
    (OUT/"rive.yaml").write_text("name: airframe-inspection\nlogs:\n  file: build/rive.log\n  problems: build/problems.log\n",encoding="utf8")
    print(f"{OUT} ({len(s.assets)} images, {len(s.props)} bound fields)")
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--stress",action="store_true");parser.add_argument("--fixture",type=Path)
    args=parser.parse_args()
    main(args.stress,args.fixture)
