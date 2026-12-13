"""Reopen the blend and verify evaluated geometry, pose controls and selected contact pairs.
Run with blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P
tests/verify_rx93_mechanical_rig.py -- imported.blend RX-93.blend
"""
from collections import defaultdict
from hashlib import sha256
from itertools import combinations
from math import degrees, radians
from pathlib import Path
import json
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

src, dst = [Path(x).resolve() for x in sys.argv[sys.argv.index('--')+1:]]
ctx = bpy.context

def fingerprint(items,field,components,dtype=np.float32):
    data = np.empty(len(items)*components,dtype=dtype)
    items.foreach_get(field,data)
    return sha256(data.tobytes()).hexdigest()

def get_source(path):
    bpy.ops.wm.open_mainfile(filepath=str(path),use_scripts=False)
    ob, = [o for o in ctx.scene.objects if o.type=='MESH']
    data = ob.data
    maps = {i.name:sha256(i.packed_file.data).hexdigest() for i in bpy.data.images if i.packed_file}
    materials = []
    for mat in data.materials:
        tree = mat.node_tree
        links = [(l.from_node.name,l.from_socket.name,l.to_node.name,l.to_socket.name) for l in tree.links
                 if not (l.from_node.type=='TEX_IMAGE' and l.from_node.image is None)]
        textures = [(n.name,n.image.name) for n in tree.nodes if n.type=='TEX_IMAGE' and n.image]
        materials.append([mat.name, list(mat.diffuse_color), sorted(links),textures])
    return dict(vertices=fingerprint(data.vertices,'co',3),loops=fingerprint(data.loops,'vertex_index',1,np.int32),
                normals=fingerprint(data.corner_normals,'vector',3),faces=fingerprint(data.polygons,'material_index',1,np.int32),
                uv=[fingerprint(layer.data,'uv',2) for layer in data.uv_layers],
                shapes={k.name:fingerprint(k.data,'co',3) for k in data.shape_keys.key_blocks},
                images=maps,materials=materials)

source=get_source(src)
result=get_source(dst)
for key in source:
    assert source[key]==result[key],key
scene=ctx.scene
m=next(o for o in scene.objects if o.type=='MESH')
r=m.parent
p=r.pose.bones
assert r.mode=='POSE' and ctx.view_layer.objects.active==r
assert all(im.size[0]>0 for im in bpy.data.images if im.packed_file)
assert len(result['images'])==17
assert len(scene.timeline_markers)==6
assert all(pose.custom_shape for pose in p if not pose.name.startswith(('Bind.','M.')))
groups={g.index:g.name for g in m.vertex_groups if g.name in p}
owner=[]
for v in m.data.vertices:
    (g,)=[g for g in v.groups if g.group in groups and g.weight>0]
    assert g.weight==1 and p[groups[g.group]].bone.use_deform
    owner.append(groups[g.group])
parts=defaultdict(list)
for face in m.data.polygons:
    n,={owner[i] for i in face.vertices}
    if face.material_index not in (9,10,11,12):
        if n.startswith('Fin.'):
            n='Bind.'+n[:-2]
        parts[n].append(tuple(face.vertices))

def positions(evaluated=True):
    ob=m.evaluated_get(ctx.evaluated_depsgraph_get()) if evaluated else m
    arr=np.empty(len(ob.data.vertices)*3,np.float32)
    ob.data.vertices.foreach_get('co',arr)
    return arr.astype(float).reshape(-1,3)

edges=np.array([e.vertices[:] for e in m.data.edges])
def lengths(pts):
    return np.linalg.norm(pts[edges[:,0]]-pts[edges[:,1]],axis=1)
before=lengths(positions(False))
assert len(before)>0
def refresh():
    r.update_tag()
    ctx.view_layer.update()
    assert all(d.driver.is_valid for d in r.animation_data.drivers)

def check_edge_error(verts):
    err=float(np.max(abs(before-lengths(verts))))
    assert err<.00003,err
    return err

def surface(verts,triangles):
    ids=list({i for t in triangles for i in t})
    local=dict(zip(ids,range(len(ids))))
    return BVHTree.FromPolygons(verts[ids].tolist(),[[local[i] for i in t] for t in triangles],all_triangles=True)

