"""Build an editable Blender rig from the local full equipment 1.041s import.

blender -b --factory-startup -P tools/rx93_mechanical_rig.py -- <imported.blend> <output directory>
The original mesh, material trees, shape keys, packed files and bind coordinates stay in place.
"""
from collections import Counter, defaultdict
from hashlib import sha256
from math import cos, pi, radians, sin, sqrt
from pathlib import Path
import json
import re
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

source, out = (Path(a).resolve() for a in sys.argv[sys.argv.index("--")+1:][:2])
out.mkdir(exist_ok=True, parents=True)
digest = sha256(source.read_bytes()).hexdigest()
if digest != '2c79ed874b7378df6416bde6ac5887d5c92d5fcd709da1ffa166d03271dc42e5':
    raise ValueError("This rig expects the unedited 1.041s full equipment import.")
bpy.ops.wm.open_mainfile(filepath=str(source), use_scripts=False)
ctx = bpy.context
scene = ctx.scene
ctx.preferences.filepaths.save_version = 0
m = next(o for o in scene.objects if o.type == 'MESH')
old = m.parent
mesh = m.data
V = np.array([v.co[:] for v in mesh.vertices])
faces = [tuple(f.vertices) for f in mesh.polygons]
orig = {b.name: b.head_local.copy() for b in old.data.bones}
names = {g.index:g.name for g in m.vertex_groups if g.name in orig}
owner = [next(names[g.group] for g in v.groups if g.group in names and g.weight > 0)
         for v in mesh.vertices]
source_owner = owner.copy()
sides = [('左', '.L', 1), ('右', '.R', -1)]
digits = ['Thumb','Index','Middle','Ring','Little']
fingers = ['親指','人指','中指','薬指','小指']
D = radians
X,Y,Z = (Vector(a) for a in ((1,0,0),(0,1,0),(0,0,1)))
def rot(axis, angle):
    return Matrix.Rotation(D(angle),3,axis)

def read_pose(pattern):
    data = next(source.parent.rglob(pattern)).read_text(encoding='cp932')
    result = {}
    for name, xyz, xyzw in re.findall(r'Bone\d+\{([^\n]+)\n\s*([^;]+);[^\n]*\n\s*([^;]+);',data):
        x,y,z = map(float,xyz.split(','))
        a,b,c,w = map(float,xyzw.split(','))
        result[name.strip()] = (Vector((x,z,y)),Quaternion((w,-a,-c,-b)).normalized().to_matrix())
    return result

equip = read_pose('*武器*.vpd')
stand = read_pose('*BR*.vpd')

# Coincident hard-normal/UV splits are adjacent for ownership only. Never weld them.
links = defaultdict(set)
positions = [tuple(a) for a in V.round(4)]
for tri in faces:
    q = [positions[i] for i in tri]
    for t in q:
        links[t].update(q)

def islands(groups):
    by_pos = defaultdict(list)
    for i,n in enumerate(source_owner):
        if n in groups:
            by_pos[positions[i]].append(i)
    while by_pos:
        stack = [next(iter(by_pos))]
        comp = []
        while stack:
            q = stack.pop()
            if q in by_pos:
                comp.extend(by_pos.pop(q))
                stack.extend(links[q])
        yield comp

def center(indices):
    pts = V[indices]
    return Vector((pts.max(0)+pts.min(0))/2)

hinges = {}
def cover_fit(jp):
    key = mesh.shape_keys.key_blocks[jp+'ひざカバー']
    b = np.array([v.co[:] for v in key.data])
    ids = np.where(np.linalg.norm(b-V,axis=1) > .00001)[0]
    a,b = V[ids], b[ids]
    u,_,vh = np.linalg.svd((b-b.mean(0)).T @ (a-a.mean(0)))
    r = u @ vh
    t = b.mean(0)-r @ a.mean(0)
    axis,angle = Matrix(r.tolist()).to_quaternion().to_axis_angle()
    pivot = np.linalg.lstsq(np.vstack((np.eye(3)-r,[1,0,0])), np.r_[t,a.mean(0)[0]],rcond=None)[0]
    assert len(ids)==170 and np.max(abs(a@r.T+t-b))<.012
    return ids,Vector(pivot),axis,angle

for jp,s,sign in sides:
    for part in islands([jp+'親指１',jp+'親指２',jp+'手首']):
        main = Counter(owner[i] for i in part).most_common(1)[0][0]
        for i in part:
            owner[i] = main
    for g,n in [('ひじ',302),('ひざ',398),('足首',146)]:
        parts = list(islands([jp+g]))
        hinges[jp+g] = center(next(t for t in parts if len(t)==n))
        if g=='足首':
            for part in parts:
                if len(part) not in (146,55):
                    for i in part:
                        owner[i] = 'Sole'+s
    ids,pivot,axis,angle = cover_fit(jp)
    hinges[jp+'Cover'] = pivot,axis,angle
    for i in ids:
        owner[i] = 'CalfCover'+s
