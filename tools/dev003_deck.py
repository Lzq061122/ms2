"""Original modular training deck and crew, in metres. Layout coordinates use Godot's Y-up."""
import bpy,sys,math
from pathlib import Path
from mathutils import Vector, Euler
out=Path(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
paint={}
def mat(tag,hexcode,energy=0):
    m=bpy.data.materials.new(tag)
    m.use_nodes=True
    rgb=tuple((c/255)**2.2 for c in bytes.fromhex(hexcode))+(1.,)
    m.diffuse_color=rgb
    p=m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value=rgb
    p.inputs['Metallic'].default_value=.23 if not energy else 0
    p.inputs['Roughness'].default_value=.39
    if energy:
        p.inputs['Emission Color'].default_value=rgb
        p.inputs['Emission Strength'].default_value=energy
    paint[tag]=m
for t,c in zip('ink steel rim bone gold red navy glass cloth suit stripe'.split(),'101b2a 38495b 798c97 cdd9d5 e39039 963536 213647 0c2634 477276 b7ced4 e8803d'.split()):mat(t,c)
for t,c,p in [('ice','9ce8ff',2.3),('sun','ffb855',2.6),('mint','49e2bc',1.7),('lamp','ffefd9',3.5),('alarm','fc4934',2.3)]:mat(t,c,p)
verts=[]; faces=[]; keys=[]
def part(points,polys,key,pos,rot=(0,0,0)):
    start=len(verts)
    for v in points:
        q=Vector(v)
        q.rotate(Euler(rot))
        x,y,z=q+Vector(pos)
        verts.append((x,-z,y))
    for f in polys:
        faces.append(tuple(i+start for i in f));keys.append(key)
def box(key,x,y,z,w,h,d,rx=0,ry=0,rz=0,tip=1):
    v=[(a*w*.5*(tip if c<0 else 1),b*h*.5,c*d*.5) for c in [-1,1] for b in [-1,1] for a in [-1,1]]
    part(v,[(0,2,3,1),(4,5,7,6),(0,4,6,2),(1,3,7,5),(2,6,7,3),(0,1,5,4)],key,(x,y,z),(rx,ry,rz))
def drum(key,x,y,z,r,h,d=None,tip=1,rx=0,n=16):
    v=[(r*math.cos(i*math.tau/n)*s,j*h/2,(d or r)*math.sin(i*math.tau/n)*s) for j,s in [(-1,1),(1,tip)] for i in range(n)]
    part(v,[tuple(range(n)),tuple(reversed(range(n,n*2)))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)],key,(x,y,z),(rx,0,0))
def finish(name,bevel=.018):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    use=list(dict.fromkeys(keys))
    for key in use:mesh.materials.append(paint[key])
    for poly,key in zip(mesh.polygons,keys):poly.material_index=use.index(key)
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(obj)
    if bevel:
        mod=obj.modifiers.new('Edge roll','BEVEL')
        mod.width=bevel;mod.segments=2;mod.limit_method='ANGLE';mod.use_clamp_overlap=False
        mod.angle_limit=.68
    verts.clear();faces.clear();keys.clear()

# Crew deck. An unobstructed aisle runs behind the equipment.
for room,x in enumerate((34,23,12)):
    box('ink',x,2.85,-23,11,.26,8.5)
    box('ink',x,6.66,-23,11,.2,8.5)
    box('steel',x,4.8,-27,11,3.6,.22)
    for j in range(-5,6):
        box('navy',x+j,2.975,-23,.984,.05,7.9)
        box('steel',x+j,6.52,-23,.96,.16,7.85)
        box('rim',x+j,4.81,-26.81,.95,3.12,.16)
        box('bone',x+j,5.66,-26.71,.9,1.01,.16)
        box('navy',x+j,4.22,-26.7,.91,1.72,.18)
        if j%2==0:
            box('ink',x+j,6.3,-23,.2,.33,7.9)
            box('ice',x+j,6.12,-23,.055,.035,6.6)
    for z in [-26,-20]:
        box('ink',x,6.2,z,10.8,.28,.56)
        box('lamp',x,6.03,z,9.9,.06,.32)
        box('gold',x,3.01,z,10.7,.02,.063)
    for j in range(29):
        box('rim',x-5+j*.36,3.012,-20.22,.16,.014,.05)
    for side in [-1,1]:
        px=x+side*5.26
        box('steel',px,4.58,-25.4,.32,3.28,3.2)
        box('steel',px,4.58,-19.47,.32,3.28,1.03)
        box('ink',px,6.03,-21.88,.42,.96,4.19)
        for z in [-23.87,-20]:
            box('gold',px,4.27,z,.39,2.55,.16)
            box('mint',px-side*.212,4.88,z,.04,.87,.05)
    if room<2:box('steel',x,4.79,-18.75,11,3.55,.16)