def contact(verts):
    tree={k:surface(verts,g) for k,g in parts.items()}
    fins=sorted(n for n in tree if n.startswith('Bind.Fin.'))
    assert len(fins)==6
    fingers=('Thumb','Index','Middle','Ring','Little')
    hand=[n for n in tree if n.endswith('.R') and n.startswith(fingers+('Wrist',))]
    assert len(hand)==15
    pairs={'right_hand_prop':[(n,'Bind.Rifle') for n in hand],
           'between_fins':list(combinations(fins,2)),
           'shield_shoulders_fins':[(n,'Bind.Shield') for n in fins+['Pauldron.R','Pauldron.L']],
           'skirt_legs':[(a,b) for a in tree if a.startswith('Skirt.') for b in tree if b.startswith(('Hip.','Knee.'))],
           'thumb_other_digits':[(a,b) for a in tree if a.startswith('Thumb') for b in tree
                                 if b.startswith(fingers[1:]) and b[-2:]==a[-2:]]}
    counts={label:sum(len(tree[a].overlap(tree[b])) for a,b in checks) for label,checks in pairs.items()}
    assert not any(counts.values()),counts
    prop=tree['Bind.Rifle']
    distances={k:min(prop.find_nearest(tuple(verts[i]))[3] for n in hand if n.startswith(k)
                     for tri in parts[n] for i in tri) for k in fingers+('Wrist',)}
    assert max(distances.values())<.025,distances
    return counts,distances

def angle(a,b):
    return degrees(p[a].vector.angle(p[b].vector))

chains=[]
for side in ('.L','.R'):
    chains.extend([('UpperArm'+side,'Elbow'+side,'Wrist'+side,'IK.Arm'+side,118),
                   ('Hip'+side,'Knee'+side,'Ankle'+side,'IK.Leg'+side,104)])
report=dict(blender=bpy.app.version_string,source_sha256=sha256(src.read_bytes()).hexdigest(),
            file_sha256=sha256(dst.read_bytes()).hexdigest(),preservation=list(result),
            vertices=len(owner),triangles=len(m.data.polygons),edges=len(edges),deforming_bones=len(set(owner)),
            bones=len(p),materials=len(result['materials']),images=len(result['images']),shapes=len(result['shapes']),
            drivers=len(r.animation_data.drivers),poses=[],motion={},procedural={})
for i in range(1,7):
    scene.frame_set(i)
    refresh()
    assert scene.camera.name.startswith(f'0{i}'),scene.camera.name
    verts=positions()
    err=check_edge_error(verts)
    contacts,gaps=contact(verts)
    feet={s:float(verts[np.array(owner)=='Sole.'+s,2].min()) for s in 'LR'}
    if i<=5:
        assert abs(feet['R'])<.003 and (abs(feet['L'])<.003 if i!=4 else feet['L']>2.5),feet
    ends={tip:(p[tip].head-p[ik].head).length for _,_,tip,ik,_ in chains}
    assert max(ends.values())<.0001,ends
    angles={joint:angle(upper,joint) for upper,joint,*_ in chains}
    if i==2:
        assert min(angles['Knee.'+k] for k in 'LR')>70
    if i==3:
        assert abs(p['Rifle'].matrix.to_3x3().col[1].z)<.04 and p['Wrist.R'].head.z>17
    if i==5:
        assert degrees(p['Chest'].matrix.to_quaternion().rotation_difference(p['Pelvis'].matrix.to_quaternion()).angle)>30
    if i==6:
        assert abs(degrees(p['Root'].rotation_euler.x))>35
    print(i,'edge error',err,'sole height',feet,'ends',max(ends.values()))
    report['poses'].append(dict(frame=i,name=scene.camera.name,edge_length_max_change=err,sole_min_z=feet,
                                joint_degrees=angles,triangles_intersecting=contacts,nearest_hand_vertex_to_prop=gaps,
                                end_to_target=ends))