assert all(len({owner[i] for i in tri})==1 for tri in faces)
# The import uses empty Toon texture slots. A missing image evaluates magenta in
# Cycles. Keep every real link and use neutral multiplication only for the empty slots.
missing=[]
for mat in mesh.materials:
    tree=mat.node_tree
    for node in tree.nodes:
        if node.type=='TEX_IMAGE' and node.image is None:
            for socket in node.outputs:
                for link in list(socket.links):
                    destination=link.to_socket
                    missing.append((mat.name,node.name,destination.name))
                    tree.links.remove(link)
                    destination.default_value=1.0 if destination.type=='VALUE' else (1,1,1,1)
print('unassigned shader inputs',len(missing))
m.parent = None
bpy.data.objects.remove(old,do_unlink=True)
for o in list(scene.objects):
    if o.type=='EMPTY':
        bpy.data.objects.remove(o,do_unlink=True)
for g in list(m.vertex_groups):
    if g.name in orig:
        m.vertex_groups.remove(g)
m.name = 'RX-93  /  Full equipment   •   さんてん 1.041s'
arm = bpy.data.armatures.new('RX-93  /  Mechanical')
rig = bpy.data.objects.new('RX-93  |  姿态控制',arm)
scene.collection.objects.link(rig)
m.modifiers[0].object = rig
m.modifiers[0].use_deform_preserve_volume = False
m.parent = rig
m.hide_select = False
rig.show_in_front = True
arm.display_type = 'STICK'
arm.show_names = False
arm.show_axes = False
ctx.view_layer.objects.active = rig
rig.select_set(True)
m.select_set(False)
layers = ['01  主控 · 腰胸与头','02  双臂 · FK','03  双腿 · FK','04  手与脚 · IK',
          '05  手指 · 指节','06  肩甲与裙甲','07  背包与喷口','08  浮游炮 · 六组',
          '09  挂点与握持','10  内部联动']
cols = [arm.collections.new(title) for title in layers]
for i in (4,5,6,7,8,9):
    cols[i].is_visible=False

bpy.ops.object.mode_set(mode='EDIT')
eb = arm.edit_bones
attributes = {}
binding = {}
ranges = {}
links_to = []
limbs = []
follow = []
panels = []
grips = {}
def bone(name,head,parent='',layer=9,shape='ring',scale=1,groups=(),direction=Y,axis=Z,
         length=.55,move=False,limits=None,offset=(0,0,0)):
    b=eb.new(name)
    b.head=Vector(head)
    b.tail=b.head+direction.normalized()*length
    b.align_roll(axis)
    if parent:
        b.parent=eb[parent]
    b.use_deform=bool(groups)
    cols[layer].assign(b)
    for g in groups:
        assert g not in binding, g
        binding[g]=name
    attributes[name]=(layer,shape,scale,move,offset)
    if limits:
        ranges[name]=limits
    return name

def base(name, head, parent, matrix):
    return bone(name,head,parent,direction=matrix.col[1],axis=matrix.col[2])

def socket(name,source_name,parent,location,orientation,groups,layer=8,shape='box',size=.54):
    # The visible control sits on the fitted part. The driven helper retains PMD bind space.
    b=base('M.'+name,location,parent,orientation)
    ctrl=bone(name,location,b,layer,shape,size,move=True,
              direction=orientation.col[1],axis=orientation.col[2])
    drive=bone('Bind.'+name,orig[source_name],groups=groups)
    links_to.append((drive,ctrl))
    return ctrl,drive

root=bone('Root',(0,0,0),'',0,'root',5.3,move=True)
pel=bone('Pelvis',orig['下半身'],root,0,'hex',2.86,['下半身'],move=True,
         limits=(22,22,42),offset=(0,0,-1.25))
waist=bone('Waist',orig['上半身'],pel,0,'ring',2.23,limits=(12,9,36),offset=(0,0,.45))
# There is no separate cut across the central breastplate. Both joints move the shell as one.
chest=bone('Chest',(0,-.06,16.60),waist,0,'hex',3.06,['上半身'],limits=(9,7,10),offset=(0,0,1.28))
neck=bone('Neck',orig['首'],chest,0,'ring',.78,['首'],limits=(12,10,20),offset=(0,0,1.02))
bone('Head',orig['頭'],neck,0,'helm',1.64,['頭'],limits=((-26,22),18,60),offset=(0,0,1.18))
pack=bone('Pack',orig['ランドセル'],chest,6,'box',1.35,['ランドセル'],limits=(7,5,5),offset=(0,1,0))
for n,g in [('Rack.Long','(納)バズーカ'),('Rack.Saber','(納)サーベル')]:
    lst=[a for a in set(owner) if a.startswith(g)]
    bone(n,orig[g],pack,8,'plus',.63,lst,move=True)
