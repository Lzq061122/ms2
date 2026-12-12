"""Local editable mechanical props. Author coordinates in Godot metres, convert to Blender Z-up."""
import bpy, math, sys
from pathlib import Path
out=Path(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)

def xyz(v):
    x,y,z=v
    return x,-z,y
def paint(name,rgb,glow=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    c=[(int(rgb[i:i+2],16)/255)**2.2 for i in (0,2,4)]+[1.]
    for k,v in [('Base Color',c),('Metallic',.36),('Roughness',.38),('Emission Color',c),('Emission Strength',glow)]:
        p.inputs[k].default_value=v
    m.diffuse_color=c
    return m
slate=paint('Ceramic graphite','283342')
steel=paint('Burnished steel','67738a')
alloy=paint('Titanium','bac4b8')
green=paint('Patina','519481')
light=paint('Field green','9db45e')
deep=paint('Petrol','26545b')
red=paint('Red oxide','b64539')
wine=paint('Heat shield','672632')
cream=paint('Rescue','f0ac42')
glass=paint('Sensor','ff3d4d',5)
hot=paint('Hot core','ffa124',3)
blue=paint('Ion','62d5ff',4)

def anchor(parent,name,pos=(0,0,0),data=None):
    o=bpy.data.objects.new(name,data)
    bpy.context.scene.collection.objects.link(o)
    o.parent=parent
    o.location=xyz(pos)
    return o

def shell(p,pos,dims,mat,name='Panel',rim=.19,taper=.95,sweep=0,bevel=.07):
    x,y,z=[t/2 for t in dims]
    r=min(x,y)*rim
    v=[]
    for end in (-1,1):
        for a,b in ((x-r,y),(-x+r,y),(-x,y-r),(-x,-y+r),(-x+r,-y),(x-r,-y),(x,-y+r),(x,y-r)):
            k=taper if end<0 else 1
            v.append(xyz((a*k,b*k+(sweep if end<0 else 0),end*z)))
    faces=[list(range(7,-1,-1)),list(range(8,16))]+[(j,(j+1)%8,(j+1)%8+8,j+8) for j in range(8)]
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(v,[],faces)
    mesh.materials.append(mat)
    o=anchor(p,name,pos,mesh)
    b=o.modifiers.new("Edge","BEVEL")
    b.width=min(bevel,min(dims)*.13)
    b.segments=2
    return o

def duct(p,pos,r,length,mat,name='Duct',ratio=.9):
    return shell(p,pos,(2*r,2*r,length),mat,name,.59,ratio)
def vane(p,pos,w,h,d,mat,rake):
    o=shell(p,pos,(w,h,d),mat,rim=.32,taper=.76)
    o.rotation_euler.y=rake
    return o
def vent(p,x,y,z,w,count):
    shell(p,(x,y,z),(w,count*.21+.16,.22),slate)
    for n in range(count):
        shell(p,(x,y+(n-(count-1)/2)*.21,z-.13),(w*.86,.085,.1),steel)
def drive(p,x,y,z,r,name):
    duct(p,(x,y,z),r,1.75*r,slate,ratio=.72)
    duct(p,(x,y,z+.8*r),r*.89,.42*r,steel)
    duct(p,(x,y,z+1.04*r),r*.76,.16*r,blue)
    anchor(p,name,(x,y,z+1.16*r))

suit=anchor(None,'Escort')
torso=anchor(suit,'Chest',(0,2,0))
shell(torso,(0,.1,0),(5.8,4.4,3.9),slate,rim=.42)
shell(torso,(0,0,-1.55),(4.85,3.1,1.22),deep,'TorsoSkin',.45,.79)
shell(torso,(0,.05,-2.26),(1.67,1.92,.69),green,rim=.42)
shell(torso,(0,-.42,-2.65),(1.06,.23,.12),cream)
shell(torso,(0,-2,0),(3.29,1.26,2.87),steel)
shell(suit,(0,-1.06,0),(5.3,1.71,3.31),deep)
shell(suit,(0,-1.53,-1.8),(1.22,2.08,1.5),light,sweep=-.42)
pack=anchor(torso,'Backpack',(0,.5,2.64))
shell(pack,(0,0,0),(4.5,3.93,2.18),steel)
head=anchor(torso,'Optic',(0,3.67,-.3))
shell(head,(0,0,0),(2.8,2.46,2.62),deep,rim=.55)
shell(head,(0,.64,-.39),(3.21,1.38,2.65),green,rim=.48,sweep=-.12)
shell(head,(0,-.13,-1.32),(2.53,.62,.33),slate)
shell(head,(0,-.13,-1.55),(1.95,.17,.19),glass)
shell(head,(0,-.84,-1.1),(1.42,.77,1.2),steel,rim=.45)
for side,label in [(-1,'L'),(1,'R')]:
    drive(pack,side*1.38,-.41,1.3,.84,'Nozzle'+label)
    shell(pack,(side*2.18,1.87,0),(.73,3.2,1.35),green)
    vane(head,(side*1.41,.51,.0),.33,2.61,.73,light,side*.17)
    shell(torso,(side*1.98,1.14,-1.29),(2.36,2.37,2.2),green,rim=.31,sweep=-.52)
    vent(torso,side*1.83,.65,-2.46,1.61,4)
    vane(suit,(side*2.33,-1.93,0),1.87,2.76,3.93,green,side*.39)
    hip=anchor(suit,'Hip'+label,(side*1.35,-1.34,0))
    shell(hip,(0,-1.84,0),(2.07,3.61,2.11),steel,rim=.48)
    knee=anchor(hip,'Knee'+label,(0,-3.77,0))
    duct(knee,(0,0,-.77),1.08,2.2,slate)
    shell(knee,(0,0,-1.67),(1.4,2.31,.97),light,sweep=.32)
    shell(knee,(0,-2.18,.23),(2.54,4.18,3.04),green,rim=.45,sweep=.6)
    shell(knee,(0,-2.73,-1.13),(1.74,2.88,.68),deep)
    drive(knee,0,-2.91,1.58,.61,'Heel'+label)
    shell(knee,(0,-4.37,-.83),(2.51,1.32,4.08),slate,sweep=-.35)
    shell(knee,(0,-4.04,-1.24),(2.37,1.19,3.28),deep,sweep=-.48)
    arm=anchor(torso,'Arm'+label,(side*3.72,1.38,0))
    shell(arm,(0,-1.4,0),(1.86,3.86,2.19),steel,rim=.47)
    vane(arm,(side*.5,.26,0),3.49,3.12,4.43,green,-side*.18)
    vane(arm,(side*.65,.87,-.28),3.34,1.62,4.45,light,-side*.18)
    for j in range(3):
        shell(arm,(side*(.08+j*.34),.66,-2.57),(.21,.64,.09),cream)
    hand=anchor(arm,'Elbow'+label,(0,-3.1,0))
    shell(hand,(0,-1.61,0),(2.02,3.58,2.62),deep,rim=.35)
    shell(hand,(0,-3.46,0),(1.55,1.33,1.55),slate)
    for j in range(3):
        shell(hand,(side*.41,-3.13-.33*j,-.72),(1.13,.25,.39),steel)
shield=anchor(torso,'Buckler',(-5.18,-1.44,-2.03))
shell(shield,(0,0,0),(3.57,7.55,1.05),slate,rim=.46)
shell(shield,(0,0,-.48),(3.47,7.13,.78),green,rim=.43)
shell(shield,(0,.38,-.91),(.67,5.17,.44),light)
shell(shield,(0,1.12,-1.17),(2.4,.33,.16),cream)
gun=anchor(torso,'EmitterRig',(3.72,-.59,-3.4))
shell(gun,(0,0,-1.74),(1.73,1.95,6.73),slate,'Receiver')
shell(gun,(0,.26,-2.13),(1.88,1.53,4.17),steel)
duct(gun,(0,.12,-5.8),.56,4.53,slate)
for j in range(3):
    duct(gun,(0,.12,-5.27-j*.51),.63,.31,alloy)
duct(gun,(0,.12,-8.02),.48,.19,hot)
anchor(gun,'BeamPort',(0,.12,-8.18))
shell(gun,(0,1.3,-1.72),(.76,.7,2.45),deep)
shell(gun,(0,1.3,-2.99),(.38,.35,.2),glass)

ship=anchor(None,'Cruiser')
shell(ship,(0,0,0),(31,21,113),slate,'Keel',.42,.81,bevel=.68)
shell(ship,(0,0,-53),(27,18,54),red,'Prow',.41,.48,-2,.46)
shell(ship,(0,0,-79),(11.8,7.3,2),wine)
shell(ship,(0,0,-80),(8,1,1),hot)
shell(ship,(0,-8,-19),(25,9,91),wine,rim=.43,sweep=3,bevel=.68)
shell(ship,(0,7,-10),(25,8,93),red,'Spine',.32,.78,-1,.55)
for side in [-1,1]:
    for j in range(7):
        z=-43+14*j
        x=side*(13.35+.27*j)
        shell(ship,(x,-.4,z),(3,14,13.57),red if j%3 else wine,'Belt',.21,.98,bevel=.38)
        shell(ship,(x+side*1.58,1,z),(.47,1.25,10.6),cream if j in (0,5) else steel)
        for k in range(4):
            shell(ship,(x+side*1.65,3.2,z-4+k*2),(.5,.52,1.2),hot)
    vane(ship,(side*19,-4,42),14,11,58,wine,side*.24)
    shell(ship,(side*22,2,44),(15,15,53),red,rim=.52,taper=.68,sweep=-3,bevel=.72)
    shell(ship,(side*22,9,48),(7,2.2,24),steel)
    for k in range(8):
        shell(ship,(side*22,10,39+k*2.48),(6,.71,1.19),slate)
    drive(ship,side*22,2,71.76,6.75,'Engine'+str(side+1))
    drive(ship,side*7,1,65,6.3,'Central'+str(side+1))
    vane(ship,(side*26,9,55),2.24,18,18,red,-side*.41)
    for j in range(5):
        shell(ship,(side*4.2,7,14+j*4),(2.64,8,3.11),wine)
bridge=anchor(ship,'Bridge',(0,13,9))
shell(bridge,(0,1,1),(11,15,14),wine,rim=.36,sweep=2,bevel=.38)
shell(bridge,(0,7,0),(19,5,15),red,rim=.34,taper=.85,bevel=.45)
shell(bridge,(0,7,-.26),(19.3,1.56,15.42),hot)
shell(bridge,(0,9,0),(14,3,14),slate)
for x in [-4,0,4]:
    shell(bridge,(x,13,2),(1,13 if x==0 else 8,1),alloy)
for i,pos in enumerate([(0,11,-41),(0,12,-17),(0,11,38),(0,-12,-24)]):
    p=anchor(ship,'Turret'+str(i),pos)
    shell(p,(0,0,0),(12,6,12),steel,rim=.43,bevel=.55)
    shell(p,(0,1,0),(10.8,6.4,10),wine,rim=.45,bevel=.45)
    for j in [-1,1]:
        duct(p,(j*2.3,0,-9),1.34,14,slate)
        duct(p,(j*2.3,0,-7),1.67,6,red)
        duct(p,(j*2.3,0,-15.8),1.16,.65,hot)
        anchor(p,'Port%d%d'%(i,j+1),(j*2.3,0,-16.3))
suit.scale=(1.115,)*3
for root in (suit,ship):
    bpy.ops.object.select_all(action='DESELECT')
    for o in [root,*root.children_recursive]:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(out/'project/private_rx93'/(root.name+'.glb')),use_selection=True,export_apply=True,export_animations=False)
ship.location.x=50
bpy.ops.wm.save_as_mainfile(filepath=str(out/'fleet.blend'))