for side in [-1,1]:
    x=34+side*1.77
    for y in [3.34,5.25]:
        box('ink',x,y,-24.65,2.48,.41,3.62)
        box('rim',x,y+.17,-24.65,2.36,.16,3.48)
        box('bone',x,y+.33,-24.65,2.18,.23,3.29)
        box('bone',x,y+.53,-25.77,1.73,.21,.65,rx=.13)
        box('cloth',x,y+.48,-24.03,2.2,.17,2.1)
        box('gold',x,y+.58,-23.49,2.18,.04,.17)
        box('ice',x,y-.21,-23.04,1.8,.05,.08)
        for k in [-1,1]:box('steel',x+k*1.21,y+.2,-24.73,.12,.66,3.5)
    for k in [-1,1]:
        box('steel',x+k*1.2,4.6,-23,.17,3.2,.2)
        box('rim',x+k*1.2,4.85,-23,.2,.65,.23)
    for j in range(5):box('rim',x+side*1.51,3.24+.41*j,-22.96,.59,.074,.16)
    box('ink',x+side*1.8,4.25,-22.96,.09,2.54,.16)
    box('mint',x,3.32,-22.82,1.27,.045,.04)
    box('steel',34+side*.29,3.61,-25.32,.51,1.2,.88)
    box('sun',34+side*.29,4.11,-24.84,.29,.04,.05)
for j in range(11):
    x=23+(j-5)*.91
    box('ink',x,4.44,-25.68,.90,2.89,1.44)
    box('cloth' if j%4 else 'steel',x,4.44,-24.91,.842,2.71,.12)
    box('bone',x,5.54,-24.83,.74,.33,.07)
    box('gold',x-.28,5.54,-24.78,.08,.29,.037)
    for k in range(4):box('ink',x,3.39+k*.074,-24.82,.53,.035,.035)
    box('rim',x+.25,4.36,-24.77,.058,.48,.12)
    box('mint',x+.25,4.77,-24.8,.07,.048,.05)
for x in [20.1,25.9]:
    box('cloth',x,3.48,-22.97,2.32,.18,.61)
    for dx in [-.82,.82]:box('rim',x+dx,3.23,-22.97,.18,.45,.52)
for key,y,r,h in [('steel',3.1,1.6,.22),('ink',3.53,1.28,.8),('mint',3.8,1.37,.05),('rim',3.91,1.63,.17),('glass',4,1.53,.032),('ice',4.023,1.21,.018),('navy',4.04,1.18,.016)]:
    drum(key,12,y,-23,r,h,n=48)
for side in [-1,1]:
    for z in [-25.3,-23.65,-22]:
        x=12+side*3.6
        box('steel',x,3.32,z,.43,.63,.49)
        box('cloth',x,3.62,z,.7,.17,.74)
        box('navy',x+side*.33,4,z,.15,.92,.74,rz=-side*.11)
    x=12+side*3.06
    box('rim',x,4.09,-24.1,.82,.16,4.2)
    for z in [-25.3,-23.65]:
        box('ink',x-side*.22,4.39,z,.12,.50,1.04,rz=-side*.2)
        for j in range(5):box('ice' if j!=3 else 'sun',x-side*.12,4.24+j*.07,z,.05,.031,.75-j*.07)
    box('rim',12+side*5.05,4.65,-18.92,.3,3.45,.41)
for y in [3.13,6.28]:
    box('ink',12,y,-18.92,10.44,.33,.52)
    box('sun',12,y,-19.22,9.8,.033,.06)
