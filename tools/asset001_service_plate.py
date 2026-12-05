"""Draw the airframe instrument silhouettes from the locally prepared RX-93."""
from pathlib import Path
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from flight001_service_plates import plate, png


def pose_for_plate(rig):
    for side, direction in [("R", 1), ("L", -1)]:
        arm = rig.pose.bones[f"UpperArm_{side}"]
        elbow = rig.pose.bones[f"ForeArm_{side}"]
        old_axis = (elbow.bone.head_local - arm.bone.head_local).normalized()
        axis = Vector((.37 * direction, .18, -.91)).normalized()
        rest = arm.bone.matrix_local
        matrix = old_axis.rotation_difference(axis).to_matrix().to_4x4() @ rest
        matrix.translation = rest.translation
        arm.matrix = matrix
        bpy.context.view_layer.update()
    rifle = rig.pose.bones["Emitter"]
    rest = rifle.bone.matrix_local
    forward = Vector((.08, .80, -.60)).normalized()
    matrix = Vector((0, 1, 0)).rotation_difference(forward).to_matrix().to_4x4() @ rest
    matrix.translation = Vector((4.85, 1.5, 2.6))
    rifle.matrix = matrix
    bpy.context.view_layer.update()


def main(path, output):
    bpy.ops.wm.open_mainfile(filepath=str(path),use_scripts=False)
    rig = next(o for o in bpy.context.scene.objects if o.type=="ARMATURE")
    obj = next(o for o in bpy.context.scene.objects if o.type=="MESH")
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    indices = {g.index:g.name for g in obj.vertex_groups if g.name in rig.data.bones}
    owners = [indices[max((g for g in v.groups if g.group in indices), key=lambda g:g.weight).group]
              for v in obj.data.vertices]
    polygons = [tuple(p.vertices) for p in mesh.polygons]
    # Orthographic weapon silhouette from the same skinned rifle geometry.
    gun_faces = [face for face in polygons if all(owners[i] == "Emitter" for i in face)]
    gun_indices = {i for face in gun_faces for i in face}
    gun_verts = [evaluated.matrix_world @ v.co for v in mesh.vertices]
    barrel = BVHTree.FromPolygons(gun_verts, gun_faces)
    low = min(gun_verts[i].y for i in gun_indices)
    high = max(gun_verts[i].y for i in gun_indices)
    height = (max(gun_verts[i].z for i in gun_indices)+min(gun_verts[i].z for i in gun_indices))*0.5
    pitch = (high - low) / 325.0
    center = (low + high)*0.5
    icon = np.zeros((106,350,4),dtype=np.uint8)
    for y in range(icon.shape[0]):
        for x in range(icon.shape[1]):
            origin = Vector((30, center+(x-175)*pitch, height+(53-y)*pitch))
            point, normal, _, _ = barrel.ray_cast(origin,Vector((-1,0,0)),60.0)
            if point is not None:
                shade = max(0.0, min(1.0, .57 + .24*normal.x + .22*normal.z))
                icon[y,x] = (int(174*shade),int(228*shade),int(238*shade),255)
    png(output.with_name("rifle.png"),icon)
    evaluated.to_mesh_clear()
    pose_for_plate(rig)
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    tags = [owners[p[0]] for p in polygons]
    verts = [evaluated.matrix_world @ v.co for v in mesh.vertices]
    bvh = BVHTree.FromPolygons(verts,polygons)
    materials = [p.material_index for p in mesh.polygons]

    def part(tag, _point):
        if tag == "左上バーニア":
            return 2
        if tag.startswith(("UpperArm_R", "ForeArm_R", "Hand_R", "右肩", "右腕", "右手", "右親", "右人", "右中", "右薬", "右小")):
            return 3
        if tag == "Emitter":
            return 4
        return 1

    front = plate(bvh,tags,materials,(5,58,9),center=(0,0,2),height=30.0,classifier=part)
    aft = plate(bvh,tags,materials,(-5,-58,9),center=(0,0,2),height=30.0,classifier=part)
    png(output,np.concatenate([front,aft],axis=0))
    evaluated.to_mesh_clear()


if __name__ == "__main__":
    argv=sys.argv[sys.argv.index("--")+1:]
    main(*(Path(arg).resolve() for arg in argv))