# Check the controls by editing the reopened rig, without saving those test poses.
for upper,joint,tip,target,maximum in chains:
    scene.frame_set(1)
    p[target]['IK']=1
    refresh()
    orig=p[tip].head.copy()
    assert (orig-p[target].head).length<.0001
    p[target].location+=Vector((0,-.35,.62))
    refresh()
    residual=(p[target].head-p[tip].head).length
    assert residual<.0001 and (orig-p[tip].head).length>.6,(tip,residual)
    pole=target.replace('IK.','Pole.')
    old=p[joint].head.copy()
    p[pole].location.x+=1.45
    refresh()
    delta=(old-p[joint].head).length
    assert delta>.01 and (p[target].head-p[tip].head).length<.0001,(tip,delta)
    p[target].location.z+=35
    refresh()
    length=p[upper].bone.length+p[joint].bone.length
    assert abs((p[tip].head-p[upper].head).length-length)<.001
    far_err=check_edge_error(positions())
    p[target]['IK']=0
    p[joint].rotation_euler.z=radians(155)
    refresh()
    stop=angle(upper,joint)
    assert abs(stop-maximum)<.6,(tip,stop)
    p[joint].rotation_euler.z=radians(40)
    refresh()
    assert abs(angle(upper,joint)-40)<.6
    report['motion'][tip]=dict(target_error=residual,pole_displacement=delta,far_edge_error=far_err,
                               stop_degrees=stop,fk_angle=angle(upper,joint))
    print(tip,report['motion'][tip])

for side in ('.L','.R'):
    scene.frame_set(1)
    p['UpperArm'+side].rotation_euler=(0,0,0)
    refresh()
    p['UpperArm'+side].rotation_euler.x=radians(35 if side=='.R' else -35)
    refresh()
    motion=abs(p['M.Pauldron'+side].rotation_euler.y)
    assert motion>.1,(side,motion)
    report['procedural']['Shoulder'+side]=degrees(motion)
    scene.frame_set(2)
    for tag,axis in [('M.Skirt.Front',0),('M.Skirt.Side',1),('M.Cover',2)]:
        value=abs(p[tag+side].rotation_euler[axis])
        assert value>.08,(side,tag,value)
        report['procedural'][tag+side]=degrees(value)
for n in [f'Fin.{i:02}' for i in range(1,7)]+['Jet.'+k+s for k in ['High','Low'] for s in ['.L','.R']]:
    scene.frame_set(1)
    start=positions()
    if n.startswith('Fin'):
        p[n].location.x+=1
        wanted='Bind.'+n
    else:
        p[n].rotation_euler.x=radians(10)
        wanted=n
    refresh()
    after=positions()
    changed=np.linalg.norm(after-start,axis=1)
    assert changed[np.array(owner)==wanted].max()>.065
    fixed=[i for i,b in enumerate(owner) if b!=wanted and not b.startswith(n+'.')]
    assert changed[fixed].max()<.0001
    report['procedural'][n]=float(changed.max())
# Exercise each digital joint, both foot plates and both sets of folding panels.
motions = {n:(0, -10 if n.endswith('.A') else 10) for n in p.keys() if n.startswith('Fin.') and n.endswith(('.A','.B'))}
for side in ['.L','.R']:
    motions['Sole'+side]=(0,6)
    for finger in ('Thumb','Index','Middle','Ring','Little'):
        for j in range(1,3 if finger=='Thumb' else 4):
            motions[finger+str(j)+side]=(1,7 if side=='.R' else -7)
for n,(axis,value) in motions.items():
    scene.frame_set(1)
    start=positions()
    p[n].rotation_euler[axis]+=radians(value)
    refresh()
    after=positions()
    own=np.array(owner)==n
    displacement=float(np.linalg.norm(after[own]-start[own],axis=1).max())
    assert displacement>.003,(n,displacement)
    check_edge_error(after)
    report['procedural'][n]=displacement
scene.frame_set(1)
start=positions()
p['Root'].location+=Vector((1,-2,3))
refresh()
assert np.max(abs(positions()-start-[1,-2,3]))<.00005
scene.frame_set(1)
p['Pelvis'].location.z-=1.7
refresh()
for side in ['.L','.R']:
    assert (p['Ankle'+side].head-p['IK.Leg'+side].head).length<.0001
    assert angle('Hip'+side,'Knee'+side)>60
for bag in r.animation_data.action.layers[0].strips[0].channelbags:
    for curve in bag.fcurves:
        assert [k.co.x for k in curve.keyframe_points]==[1,2,3,4,5,6]
        assert all(k.interpolation=='CONSTANT' for k in curve.keyframe_points)
(dst.parent/'verification.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf-8')
print('PASS',report['file_sha256'])