finish('Habitat',.012)

# Dock and transfer spine, keeping the central rail clear.
for side in [-1,1]:
    box('steel',side*21,3,0,1,34,36)
    for z in range(-16,17,4):
        box('navy',side*20.3,3,z,.75,31,3.63)
        box('rim',side*19.63,4,z,.63,29,.54)
        for y in [-7,0,9,15]:
            box('ink',side*18.93,y,z,1.85,.84,3.97)
            box('gold',side*17.85,y,z,.34,.52,2.85)
            box('ice',side*17.65,y+.28,z,.12,.2,2.46)
    for x in [8,16]:
        box('rim',side*x,18,0,2,1.2,36)
        for z in range(-16,17,4):box('lamp',side*x,17.31,z,1.2,.2,2.93)
    for x in [3,7,12]:
        box('ink',side*x,-12.32,-50,1.83,.33,132)
        box('gold',side*x,-12.12,-50,.24,.08,132)
box('navy',0,3,17,43,33,1)
box('steel',0,19,0,43,.62,35)
box('steel',0,-12.68,-50,43,.51,134)
for i in range(-5,6):
    box('steel',3.72*i,3,16,3.42,30,.9)
    for y in [-5,1,7,13]:
        box('navy',3.72*i,y,15.3,2.87,4.35,.65)
        box('mint',3.72*i,y+1.51,14.94,1.96,.18,.12)
for z in range(-19,-103,-6):
    for side in [-1,1]:
        box('steel',side*14.6,3,z,1,33,5.93)
        box('ink',side*13.98,3,z,.81,33,.8)
        for y in [-9,3,14]:
            box('gold',side*13.39,y,z,.51,.82,5.89)
            box('ice',side*13.01,y,z,.33,.44,4.34)
        box('sun',side*5,-12,z,.48,.16,2.1)
    box('navy',0,20.2,z,30,1.4,5.92)
    box('lamp',0,19.37,z,22,.16,.38)
finish('Hangar',.054)
# Exterior silhouette. Twin open launch decks, dorsal bridge and heat radiators.
for key,x,y,z,w,h,d,tip in [
 ('steel',34,0,172,53,35,241,.48),('red',34,-16,160,50,15,274,.32),
 ('bone',34,12,139,44,16,266,.42),('navy',34,22,181,36,12,141,.75),
 ('bone',34,28,200,28,11,88,.67),('bone',34,40,211,12,26,23,.75),
 ('steel',34,54,208,27,8,27,.6),('bone',34,59,208,30,4,31,.73),
 ('glass',34,54,197,21,5,10,.74),('red',34,65,213,8,12,8,.52)]:
    box(key,x,y,z,w,h,d,tip=tip)