for jp,s,sign in sides:
    for pos,tag in [('上','High'),('下','Low')]:
        raw=jp+pos+'バーニア'
        bone('Jet.'+tag+s,orig[raw],pack,6,'nozzle',.61,[raw],
             direction=(Vector((sign*1.348,3.354,16.206) if pos=='上' else (sign*1.348,3.130,15.187))-orig[raw]),
             axis=Z,limits=(12,0,12),offset=(0,.75,0))
    shoulder=bone('Shoulder'+s,orig[jp+'肩'],chest,1,'hex',.68,limits=(10,16,22))
    auto=bone('M.Pauldron'+s,orig[jp+'肩'],shoulder)
    bone('Pauldron'+s,orig[jp+'肩'],auto,5,'box',.86,[jp+'肩','バーニア肩'+jp+'1','バーニア肩'+jp+'2'],
         limits=(20,25,18),offset=(sign*2,0,1.44))
    for pos,tag,lim in [('前','Front',(32,7,8)),('後','Rear',(26,8,8)),('横','Side',(10,35,10))]:
        raw=jp+pos+'スカート'
        joint='Skirt.'+tag+s
        sub=bone('M.'+joint,orig[raw],pel)
        bone(joint,orig[raw],sub,5,'box',.58,[raw],limits=lim,
             offset=(0,{'前':-.36,'後':.39,'横':0}[pos],-1.65))
    for tag,g1,g2,g3,n1,n2,n3,parent,layer,limit in [
        ('Arm','腕','ひじ','手首','UpperArm','Elbow','Wrist',shoulder,1,118),
        ('Leg','足','ひざ','足首','Hip','Knee','Ankle',pel,2,104)]:
        isarm=tag=='Arm'
        a=orig[jp+g1]
        b=hinges[jp+g2]
        c=orig[jp+g3] if isarm else hinges[jp+g3]
        axis=-sign*Z if isarm else X
        u,v=(b-a).length,(c-b).length
        extra=[jp+'腕捩'] if isarm else []
        top=bone(n1+s,a,parent,layer,'band',1.04 if isarm else 1.13,[jp+g1]+extra,
                 b-a,axis,u,limits=(147,105,128) if isarm else (57,50,(-100,44)),offset=(0,u*.55,0))
        mid=bone(n2+s,b,top,layer,'hinge',1.05 if isarm else 1.28,[jp+g2],
                 c-b,axis,v,limits=(0,0,(0,limit)))
        tip=bone(n3+s,c,mid,layer,'ball',.74 if isarm else 1.19,[jp+g3],
                 limits=(42,48,50) if isarm else ((-46,38),27,42))
        target=bone('IK.'+tag+s,c,root,3,'box' if isarm else 'foot',1.0,move=True)
        pole=bone('Pole.'+tag+s,b+(Y*4 if isarm else -Y*6),root,3,'diamond',.66,move=True,
                  limits=(0,0,0))
        frame=bone('M.Plane.'+tag+s,a,parent)
        arc=bone('M.Arc.'+tag+s,a,frame)
        rod=bone('M.Rod.'+tag+s,a,frame)
        limbs.append((top,mid,tip,target,pole,frame,arc,rod,u,v,limit))
        read=bone('M.Read.'+tag+s,a,parent)
        follow.append((read,mid))
        if isarm:
            panels.append((auto,1,read,'LOC_Z',f'{-sign}*min(0.51,max(0,d-0.05)*0.31)'))
        else:
            panels.extend([
                ('M.Skirt.Front'+s,0,read,'LOC_Y','-min(1.42, max(0,0.11-d)*0.324)'),
                ('M.Skirt.Rear'+s,0,read,'LOC_Y','min(0.78,max(0,d-0.105)*0.28)'),
                ('M.Skirt.Side'+s,1,read,'LOC_X',f'{-sign}*min(0.95,max(0,{sign}*d)*0.33)')])
    bone('Sole'+s,(sign*1.325,1.061,1.163),'Ankle'+s,2,'ring',1.48,['Sole'+s],
         limits=((-8,12),0,0),offset=(0,-1.78,-.91))
    pivot,axis,angle=hinges[jp+'Cover']
    auto=bone('M.Cover'+s,pivot,'Knee'+s,direction=Y,axis=axis)
    bone('CalfCover'+s,pivot,auto,5,'box',.67,['CalfCover'+s],direction=Y,axis=axis,
         limits=(0,0,(-15,15)),offset=(-2.05,1,0))
    panels.append((auto,2,'Knee'+s,'ROT_Z',f'min({angle:.8f},max(0,d-0.28)*0.156)'))
    for f,(digit,raw) in enumerate(zip(digits,fingers)):
        prev='Wrist'+s
        for i,num in enumerate('１２' if f==0 else '１２３'):
            g=jp+raw+num
            lim=(68,60,55) if f==0 else (0,(-6,108) if sign==1 else (-108,6),0)
            if f==1 and i==0:
                lim=(10,lim[1],20)
            prev=bone(digit+str(i+1)+s,orig[g],prev,4,'ball',.144,[g],limits=lim)
    shift,orient=equip['ライフル']
    contact=orig['ライフル']+shift+Vector((-.022,-.122,-.10))
    contact.x*= -sign
    if sign==1:
        mirror=Matrix.Diagonal((-1,1,1))
        orient=mirror@orient@mirror
    grips[s]=bone('Grip'+s,contact,'Wrist'+s,8,'plus',.52,move=True,limits=(50,50,50))
    if sign==-1:
        socket('Rifle','ライフル',grips[s],contact,orient,['ライフル'])
        for name,g in [('Sidearm','バズーカ'),('Saber','サーベル'),('Reserve','予備サーベル')]:
            shift,orient=equip[g]
            socket(name,g,grips[s],orig[g]+shift,orient,[n for n in set(owner) if n.startswith(g)],size=.28)
    else:
        shift,orient=stand['シールド']
        pivot=Vector((7.45,0,19.55))
        tilt=rot('Z',10)@rot('Y',15)
        mount=pivot+Vector((.55,0,.24))+tilt@(orig['シールド']+shift-pivot)
        socket('Shield','シールド','Elbow.L',mount,tilt@orient,
               [n for n in set(owner) if n.startswith('シールド')],size=.94)

