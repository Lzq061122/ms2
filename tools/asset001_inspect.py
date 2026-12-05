"""Inventory a licensed Blender or glTF source and render four neutral views.

Run Blender in background with --disable-autoexec --python this_file -- SOURCE OUTPUT.
Orient the source upright (+Z) and forward (+Y) before comparison. Supply mesh-only
source scenes without display stands, ground meshes, or studio geometry.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def open_source(path):
    if path.suffix.lower() == ".blend":
        bpy.ops.wm.open_mainfile(filepath=str(path), use_scripts=False)
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(path))


def inspect(meshes, armatures):
    graph = bpy.context.evaluated_depsgraph_get()
    bounds = []
    parts = []
    for obj in meshes:
        evaluated = obj.evaluated_get(graph)
        mesh = evaluated.to_mesh()
        mesh.calc_loop_triangles()
        bounds.extend(evaluated.matrix_world @ Vector(corner) for corner in evaluated.bound_box)
        parts.append({
            "name": obj.name,
            "parent": obj.parent.name if obj.parent else None,
            "parent_bone": obj.parent_bone or None,
            "vertices": len(mesh.vertices),
            "triangles": len(mesh.loop_triangles),
            "uv_layers": [layer.name for layer in mesh.uv_layers],
            "materials": [material.name for material in mesh.materials if material],
            "vertex_groups": [group.name for group in obj.vertex_groups],
            "object_origin": list(obj.matrix_world.translation),
        })
        evaluated.to_mesh_clear()
    low = Vector(tuple(min(v[axis] for v in bounds) for axis in range(3)))
    high = Vector(tuple(max(v[axis] for v in bounds) for axis in range(3)))
    return {
        "bounds": {"min": list(low), "max": list(high), "size": list(high - low)},
        "meshes": parts,
        "triangles": sum(part["triangles"] for part in parts),
        "materials": sorted({name for part in parts for name in part["materials"]}),
        "armatures": {
            obj.name: {
                "bones": [{
                    "name": bone.name,
                    "parent": bone.parent.name if bone.parent else None,
                    "head": list(obj.matrix_world @ bone.head_local),
                    "tail": list(obj.matrix_world @ bone.tail_local),
                    "constraints": [c.type for c in obj.pose.bones[bone.name].constraints],
                } for bone in obj.data.bones],
            } for obj in armatures
        },
        "actions": sorted(action.name for action in bpy.data.actions),
        "images": [{"name": image.name, "dimensions": list(image.size)}
                   for image in bpy.data.images if image.source in {"FILE", "TILED"}],
    }, (low + high) * 0.5, high - low


def render_views(out, center, size):
    scene = bpy.context.scene
    camera_data = bpy.data.cameras.new("Neutral review camera")
    camera = bpy.data.objects.new(camera_data.name, camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = size.z * 1.15
    camera_data.clip_end = max(size) * 10
    camera_data.clip_start = max(size) * 0.001
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = 960
    scene.render.resolution_y = 960
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.world = bpy.data.worlds.new("Neutral review world")
    shading = scene.display.shading
    shading.type = "SOLID"
    shading.light = "STUDIO"
    shading.studiolight_rotate_z = 0
    shading.color_type = "SINGLE"
    shading.single_color = (0.68, 0.68, 0.68)
    shading.background_type = "WORLD"
    scene.world.color = (0.095, 0.095, 0.095)
    shading.show_cavity = False
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0
    scene.view_settings.gamma = 1
    directions = {"front": (0, 1, 0), "rear": (0, -1, 0),
                  "right": (1, 0, 0), "three-quarter": (1, 1, 0.24)}
    for name, direction in directions.items():
        camera.location = center + Vector(direction).normalized() * max(size) * 2.5
        camera.rotation_euler = (center - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(out / f"{name}.png")
        bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    path = args.source.resolve(strict=True)
    if path.suffix.lower() not in {".blend", ".glb", ".gltf"}:
        parser.error("Expected a .blend, .glb, or .gltf file")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    open_source(path)
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and not obj.hide_render]
    if not meshes:
        parser.error("Source has no renderable meshes")
    armatures = [obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE"]
    for obj in armatures:
        obj.data.pose_position = "REST"
    bpy.context.view_layer.update()
    data, center, size = inspect(meshes, armatures)
    with path.open("rb") as source:
        source_hash = hashlib.file_digest(source, "sha256").hexdigest()
    data.update({"source": path.name, "sha256": source_hash,
                 "unit_scale": bpy.context.scene.unit_settings.scale_length})
    (out / "inventory.json").write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    render_views(out, center, size)


if __name__ == "__main__":
    main()
