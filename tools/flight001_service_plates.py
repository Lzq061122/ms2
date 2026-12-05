"""Bake orthographic service contours and component masks from the editable flight rig.

Run Blender in background with --python tools/flight001_service_plates.py.
The four columns hold visible edges, the port main assembly, right arm, and emitter.
"""
from pathlib import Path
import struct
import zlib

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "game/integration/avionics/art/service_plate.png"
W, H = 272, 360


def png(path, rgba):
    height, width, _ = rgba.shape
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    data = b"".join(b"\0" + row.tobytes() for row in rgba)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width,height,8,6,0,0,0))
                     + chunk(b"IDAT", zlib.compress(data,9)) + chunk(b"IEND", b""))


def read_shells():
    vertices, polygons, tags, materials = [], [], [], []
    graph = bpy.context.evaluated_depsgraph_get()
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        mesh_object = obj.evaluated_get(graph)
        mesh = mesh_object.to_mesh()
        offset = len(vertices)
        vertices.extend(mesh_object.matrix_world @ v.co for v in mesh.vertices)
        for face in mesh.polygons:
            polygons.append([offset + i for i in face.vertices])
            tags.append(obj.name.split(" ")[0])
            materials.append(face.material_index)
        mesh_object.to_mesh_clear()
    return BVHTree.FromPolygons(vertices, polygons), tags, materials


def ft01_part(tag, point):
    if tag.startswith(("UpperArm_R","ForeArm_R","Hand_R","Thumb_R","Finger_R")):
        return 3
    if tag == "Emitter":
        return 4
    if tag == "Chassis" and -2.55 < point.x < -.88 and point.y < -1.55 and .62 < point.z < 3.8:
        return 2
    return 1


def plate(bvh, tags, materials, position, *, center=(0,0,-.75), height=16.8, classifier=ft01_part):
    eye = Vector(position)
    axis = (Vector(center) - eye).normalized()
    right = axis.cross(Vector((0,0,1))).normalized()
    up = right.cross(axis).normalized()
    pitch = height / H
    group = np.zeros((H,W), np.uint8)
    stamp = np.zeros((H,W), np.int32)
    facing = np.zeros((H,W,3), np.float32)
    distance = np.zeros((H,W), np.float32)
    for y in range(H):
        left = eye + up * ((H/2-y-.5)*pitch) - right*((W/2-.5)*pitch)
        for x in range(W):
            p, normal, index, depth = bvh.ray_cast(left + right*(x*pitch), axis, 100)
            if index is None:
                continue
            tag = tags[index]
            group[y,x] = classifier(tag, p)
            stamp[y,x] = materials[index]+1
            facing[y,x] = tuple(normal)
            distance[y,x] = depth
    seen = group > 0
    ink = np.where(seen,35,0).astype(np.uint8)
    for direction in (0,1):
        neighbor = np.roll(group,1,direction)
        depth_edge = np.abs(distance-np.roll(distance,1,direction))>.21
        crease = (facing*np.roll(facing,1,direction)).sum(2)<.68
        seam = stamp!=np.roll(stamp,1,direction)
        ink = np.maximum(ink,np.where(seen & (crease|seam),150,0).astype(np.uint8))
        ink = np.maximum(ink,np.where(seen & ((group!=neighbor)|depth_edge),225,0).astype(np.uint8))
    masks = [ink]
    for part in (2,3,4):
        masks.append(np.where(group==part,np.maximum(ink,45),0).astype(np.uint8))
    cells = np.full((H,W*4,4),255,np.uint8)
    cells[:,:,3] = np.concatenate(masks,axis=1)
    return cells


if __name__ == "__main__":
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / "assets/source/mech.blend"))
    for obj in bpy.context.scene.objects:
        if obj.type == "ARMATURE":
            obj.data.pose_position = "REST"
    bpy.context.view_layer.update()
    tree, names, indices = read_shells()
    png(OUT, np.concatenate([plate(tree,names,indices,p) for p in [(6,35,4),(-6,-35,6)]],axis=0))