for a in range(-3,4):box('ice',34+2.1*a,54,191.8,1.5,1.9,.6)
for side in [-1,1]:
    x=34+side*34
    box('rim',x,-14,49,33,5,214,tip=.89)
    box('red',x,-17.6,62,27,4,200,tip=.64)
    box('navy',x,-10.9,46,26,1.7,211)
    for u in [-1,1]:
        box('bone',x+u*14.9,-6.8,48,3.5,10,215,tip=.44)
        box('sun',x+u*10.8,-9.89,48,.58,.36,209)
        box('bone',x+u*16.,4,102,3.6,31,103)
        for z in range(-51,80,7):box('ice',x+u*7,-9.91,z,.46,.38,2.7)
    box('bone',x,21,107,36,4,112)
    box('navy',x,23.7,108,18,1.8,85)
    box('bone',x,0,208,39,36,151,tip=.82)
    box('red',x,-14,226,40,10,138,tip=.79)
    box('navy',x,6,287,36,27,35)
    for row in [-1,1]:
        for col in [-1,1]:
            cx=x+col*8.4
            for key,r,z in [('steel',8,301),('ink',7.2,305),('rim',6,310),('ice',5.1,311)]:
                drum(key,cx,6+row*7.1,z,r,9,rx=math.pi/2)
    for i in range(5):
        box('steel',x+side*19,1,153+27*i,6,25,17,rx=-.14)
        for j in range(4):box('ice',x+side*22.3,6,147+27*i+j*3.3,.8,1,1.7)
    box('bone',34+side*62,1,230,51,4,72,ry=-side*.4,rz=side*.12,tip=.23)
    box('red',34+side*79,6,252,10,3,45,ry=-side*.39)
    box('bone',x+side*9,27,253,4,36,40,rx=-.45,tip=.41)
    box('gold',x+side*9,45,261,4.4,3,32)
    box('bone',34+side*17,53,211,18,2,7)
    box('rim',34+side*12,62,212,.85,24,1.1)
    box('alarm',34+side*12,74,212,1.3,1.4,1.5)
    for z in range(65,160,40):
        drum('steel',34+side*8,23,z,6,7)
        box('bone',34+side*8,27,z,9,4,11,tip=.75)
        for j in [-1,1]:box('rim',34+side*8+j*1.5,27,z-11,.98,1,17)
    for k in range(10):
        z=139+14*k
        box('rim',x+side*19.7,13,z,1.2,5,12.4)
        box('navy',x+side*20.4,13.7,z,.48,2.9,10.3)
        for q in range(4):box('sun' if q==0 else 'ice',x+side*20.8,14,z-4+q*2.4,.34,.76,1.39)
        box('rim',x,18.2,z,29,.56,12.9)
        box('bone',x,18.6,z,27,.54,11.2)
        if not k%3:box('gold',x+side*11,19.1,z,2,.6,11.3)
    for z in range(59,128,9):
        box('rim',x+side*17.9,1,z,1.1,28,8.2)
        box('bone',x+side*18.5,7,z,.52,13,7.6)
        box('navy',x+side*18.9,-.3,z,.67,1.7,7.6)
    for i in range(6):
        box('rim',34+side*6,20.4,27+i*6,7.8,1,5.5)
    box('steel',34+side*17,41,220,8,4,26,tip=.23)
    box('ice',34+side*17,42,208,4,.68,1.7)
    box('gold',34+side*9,40,199,2.5,15,2.4)
    box('navy',34+side*9,36,206,5,6,24)
    box('red',x+side*16,20,195,4,6,107,rx=-.04)
finish('Hull',.19)

# Separate rigid parts retain origins at the anatomical joints.
drum('navy',0,.99,0,.172,.22,.133,1.04)
drum('suit',0,1.244,0,.151,.39,.121,1.46)
drum('ink',0,1.47,0,.122,.096,.115)
box('steel',0,1.246,.133,.286,.41,.139)
box('stripe',0,1.34,-.154,.317,.08,.064)
box('navy',0,1.21,-.15,.208,.16,.044)
box('mint',-.03,1.225,-.177,.098,.026,.013)
for s in [-1,1]:
    box('rim',s*.152,1.,-.12,.08,.124,.07)
    box('bone',s*.111,1.35,-.163,.032,.21,.037)
finish('Torso',.009)
for key,y,r,h,d,t in [('suit',.04,.139,.135,.157,1.12),('bone',.16,.16,.137,.169,.94),('suit',.258,.15,.068,.156,.66),('suit',.3,.098,.021,.096,.55)]:
    drum(key,0,y,0,r,h,d,t,n=24)
box('glass',0,.155,-.086,.291,.155,.199)
box('ice',0,.203,-.189,.208,.008,.006)
for s in [-1,1]:box('stripe',s*.156,.13,-.014,.046,.117,.097)
finish('Helmet',.012)
for name,r,h in [('Arm',.085,.311),('Fore',.072,.283),('Thigh',.107,.428),('Leg',.094,.381)]:
    drum('suit',0,-h*.48,0,r*.81,h*.87,r*.9,1.19)
    drum('navy',0,-h+.02,0,r*.85,.082,r*.92)
    drum('stripe',0,-h*.69,0,r*.924,.047,r*.947)
    if name=='Arm':drum('suit',0,-.038,0,.098,.145,.121,.85)
    if name=='Fore':box('ink',0,-.316,-.012,.12,.154,.137)
    if name=='Leg':box('ink',0,-.396,-.046,.165,.157,.286)
    finish(name,.009)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'carrier.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'project/private_rx93/deck.glb'),export_format='GLB',export_apply=True,export_animations=False)
