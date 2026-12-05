"""Build the editable FT-01 linear seat, pressure suit and controls. All dimensions are metres.
Authoring coordinates match Godot: X right, Y up, negative Z forward. Convert once at mesh creation.
"""
import bpy
import bmesh
import math
from mathutils import Vector, Matrix
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/dev002/cabin"
GAME = ROOT / "game/integration/cabin"
bpy.ops.wm.read_factory_settings(use_empty=True)
V = Vector
def b(v):
    return V((v[0],-v[2],v[1]))
def color(code):
    s = [int(code[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in s)+(1,)
def mat(name,code,metal=0,rough=.6):
    m=bpy.data.materials.new(name);m.diffuse_color=color(code);m.use_nodes=True
    node=m.node_tree.nodes.get("Principled BSDF")
    node.inputs["Base Color"].default_value=m.diffuse_color
    node.inputs["Metallic"].default_value=metal;node.inputs["Roughness"].default_value=rough
    return m
shell=mat("Baked basalt enamel","4D5B5C",.43,.50)
dark=mat("Oxidized edge","263239",.58,.48)
steel=mat("Machined alloy","829097",.66,.34)
rubber=mat("Black elastomer","18272B",.07,.72)
pad=mat("Seat woven charcoal","344348",.12,.85)
suit=mat("Pressure suit sage","839186",.06,.81)
panel=mat("Suit shadow panels","596F68",.08,.75)
pier=mat("Fabric binding","B1B7A3",.09,.76)
glove=mat("Glove leather","4D5C57",.12,.59)
grip=mat("Glove pads","263733",.06,.8)
amber=mat("Ochre safety enamel","DBA25B",.25,.46)
ivory=mat("Equipment ivory","BCBB9E",.28,.48)
visor=mat("Smoked visor","344D53",.53,.22)
orange=mat("Control insert","B87948",.30,.49)
assemblies={}
current="SeatStructure"
def take(obj,material):
    obj.data.materials.append(material)
    assemblies.setdefault(current,[]).append(obj)
    return obj
def box(name,at,dim,material,bevel=.009,rx=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=b(at))
    o=bpy.context.object;o.name=name;o.dimensions=(dim[0],dim[2],dim[1])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        mod=o.modifiers.new("Edge break","BEVEL");mod.width=bevel;mod.segments=2
        bpy.ops.object.modifier_apply(modifier=mod.name)
        normal=o.modifiers.new("Face weighted normals","WEIGHTED_NORMAL")
        bpy.ops.object.modifier_apply(modifier=normal.name)
    o.rotation_euler.x=rx
    return take(o,material)
def sphere(name,at,rad,material):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=14,location=b(at))
    o=bpy.context.object;o.name=name;o.scale=(rad[0],rad[2],rad[1])
    for p in o.data.polygons:p.use_smooth=True
    return take(o,material)
def link(name,a,end,r,material,steps=12):
    v=b(end)-b(a)
    bpy.ops.mesh.primitive_cylinder_add(vertices=steps,radius=r,depth=v.length,location=(b(a)+b(end))*.5)
    o=bpy.context.object;o.name=name;o.rotation_euler=v.to_track_quat("Z","Y").to_euler()
    for poly in o.data.polygons:poly.use_smooth=len(poly.vertices)==4
    return take(o,material)
def plate(name,outline,thickness,material):
    """A formed sheet with a visible returned edge, including its reverse face."""
    offset=V(thickness);points=[V(v) for v in outline]
    count=len(points)
    data=bpy.data.meshes.new(name)
    vertices=[b(v) for v in points]+[b(v+offset) for v in points]
    faces=[tuple(range(count)),tuple(reversed(range(count,2*count)))]
    for i in range(count):
        j=(i+1)%count;faces.append((j,i,i+count,j+count))
    data.from_pydata(vertices,[],faces);data.update()
    bm=bmesh.new();bm.from_mesh(data);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(data);bm.free()
    obj=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    edge=obj.modifiers.new("Pressed edge radius","BEVEL");edge.width=.004;edge.segments=2
    bpy.ops.object.modifier_apply(modifier=edge.name)
    return take(obj,material)
def join(objs,name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join()
    o=bpy.context.object;o.name=name;bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    return o
# Linear carriage and articulated hardware. Restrict solid structure below the sight line.
box("seat pan",(0,.624,.085),(.54,.096,.54),shell,.035)
box("contoured bucket",(0,.688,.08),(.458,.085,.44),pad,.039,-.07)
box("reclining seat",(0,1.02,.36),(.48,.76,.106),shell,.04,-.16)
for k in range(6):
    box("segmented back upholstery",(0,.796+.093*k,.284+.014*k),(.423-.012*abs(k-3),.083,.073),pad,.026,-.16)
box("head cushion",(0,1.46,.432),(.322,.234,.10),pad,.035,-.10)
for side in (-1,1):
    x=side
    link("carriage spar",(x*.226,.21,.43),(x*.226,.46,-.68),.033,dark)
    link("linear running surface",(x*.227,.286,.40),(x*.227,.527,-.68),.016,steel)
    link("seat runner",(x*.211,.69,.28),(x*.211,1.57,.46),.025,steel)
    box("head wing",(x*.213,1.469,.378),(.087,.218,.219),shell,.032,-.13)
    box("temple pad",(x*.184,1.47,.348),(.05,.163,.14),pad,.021,-.13)
    box("armrest",(x*.337,.865,.094),(.129,.11,.407),shell,.035)
    box("elbow pad",(x*.34,.93,.119),(.117,.043,.277),pad,.019)
    box("carriage track",(x*.342,.80,-.064),(.087,.094,.258),dark,.013)
    link("console boom",(x*.307,.58,.175),(x*.337,.78,-.363),.033,shell)
    link("display bridge",(x*.337,.78,-.363),(x*.36,1.00,-.393),.026,dark)
    box("service pack",(x*.451,.687,.095),(.128,.184,.36),shell,.024)
    for i in range(5):
        box("vent",(x*.452,.725,-.035+i*.048),(.13,.018,.012),dark,.004)
    for zpos in (-.028,.205):
        link("service cover screws",(x*.515,.698,zpos),(x*.521,.698,zpos),.007,steel,8)
    box("module tab",(x*.514,.665,.127),(.008,.021,.063),amber,.003)
    link("display inner rod",(x*.334,.795,-.35),(x*.367,.96,-.383),.013,steel)
    link("forward support",(x*.199,.386,-.52),(x*.17,.94,-.474),.022,steel)
    box("base mounting lug",(x*.235,.515,-.58),(.096,.089,.151),shell)
box("foot platform",(0,.209,-.383),(.55,.037,.423),dark,.015)
box("distance cross member",(0,.198,-.59),(.562,.073,.071),shell)
for i in range(8):box("floor channel",((i-3.5)*.06,.23,-.38),(.01,.011,.36),rubber,.003)
for side,tag in ((-1,"L"),(1,"R")):
    x=side*.308
    current="Raker"+tag
    link("horizontal trunnion",(x-.051,.852,-.16),(x+.051,.852,-.16),.042,dark,20)
    link("ball carrier",(x,.851,-.16),(x,.962,-.157),.027,steel,16)
    sphere("lower retainer",(x,.942,-.157),(.052,.032,.056),shell)
    sphere("force control sphere",(x,.977,-.157),(.054,.054,.054),rubber)
    sphere("tactile control insert",(x+side*.032,.985,-.188),(.021,.020,.016),orange)
    link("throat collar",(x,.925,-.157),(x,.939,-.157),.038,steel,24)
    link("pivot thrust face",(x+side*.050,.852,-.16),(x+side*.056,.852,-.16),.026,steel,20)
    link("pivot cap",(x+side*.056,.852,-.16),(x+side*.059,.852,-.16),.011,rubber,8)
    current="Pedal"+tag
    box("shoe contact",(side*.146,.252,-.401),(.145,.034,.268),shell,.012)
    for k in range(6):
        box("anti skid cleat",(side*.146,.271,-.459+k*.027),(.119,.009,.010),rubber,.002)
    current="SeatStructure"

# Formed lower cockpit tub. The side sill dips beside each forearm; the upper hemisphere is open.
box("forward equipment trunk",(0,.65,-.554),(.49,.285,.104),dark,.033,-.20)
plate("central cast apron",[(-.219,.966,-.433),(.219,.966,-.433),(.250,.821,-.424),(.188,.742,-.467),(-.188,.742,-.467),(-.25,.821,-.424)],(0,0,-.05),shell)
plate("central inset service cover",[(-.177,.938,-.427),(.177,.938,-.427),(.161,.807,-.426),(-.161,.807,-.426)],(0,0,-.008),dark)
for k in range(7):
    box("guarded extraction grille",((k-3)*.037,.862,-.415),(.021,.055,.009),rubber,.003,-.12)
box("apron threshold",(0,.786,-.423),(.273,.015,.017),steel,.004)
for side in (-1,1):
    x=side
    plate("instrument wing return",[(x*.205,.949,-.455),(x*.405,.933,-.392),(x*.557,.911,-.298),(x*.548,.798,-.280),(x*.389,.786,-.331),(x*.247,.818,-.416)],(0,0,-.052),shell)
    plate("wing lower panel",[(x*.269,.907,-.432),(x*.401,.89,-.376),(x*.492,.877,-.319),(x*.484,.816,-.315),(x*.375,.817,-.35),(x*.276,.841,-.419)],(0,0,-.012),dark)
    link("wing perimeter edging",(x*.267,.833,-.412),(x*.488,.810,-.302),.008,steel,12)
    # Three pieces meet under each screen and fold into the floor near the pedals.
    plate("forward bulkhead",[(x*.17,.736,-.516),(x*.50,.783,-.315),(x*.532,.483,-.550),(x*.271,.288,-.694),(x*.145,.371,-.658)],(0,0,-.033),shell)
    plate("sill forward return",[(x*.535,.943,-.289),(x*.651,.961,-.257),(x*.695,.828,-.490),(x*.579,.401,-.661),(x*.487,.421,-.627)],(x*.027,0,0),dark)
    plate("sill aft return",[(x*.625,.976,.416),(x*.640,1.095,.543),(x*.574,1.135,.656),(x*.524,.407,.580),(x*.593,.355,.361)],(x*.03,0,0),shell)
    plate("inboard sill",[(x*.602,.887,-.30),(x*.617,.834,-.146),(x*.604,.689,.045),(x*.601,.703,.253),(x*.625,.978,.415),(x*.6,.347,.465),(x*.541,.268,-.51)],(x*.024,0,0),shell)
    link("sill rub rail fore",(x*.615,.886,-.304),(x*.627,.839,-.144),.023,dark)
    link("sill rub rail aft",(x*.616,.709,.25),(x*.634,.979,.414),.023,dark)
    link("forward housing cheek",(x*.539,.907,-.299),(x*.63,.901,-.248),.031,shell)
    plate("sill instrument insert",[(x*.589,.838,-.25),(x*.64,.849,-.24),(x*.647,.825,-.15),(x*.608,.805,-.153)],(0,-.012,0),dark)
    for k in range(3):
        box("guarded rocker",(x*.618,.845-k*.007,-.222+k*.028),(.023,.014,.012),ivory if k==0 else rubber,.004)
    for zpos in (-.17,.03,.23):
        link("removable sill captive bolt",(x*.621,.57,zpos),(x*.638,.57,zpos),.009,steel,8)
    link("seat bay rear arch",(x*.584,.52,.58),(x*.583,1.20,.60),.055,dark)
    link("rear arch shoulder",(x*.583,1.20,.60),(x*.373,1.61,.628),.050,shell)
    link("rear overhead knuckle",(x*.373,1.61,.628),(x*.167,1.68,.631),.044,shell)
    link("knee sill stiffener",(x*.604,.416,.382),(x*.548,.319,-.490),.021,steel)
plate("forward footwell shield",[(-.26,.228,-.64),(.26,.228,-.64),(.26,.449,-.656),(.16,.579,-.605),(-.16,.579,-.605),(-.26,.449,-.656)],(0,0,-.027),dark)
link("rear header",(-.193,1.675,.63),(.193,1.675,.63),.04,shell)

for key,objects in assemblies.items(): join(objects,key)

# Skeleton and fit landmarks are expressed in seat coordinates, with the rest pilot already seated.
bones={}
def bone(name,head,tail,parent=None):
    bones[name]=(V(head),V(tail),parent)
def ik(a,c,l1,l2,pole):
    d=c-a;n=d.normalized();t=(l1*l1-l2*l2+d.length_squared)/(2*d.length)
    axis=(V(pole)-n*V(pole).dot(n)).normalized()
    return a+n*t+axis*math.sqrt(max(0,l1*l1-t*t))
pelvis=V((0,.739,.161));neck=V((0,1.320,.23));head=V((0,1.523,.24))
bone("Pelvis",pelvis,(0,.92,.184))
bone("Chest",(0,.92,.184),neck,"Pelvis")
bone("Head",neck,head,"Chest")
for side,tag in ((-1,"L"),(1,"R")):
    shoulder=V((side*.203,1.235,.176));wrist=V((side*.32,.985,-.071))
    elbow=ik(shoulder,wrist,.303,.267,(side*.6,-.83,.63))
    hi=V((side*.128,.75,.144));ankle=V((side*.146,.343,-.332))
    knee=ik(hi,ankle,.407,.407,(side*.18,1,-.35))
    bone("Upper"+tag,shoulder,elbow,"Chest");bone("Fore"+tag,elbow,wrist,"Upper"+tag)
    bone("Hand"+tag,wrist,wrist+V((0,.039,-.087)),"Fore"+tag)
    bone("Thigh"+tag,hi,knee,"Pelvis");bone("Shin"+tag,knee,ankle,"Thigh"+tag)
    bone("Foot"+tag,ankle,ankle+V((0,-.055,-.161)),"Shin"+tag)
    for j in range(5):
        if j<4:
            px=side*(-.029+.0195*j);drop=abs(j-1)*.003
            points=[(px,.044-drop,-.082+drop),(px+side*.003,.039-drop,-.117+drop),(px,.015-drop,-.145+drop),(px-side*.003,-.006-drop,-.141+drop)]
        else:points=[(-side*.031,.02,-.042),(-side*.053,.012,-.067),(-side*.064,-.004,-.096),(-side*.061,-.025,-.107)]
        for k in range(3):bone(f"D{j}{k}{tag}",wrist+V(points[k]),wrist+V(points[k+1]),"Hand"+tag if k==0 else f"D{j}{k-1}{tag}")
rig_data=bpy.data.armatures.new("Pressure suit skeleton");rig=bpy.data.objects.new("PilotRig",rig_data)
bpy.context.collection.objects.link(rig);bpy.context.view_layer.objects.active=rig;rig.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
for name,(h,t,par) in bones.items():
    bone_edit=rig_data.edit_bones.new(name);bone_edit.head=b(h);bone_edit.tail=b(t)
    if par:bone_edit.parent=rig_data.edit_bones[par]
bpy.ops.object.mode_set(mode="OBJECT")

# Each sewn limb is one continuous tube across its joint; edge loops blend weights across the bend.
parts={}
def tube(name,rings,material,headgear=False,segments=18,ref=(1,0,0)):
    vs=[];fs=[];weights=[]
    for i,(pos,rx,rz,influences) in enumerate(rings):
        pos=V(pos);direction=(V(rings[min(i+1,len(rings)-1)][0])-V(rings[max(i-1,0)][0])).normalized()
        u=V(ref)-direction*V(ref).dot(direction)
        if u.length<.01:u=V((0,0,1))-direction*direction.z
        u.normalize();v=direction.cross(u).normalized()
        for j in range(segments):
            theta=2*math.pi*j/segments
            vs.append(b(pos+u*(math.cos(theta)*rx)+v*(math.sin(theta)*rz)));weights.append(influences)
            if i:
                p=(i-1)*segments+j;q=(i-1)*segments+(j+1)%segments;fs.append((p,q,q+segments,p+segments))
    fs.append(tuple(reversed(range(segments))));fs.append(tuple(range(len(vs)-segments,len(vs))))
    data=bpy.data.meshes.new(name);data.from_pydata(vs,[],fs);data.update()
    obj=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(obj);obj.data.materials.append(material)
    for face in data.polygons:face.use_smooth=len(face.vertices)==4
    groups={}
    for i,weights_i in enumerate(weights):
        for bn,weight in weights_i.items():
            if weight<=0:continue
            if bn not in groups:groups[bn]=obj.vertex_groups.new(name=bn)
            groups[bn].add([i],weight,"REPLACE")
    parts.setdefault("HeadGear" if headgear else "PressureSuit",[]).append(obj)
def fitted(name,levels,m,headgear=False):
    tube(name,[(V(p),w,d,{joint:1}) for p,w,d,joint in levels],m,headgear)
def soft_part(name,center,size,m,joint,headgear=False):
    center=V(center);w,h,d=size
    levels=[]
    for offset,width in [(-.999,.04),(-.84,.54),(-.55,.84),(0,1),(.55,.84),(.84,.54),(.999,.04)]:
        levels.append((center+V((0,h*offset,0)),w*width,d*width,joint))
    fitted(name,levels,m,headgear)
def chain_skin(name,up,low,widths,material):
    a,j,_=bones[up];_,e,_=bones[low]
    rings=[]
    for t,wx,wz,ratio in widths:
        p=a.lerp(j,t) if t<=1 else j.lerp(e,t-1)
        rings.append((p,wx,wz,{up:1-ratio,low:ratio}))
    tube(name,rings,material)
def band(name,joint,t,w,d,length,material):
    a,e,_=bones[joint];axis=(e-a).normalized();p=a.lerp(e,t)
    fitted(name,[(p-axis*length/2,w*.93,d*.93,joint),(p-axis*length*.34,w,d,joint),(p+axis*length*.34,w,d,joint),(p+axis*length/2,w*.93,d*.93,joint)],material)
tube("waist to shoulders",[(V((0,y,z)),w,d,{"Pelvis":1-blend,"Chest":blend}) for y,z,w,d,blend in [
    (.702,.151,.124,.095,0),(.752,.150,.176,.122,0),(.825,.155,.170,.127,.05),(.905,.170,.152,.117,.35),(.985,.18,.171,.13,.8),(1.078,.188,.187,.134,1),(1.179,.192,.212,.139,1),(1.245,.20,.200,.122,1),(1.287,.211,.123,.096,1),(1.303,.218,.087,.078,1)]],suit,segments=28)
soft_part("ribbed neck seal",neck,(.093,.068,.085),rubber,"Head",True)
soft_part("helmet shell",(0,1.461,.233),(.139,.165,.145),ivory,"Head",True)
# Visor occupies the forward part of the shell. The head can be excluded from the eye camera.
soft_part("visor gasket",(0,1.473,.163),(.133,.103,.094),rubber,"Head",True)
soft_part("smoked visor",(0,1.48,.153),(.128,.089,.09),visor,"Head",True)
soft_part("chin seal",(0,1.378,.151),(.097,.044,.061),shell,"Head",True)
for side,tag in ((-1,"L"),(1,"R")):
    up="Upper"+tag;lo="Fore"+tag;hand="Hand"+tag
    chain_skin("continuous sleeve",up,lo,[(0,.075,.078,0),(.16,.089,.083,0),(.37,.079,.075,0),(.69,.067,.063,.03),(.89,.058,.057,.24),(1,.056,.058,.5),(1.13,.062,.062,.76),(1.36,.066,.064,.99),(1.68,.054,.052,1),(1.96,.043,.042,1)],suit)
    chain_skin("trouser connected knee","Thigh"+tag,"Shin"+tag,[(0,.092,.092,0),(.24,.106,.105,0),(.59,.097,.092,0),(.85,.078,.078,.18),(1,.071,.072,.5),(1.17,.070,.072,.82),(1.42,.077,.073,1),(1.7,.060,.063,1),(1.94,.05,.052,1)],panel)
    a,end,_=bones[up]
    fitted("sleeve utility pocket",[(a.lerp(end,t)+V((side*dx,0,0)),thick,w,up) for t,dx,thick,w in [
        (.27,.071,.007,.030),(.34,.077,.011,.042),(.51,.069,.011,.04),(.57,.063,.009,.033)]],panel)
    fitted("sleeve flap piping",[(a.lerp(end,t)+V((side*.082,0,0)),.004,.035,up) for t in (.32,.346)],pier)
    a,end,_=bones[lo]
    fitted("forearm underpatch",[(a.lerp(end,t)+V((side*dx,-.005,0)),thick,w,lo) for t,dx,thick,w in [
        (.18,.064,.006,.021),(.31,.071,.007,.034),(.56,.066,.007,.03),(.70,.059,.005,.018)]],panel)
    for t in (.11,.19,.27):
        band("sleeve elbow pleat",lo,t,.062,.061,.009,panel)
    band("upper sleeve binding",up,.27,.087,.081,.022,panel)
    band("wrist gasket",lo,.89,.05,.049,.047,rubber)
    band("glove gauntlet",lo,.965,.052,.049,.048,glove)
    band("boot ankle seal","Shin"+tag,.89,.060,.061,.067,rubber)
    knee=bones["Shin"+tag][0]
    soft_part("knee reinforcement",knee+V((0,.017,-.028)),(.071,.060,.069),glove,"Shin"+tag)
    ankle=bones["Foot"+tag][0]
    fitted("flight boot",[(ankle+V((0,y,z)),w,d,"Foot"+tag) for y,z,w,d in [(-.064,-.064,.051,.113),(-.059,-.068,.060,.128),(-.043,-.064,.064,.124),(-.018,-.04,.062,.101),(.016,-.01,.051,.066),(.05,0,.049,.053)]],glove)
    fitted("boot welt",[(ankle+V((0,y,-.071)),w,d,"Foot"+tag) for y,w,d in [(-.069,.056,.123),(-.063,.064,.132),(-.055,.062,.131)]],rubber)
    wrist=bones[hand][0]
    fitted("glove palm",[(wrist+V((0,y,z)),w,d,hand) for y,z,w,d in [(0,0,.035,.031),(.012,-.019,.042,.034),(.030,-.04,.047,.034),(.04,-.064,.047,.029),(.044,-.084,.040,.021)]],glove)
    soft_part("back of hand",wrist+V((0,.060,-.055)),(.035,.014,.040),panel,hand)
    for j in range(4):
        knuckle=wrist+V((side*(-.029+.0195*j),.064,-.077+abs(j-1)*.004))
        soft_part("knuckle pad",knuckle,(.009,.005,.014),grip,hand)
    for j in range(5):
        finger=[]
        for k in range(3):
            n=f"D{j}{k}{tag}";a,e,_=bones[n];p=f"D{j}{k-1}{tag}"
            rr=.0107 if j in (0,1,4) else .0092
            weights={n:1} if k==0 else {p:.45,n:.55}
            finger.append((a,rr,rr*.92,weights));finger.append((a.lerp(e,.54),rr*.96,rr*.93,{n:1}))
        finger.append((e,rr*.68,rr*.73,{n:1}));finger.append((e+(e-a).normalized()*.004,rr*.18,rr*.2,{n:1}))
        tube("curled glove digit",finger,glove,segments=12)
    ankle=bones["Foot"+tag][0]
    for offset in (-.114,-.085,-.057):
        soft_part("boot bridge saddle",ankle+V((0,-.018,offset)),(.046,.009,.008),rubber,"Foot"+tag)
    fitted("temple hinge guard",[(V((side*x,y,z)),w,d,"Head") for x,y,z,w,d in [
        (.082,1.367,.154,.018,.025),(.112,1.389,.168,.018,.040),(.129,1.432,.198,.018,.036),(.126,1.470,.21,.016,.028)]],ivory,True)
    fitted("visor eyebrow seal",[(V((side*x,y,z)),w,d,"Head") for x,y,z,w,d in [
        (.009,1.549,.105,.014,.01),(.045,1.545,.107,.014,.012),(.085,1.533,.128,.013,.012),(.110,1.510,.151,.012,.013)]],rubber,True)
    ear=(side*.123,1.455,.227);soft_part("helmet comms",ear,(.029,.07,.065),shell,"Head",True)
    soft_part("casing medallion",(side*.141,1.456,.221),(.019,.043,.042),steel,"Head",True)
    # Webbing follows the body contour. Shoulder loops bridge around the collar.
    fitted("four point harness",[(V((side*x,y,z)),w,.014,"Chest") for x,y,z,w in [
        (.075,.903,.054,.027),(.099,1.004,.052,.027),(.139,1.115,.058,.029),(.151,1.205,.076,.031),(.146,1.261,.112,.029),(.134,1.282,.178,.029),(.135,1.25,.256,.029)]],rubber)
    fitted("adjuster",[(V((side*.126,1.077,.045)),.033,.014,"Chest"),(V((side*.132,1.103,.048)),.035,.015,"Chest")],steel)
soft_part("harness buckle",(0,.91,.049),(.056,.036,.023),shell,"Chest")
soft_part("buckle release",(0,.916,.029),(.020,.016,.008),amber,"Chest")
for n in range(3):
    soft_part("seat collar seal",(0,1.304+n*.012,.215),(.090,.008,.079),panel,"Chest")
for name,objects in parts.items():
    mesh=join(objects,name);mesh.parent=rig;mod=mesh.modifiers.new("Suit skin","ARMATURE");mod.object=rig;mod.use_deform_preserve_volume=True
rig.show_in_front=True
OUT.mkdir(parents=True,exist_ok=True);GAME.mkdir(parents=True,exist_ok=True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/"linear_seat.blend"),compress=True)
bpy.ops.export_scene.gltf(filepath=str(GAME/"linear_seat.glb"),export_format='GLB',export_animations=False,export_yup=True)