bone('ForearmCase.L',orig['左ひじオプション'],'Elbow.L',5,'box',.44,['左ひじオプション'],limits=(0,0,(-22,0)))
bone('Rack.Reserve.L',orig['左ひじサーベル'],'ForearmCase.L',8,'plus',.35,['左ひじサーベル'],move=True)

for i in range(6):
    raw=('右左'[i%2]+'FF'+'１２３'[i//2])
    shift,orient=equip[raw]
    name=f'Fin.{i+1:02}'
    position=orig[raw]+shift
    slot=[0,3,1,4,2,5][i]
    position.x=[1.75,3.51,5.21,6.91,8.53,10.04][slot]
    position.y+=.28
    orient=rot('X',5)@rot('Y',-1-2.1*slot)@rot('Z',180)
    ctrl,driven=socket(name,raw,pack,position,orient,[raw],7,'box',.8)
    for g,tag in [('上翼','A'),('下翼','B')]:
        limits=((-100,0),0,0) if g=='上翼' else ((0,100),0,0)
        bone(name+'.'+tag,orig[raw+g],driven,7,'hinge',.52,[raw+g],limits=limits)
bpy.ops.object.mode_set(mode='OBJECT')
pb=rig.pose.bones
assert not set(owner)-binding.keys(),set(owner)-binding.keys()
by_bone=defaultdict(list)
for i,n in enumerate(owner):
    by_bone[binding[n]].append(i)
for name,indices in by_bone.items():
    m.vertex_groups.new(name=name).add(indices,1,'REPLACE')


# Unlinked mesh widgets show only in Pose mode. They are not part of the RX-93.
def widget(tag):
    points,edges=[],[]
    def path(pts,loop=False):
        start=len(points)
        points.extend(pts)
        edges.extend((k,k+1) for k in range(start,len(points)-1))
        if loop:
            edges.append((len(points)-1,start))
    def ring(axis=2,r=1,z=0,n=40):
        pts=[]
        for i in range(n):
            t=2*pi*i/n
            pt=[r*cos(t),r*sin(t)]
            pt.insert(axis,z)
            pts.append(pt)
        path(pts,True)
    if tag in ('root','ring','helm','hex'):
        ring(n=8 if tag=='hex' else 56)
        if tag in ('root','helm'):
            path([(-.21,-.96,0),(0,-1.27,0),(.21,-.96,0)])
        if tag=='root':
            ring(r=.96,n=56)
            for i in range(4):
                path([rot('Z',90*i)@Vector((x,y,0)) for x,y in [(-.065,1),(-.065,1.10),(.065,1.10),(.065,1)]])
    elif tag in ('band','nozzle'):
        ring(1)
        ring(1,.94,.135)
    elif tag in ('hinge','ball'):
        ring(2)
        if tag=='ball':
            ring(0)
            ring(1)
        else:
            path([(-1.13,0,0),(-.85,0,0)])
            path([(.85,0,0),(1.13,0,0)])
    elif tag=='foot':
        p=[(-1.35,2.14),(-1.78,1.41),(-1.78,-2),(-1.34,-4.82),(1.34,-4.82),
           (1.78,-2),(1.78,1.41),(1.35,2.14)]
        path([(x,y,-2.45) for x,y in p],True)
        path([(-.42,-4.82,-2.45),(0,-5.41,-2.45),(.42,-4.82,-2.45)])
    elif tag=='plus':
        for a in (X,Y,Z):
            path([-a,a])
        ring(r=.65,n=8)
    elif tag=='diamond':
        for i in range(3):
            ring(i,n=4)
    else:
        p=[(-.87,-.91),(.87,-.91),(.87,.91),(-.87,.91)]
        for z in (-.79,.79):
            path([(x,y,z) for x,y in p],True)
        for x,y in p:
            path([(x,y,-.79),(x,y,.79)])
    data=bpy.data.meshes.new('WGT.'+tag)
    data.from_pydata(points,edges,[])
    return bpy.data.objects.new(data.name,data)
widgets={}
def constraint(name,kind,other=None,space='POSE'):
    k=pb[name].constraints.new(kind)
    if other:
        k.target=rig
        k.subtarget=other
        k.target_space=space
    k.owner_space=space
    return k
def driver(ob,prop,expr,kind,name,key,index=None):
    d=(ob.driver_add(prop) if index is None else ob.driver_add(prop,index)).driver
    var=d.variables.new()
    var.name='d'
    var.type=kind
    t=var.targets[0]
    t.id=rig
    if kind=='LOC_DIFF':
        t.bone_target=name
        var.targets[1].id=rig
        var.targets[1].bone_target=key
    if kind=='SINGLE_PROP':
        t.data_path=pb[name].path_from_id()+'["'+key+'"]'
    if kind=='TRANSFORMS':
        t.bone_target=name
        t.transform_type=key
        t.transform_space='LOCAL_SPACE'
        t.rotation_mode='XYZ'
    d.expression=expr

for name,(layer,tag,size,move,offset) in attributes.items():
    p=pb[name]
    p.rotation_mode='XYZ'
    p.lock_location=(not move,)*3
    p.lock_scale=(True,)*3
    if layer==9:
        continue
    if tag not in widgets:
        widgets[tag]=widget(tag)
    p.custom_shape=widgets[tag]
    p.use_custom_shape_bone_size=False
    p.custom_shape_scale_xyz=(size,)*3
    p.custom_shape_translation=offset
    col=p.bone.color
    col.palette='CUSTOM'
    col.custom.normal=(.98,.71,.17) if layer==0 else ((.16,1,.54) if layer==3 else (
        (.14,.73,1) if name.endswith('.L') else ((1,.32,.17) if name.endswith('.R') else (.77,.49,1))))
    col.custom.select=(1,.91,.38)
    col.custom.active=(1,1,1)
    p.bone.show_wire=True
for n,target in links_to:
    # Near-180° mount orientations can carry minute scale errors through Copy Transforms.
    constraint(n,'COPY_LOCATION',target)
    constraint(n,'COPY_ROTATION',target)
for name,other in follow:
    constraint(name,'COPY_LOCATION',other)
for name,index,other,key,expr in panels:
    driver(pb[name],'rotation_euler',expr,'TRANSFORMS',other,key,index)

# A two-link planar solution. The distance is clamped at both limits, without bone scaling.
# Y aims at the effector, X faces the pole. Both hinge axes are local Z.
for top,mid,tip,target,pole,frame,arc,rod,u,v,limit in limbs:
    constraint(frame,'DAMPED_TRACK',target).track_axis='TRACK_Y'
    lk=constraint(frame,'LOCKED_TRACK',pole)
    lk.lock_axis='LOCK_Y'
    lk.track_axis='TRACK_X'
    minimum=sqrt(u*u+v*v+2*u*v*cos(D(limit)))
    dist=f'max({minimum:.9f},min(d,{u+v:.9f}))'
    for n,first,second,sign in [(arc,u,v,-1),(rod,v,u,1)]:
        expr=f'{sign}*acos(max(-1,min(1,({first**2-second**2:.10f}+{dist}**2)/({2*first:.10f}*{dist}))))'
        driver(pb[n],'rotation_euler',expr,'LOC_DIFF',frame,target,2)
    p=pb[target]
    p['IK']=1 if 'Leg' in target else 0
    p.id_properties_ui('IK').update(min=0,max=1,description='0 逐节旋转 FK   /   1 拖动目标与弯曲方向 IK')
    for n,src in [(top,arc),(mid,rod),(tip,target)]:
        k=constraint(n,'COPY_ROTATION',src)
        k.name='IK   /   '+target
        driver(k,'influence','d','SINGLE_PROP',target,'IK')
    # In FK the knee/elbow cannot twist sideways. The IK plane already enforces this.
    pb[mid].lock_rotation=(True,True,False)
for n,values in ranges.items():
    k=constraint(n,'LIMIT_ROTATION',space='LOCAL')
    k.name='行程  /  degrees'
    k.use_transform_limit=True
    k.euler_order='XYZ'
    for i,(axis,val) in enumerate(zip('xyz',values)):
        lo,hi=val if isinstance(val,tuple) else (-val,val)
        setattr(k,'use_limit_'+axis,True)
        setattr(k,'min_'+axis,D(lo))
        setattr(k,'max_'+axis,D(hi))
        pb[n].lock_rotation[i]=lo==hi
    if n.startswith(('Elbow','Knee','UpperArm','Hip')):
        driver(k,'influence','1-d','SINGLE_PROP','IK.'+('Arm' if n.startswith(('Elbow','UpperArm')) else 'Leg')+n[-2:],'IK')
ctx.view_layer.update()
print('rig',len(pb),'deforming',len(by_bone),'curves',len(rig.animation_data.drivers))


poses=['自然站立','下蹲','举枪','单腿抬起','躯干转动','宇宙飞行']
def turn(n,x=0,y=0,z=0):
    pb[n].rotation_euler=(D(x),D(y),D(z))

def as_world(n,mat):
    basis=pb[n].bone.matrix_local.to_3x3()
    pb[n].rotation_euler=(basis.inverted()@mat@basis).to_euler('XYZ')

def at(n,world):
    p=pb[n]
    p.location=p.bone.matrix_local.to_3x3().inverted()@(Vector(world)-p.bone.head_local)

def refresh():
    rig.update_tag()
    ctx.view_layer.update()

def pose(index):
    for n in attributes:
        if attributes[n][0]!=9:
            pb[n].matrix_basis=Matrix.Identity(4)
    for jp,s,sign in sides:
        pb['IK.Arm'+s]['IK']=0
        pb['IK.Leg'+s]['IK']=1
        for f,(en,raw) in enumerate(zip(digits,fingers)):
            for j,num in enumerate('１２' if f==0 else '１２３'):
                n=en+str(j+1)+s
                rotation=stand[jp+raw+num][1]
                if sign==1:
                    rotation=Quaternion().slerp(rotation.to_quaternion(),.65).to_matrix()
                as_world(n,rotation)
    # Fit each phalanx to the actual handle and guard surfaces.
    turn('Thumb1.L',34,28,-15)
    turn('Thumb2.L',-13,-8,4)
    turn('Thumb1.R',47,-24,39)
    turn('Thumb2.R',-15,6,-7)
    turn('Index1.R',4,-8,11)
    turn('Index2.R',0,-22)
    turn('Index3.R',0,-58)
    for name,angles in [('Middle',(16,79,84)),('Ring',(52,55,76)),('Little',(44,53,84))]:
        for i,angle in enumerate(angles):
            turn(name+str(i+1)+'.R',0,-angle)
    body=[(0,0,-.15),(0,1.52,-2.46),(0,.43,-.62),(-1.66,.29,-.52),
          (0,.25,-.52),(0,0,0)][index]
    pb['Pelvis'].location=body
    turn('Waist',*[(0,0,0),(11,0,0),(3,0,13),(3,-5,6),(1,1,27),(8,0,-9)][index])
    turn('Chest',*[(0,0,0),(6,0,0),(2,0,4),(2,-3,1),(0,-2,6),(4,1,-5)][index])
    turn('Head',*[(-3,0,-4),(-14,0,0),(-5,0,-16),(-4,0,-7),(-4,0,22),(-22,0,10)][index])
    if index==3:
        turn('Skirt.Front.L',-16)
        turn('Skirt.Side.L',0,-8)
        turn('Skirt.Side.R',0,11)
    if index==5:
        turn('Root',39,-12,16)
        pb['Root'].location=(0,6,4)
        turn('Neck',-9)
    for jp,s,sx in sides:
        left=sx==1
        a,b,k=[(7,79,19),(17,64,36),(7,68,33) if left else (67,82,31),
               (-7,64,24) if left else (12,68,26),
               (1,73,22) if left else (13,77,29),
               (-14,57,22) if left else (83,73,44)][index]
        turn('Shoulder'+s,0,0,(-sx*6 if index==2 else 0))
        as_world('UpperArm'+s,rot('X',-a)@rot('Y',sx*b))
        turn('Elbow'+s,0,0,k)
        if index==2 and not left:
            turn('Wrist.R',0,0,-4)
        if index==5:
            turn('Jet.High'+s,8,0,sx*5)
            turn('Jet.Low'+s,6,0,sx*5)
        foot='IK.Leg'+s
        x,y,yaw=[(2.29,.29,8),(2.89,.58,16),(2.67,1.5 if left else -1,12),
                 (1.49,-2.2,8) if left else (1.85,.35,6),(2.6,1.0 if left else -.8,14),
                 (2.5,2,10)][index]
        z=hinges[jp+'足首'].z+.0113
        if index==3 and left:
            z+=3.71
        at(foot,(sx*x,y,z))
        turn(foot,12 if index==3 and left else 0,0,sx*yaw)
        at('Pole.Leg'+s,(sx*(5 if index==1 else 3.52),-7,9.35))
        if index==5:
            pb[foot]['IK']=0
            as_world('Hip'+s,rot('Y',-sx*(14 if left else 9))@rot('X',-34 if left else 8))
            turn('Knee'+s,0,0,72 if left else 25)
            turn('Ankle'+s,-24 if left else -18)
    refresh()
    # Pre-position each inactive IK control at the current FK pose before switching.
    root_inv=pb[root].matrix.inverted()
    for top,mid,tip,target,pole,*_ in limbs:
        if pb[target]['IK']:
            continue
        a,b,c=[root_inv@pb[n].head for n in (top,mid,tip)]
        along=(c-a).normalized()
        direction=((b-a)-along*(b-a).dot(along)).normalized()
        at(target,c)
        at(pole,b+direction*4.4)
        pb[target].rotation_euler=(root_inv@pb[tip].matrix).to_euler('XYZ')
        if (target=='IK.Arm.R' and index in (2,5)) or (target=='IK.Arm.L' and index==1):
            pb[target]['IK']=1
    refresh()
    if index==5:
        pb['Fin.06'].location=(-3,-2,1)
        turn('Fin.06.A',-29)
        turn('Fin.06.B',29)
    refresh()


def snapshots():
    scene.frame_start,scene.frame_end=1,6
    scene.render.fps=1
    scene.use_preview_range=False
    scene.timeline_markers.clear()
    rig.animation_data_create()
    rig.animation_data.action=bpy.data.actions.new('RX-93  |  01–06   定格检查')
    for i,label in enumerate(poses):
        scene.timeline_markers.new(str(i+1)+' · '+label,frame=i+1)
        pose(i)
        for n,(layer,tag,size,move,offset) in attributes.items():
            if layer==9:
                continue
            if move:
                pb[n].keyframe_insert('location',frame=i+1,group=n)
            if not n.startswith('Pole.'):
                pb[n].keyframe_insert('rotation_euler',frame=i+1,group=n)
            if n.startswith('IK.'):
                pb[n].keyframe_insert('["IK"]',frame=i+1,group=n)
    action=rig.animation_data.action
    action.use_fake_user=True
    for bag in action.layers[0].strips[0].channelbags:
        for curve in bag.fcurves:
            for key in curve.keyframe_points:
                key.interpolation='CONSTANT'
    scene.frame_set(1)
    refresh()
snapshots()
def studio():
    stage=bpy.data.collections.new('Studio  /  F12')
    scene.collection.children.link(stage)
    def add(data,position):
        item=bpy.data.objects.new(data.name,data)
        stage.objects.link(item)
        item.location=position
        item.hide_set(True)
        return item
    for i,(loc,energy,size,color) in enumerate([
        ((-16,-21,32),9400,14,(1,.94,.88)),((17,-12,24),6400,13,(.71,.82,1)),
        ((4,16,30),12500,10,(.70,.85,1)),((-14,10,12),4900,9,(.64,.78,1)),
        ((0,-13,6),1100,10,(.93,.96,1))]):
        lamp=bpy.data.lights.new(f'Softbox {i+1}','AREA')
        lamp.shape='DISK'
        lamp.energy=energy
        lamp.size=size
        lamp.color=color
        add(lamp,loc).rotation_euler=(Vector((0,0,13))-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    scene.render.engine='CYCLES'
    scene.cycles.samples=12
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.cycles.transparent_max_bounces=12
    scene.world=bpy.data.worlds.new('Studio slate')
    bg=scene.world.node_tree.nodes.get('Background')
    bg.inputs[0].default_value=(.041,.060,.094,1)
    bg.inputs[1].default_value=.76
    scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    scene.render.resolution_percentage=100
    scene.render.resolution_x=scene.render.resolution_y=1440
    scene.render.filepath='//renders/'
    for i,view in enumerate([(-23,-60,9),(48,-40,9),(-54,-36,9),(-36,-52,10),(8,-55,6),(-45,-32,1)]):
        scene.frame_set(i+1)
        obj=m.evaluated_get(ctx.evaluated_depsgraph_get())
        verts=np.array([v.co[:] for v in obj.data.vertices])
        rot=(-Vector(view)).to_track_quat('-Z','Y')
        pts=verts @ np.array(rot.to_matrix())
        center=Vector((pts.max(0)+pts.min(0))/2)
        camera=bpy.data.cameras.new(f'0{i+1}  /  {poses[i]}')
        camera.type='ORTHO'
        camera.ortho_scale=float(np.ptp(pts[:,:2],axis=0).max())*1.13
        cam=add(camera,rot@(center+Z*62))
        cam.rotation_euler=rot.to_euler()
        marker=next(mark for mark in scene.timeline_markers if mark.frame==i+1)
        marker.camera=cam
        if i==0:
            scene.camera=cam
    scene.frame_set(1)
    refresh()
studio()
guide = """# RX-93 机械绑定与六个定格

模型作者为さんてん，使用项目原有的 RX-93 νガンダム 1.041s 全装备版。工程和渲染图保留在本机。作者说明见同目录的原文。仅限免费、非营利用途。

## 在 Blender 里试摆

打开 RX-93.blend，当前已经选中骨架，处在姿态模式。使用左右方向键切换六个定格。依次为自然站立、下蹲、举枪、左腿抬起、躯干转动和宇宙飞行。切换帧会重读预设。想保留自己的摆姿，先另存副本，改好后按 I 插入关键帧。预设彼此独立，未制作动作过渡。按小键盘 0 查看该姿态的相机，F12 渲染。要临时隐藏所有彩色控制线，使用视口标题栏的“显示叠加层”开关。

- 金色大圈控制整机。选 Root 移动全机和全部目标。选 Pelvis 按 G 移动骨盆。站立时向下移动骨盆，两脚保持落地。Waist、Chest、Neck、Head 分别控制腰、胸、颈和头，按 R 旋转。
- 拖动末端让四肢跟随，就是 IK。逐节转动上臂、肘、手腕或大腿、膝、脚踝，就是 FK。每条肢体分别设置。选绿色手框 IK.Arm 或绿色脚底外框 IK.Leg，按 N，打开“项目”里的自定义属性 IK。1 为拖动，0 为逐节转动。名称末尾 L 和 R 按机体自身的左右区分。
- IK 模式用 G 拖框，用 R 转手脚。绿色菱形 Pole 控制肘膝朝哪边弯。避免让菱形落在肢体伸展直线上。目标超出可达范围时，骨骼停在限位，控制框可以继续移动。站姿的双臂默认用 FK，双腿用 IK。第 3 帧的右臂已切入 IK。预设已配好另一种模式的初始位置。自己改姿势后，切换前需手动对齐两组控制，工程没有自动对齐插件。
- FK 模式选橙色或蓝色的关节圈。肘膝的屈伸沿各自局部 Z 轴。默认使用局部坐标。脚底 Sole 是脚掌整体的额外小角度俯仰控制。双脚着地时保持其角度为零。
- 在右侧骨架数据属性的“骨骼集合”里点眼睛显示第 05 至 09 组。05 为双手指节，拇指两节，其余各三节。06 为肩甲、前后侧裙甲、小腿后盖和左前臂盖。它们的手动转角叠加在自动联动之上。07 为背包及四个喷口。08 为六个浮游炮，分别可移动和转动，A、B 为两片独立折翼。09 为左右握持、装备和收纳挂点。第 10 组是内部计算用骨，平时保持隐藏。
- 右手 Grip.R 带动手持装备，Rifle 可以相对握点微调。左臂 Shield 随前臂。Grip.L 是空握点。Rack 开头的是收纳位置。原模型用形态键控制部分备用装备、特效与收纳显示，默认沿用源件。小腿后盖已经由骨骼带动，请让原来的两个“ひざカバー”形态键保持零值，以免重复变形。

## 结构与边界

保留原网格、法线、UV、原材质、原贴图和形态键。导入文件中无图片的卡通明暗节点会在 Cycles 里把白甲渲成紫色。本工程仅断开这些空节点的输入贡献，使用中性白色。原有有效纹理连接全部保留。

用源骨点和网格圆环中心校准肘、膝和踝。通过作者小腿盖的开合形态拟合两侧铰轴，最大开角约 15°。肘膝用单轴屈伸，双臂约 118°、双腿约 104°。这些数值为该模型试摆所用的工程限位，不能当成原厂规格。肩、髋在逐节旋转模式有限位，拖动模式以目标、弯曲平面和可达距离为准。没有全机碰撞自动避让。

原件腰腹和胸部有连续外壳。腰与胸提供上下两个转动中心，共同带动整块上身。没有切开外壳或新造内构。脚掌连成一件，保留整块底板。肩部的部分日文喷口骨只带特效片，跟随肩甲。可单独转动的是背包上有实物网格的四个喷口。

六个预设检查了固定范围内的接触，关节套接、收纳卡座、腰部和相邻甲片仍有相交面。手指用刚性贴近握把，未模拟握力。极限角度、自定义组合与动态连续运动仍需按目标动作检查。这里交付 Blender 源工程，没有覆盖游戏里的模型或飞行控制。"""
bpy.data.texts.new('00  操作说明.md').write(guide)
(out/'操作说明.md').write_text(guide,encoding='utf-8')
terms=next(source.parent.rglob('read me v2.txt')).read_bytes().decode('cp932')
(out/'作者说明.txt').write_text(terms,encoding='utf-8')
bpy.data.texts.new('Source  /  さんてん.txt').write(terms)
rig['作者 / Source']='さんてん  RX-93 νガンダム 1.041s'
rig['查看姿态']='时间线  1 站立   2 下蹲   3 举枪   4 抬腿   5 回身   6 飞行'
rig['四肢']='选绿色手脚框，在 N 面板的自定义属性中选择 IK。0 为逐节转，1 为拖动目标。'
rig['精细控制']='骨架数据属性 → 骨骼集合，可打开手指、装甲、背包、浮游炮和握持。'
bpy.ops.object.mode_set(mode='POSE')
bpy.ops.pose.select_all(action='DESELECT')
arm.bones.active=arm.bones['Pelvis']
pb['Pelvis'].select=True
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.region_3d.view_location=(1,0,16.0)
            space.region_3d.view_distance=45
            space.region_3d.view_rotation=Vector((.35,1,-.12)).to_track_quat('-Z','Y')
            space.region_3d.view_perspective='ORTHO'
            space.overlay.show_relationship_lines=False
            space.overlay.show_floor=False
            space.overlay.show_axis_x=False
            space.overlay.show_axis_y=False
            space.overlay.show_cursor=False
            space.shading.type='MATERIAL'
            space.shading.color_type='MATERIAL'
            space.shading.show_cavity=True
            space.shading.cavity_type='WORLD'
        elif area.type=='DOPESHEET_EDITOR' and area.spaces.active.mode=='TIMELINE' and screen==ctx.screen:
            region=next(reg for reg in area.regions if reg.type=='WINDOW')
            with ctx.temp_override(area=area,region=region):
                # Frame only the six stops, with enough room to click the outer keys.
                curves=rig.animation_data.action.layers[0].strips[0].channelbags[0].fcurves
                curve=next(f for f in curves if 'Pelvis' in f.data_path)
                for f in (0,7):
                    curve.keyframe_points.insert(f,0)
                bpy.ops.action.view_all()
                for idx in (-1,0):
                    curve.keyframe_points.remove(curve.keyframe_points[idx])
        elif area.type=='PROPERTIES':
            area.spaces.active.context='DATA'
scene.tool_settings.transform_pivot_point='INDIVIDUAL_ORIGINS'
scene.transform_orientation_slots[0].type='LOCAL'
scene.tool_settings.use_keyframe_insert_auto=False
bpy.ops.wm.save_as_mainfile(filepath=str(out/'RX-93.blend'),compress=True)
