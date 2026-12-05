"""Render the dashboard service portrait from the same editable FT-01 used in flight."""
from pathlib import Path
import bpy
from mathutils import Vector

root = Path(__file__).resolve().parents[1]
out = root / "game/integration/avionics/art"
bpy.ops.wm.open_mainfile(filepath=str(root / "assets/source/mech.blend"))
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.resolution_x, scene.render.resolution_y = 300, 400
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
scene.view_settings.exposure = 1.25
shading = scene.display.shading
shading.light = "STUDIO"
shading.color_type = "MATERIAL"
shading.show_shadows = True
shading.show_cavity = True
shading.cavity_type = "WORLD"
for mesh in scene.objects:
    if mesh.type == "MESH" and mesh.name.startswith("Emitter"):
        mesh.hide_render = True
cam_data = bpy.data.cameras.new("Service index orthographic")
cam = bpy.data.objects.new("Service index orthographic", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
cam_data.type = "ORTHO"
cam_data.ortho_scale = 15.7
for side, eye in (("front", (3.4, 35, 3.8)), ("back", (4, -35, 6.5))):
    cam.location = eye
    cam.rotation_euler = (Vector((0, 0, -.76)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = str(out / f"{side}.png")
    bpy.ops.render.render(write_still=True)
    if side == "front":
        accent = bpy.data.materials.new("Service fault amber")
        accent.diffuse_color = (1.0, .25, .045, 1.0)
        changed = []
        for mesh in scene.objects:
            if mesh.name.startswith(("UpperArm_R ", "ForeArm_R ", "Hand_R ")):
                for slot in mesh.material_slots:
                    changed.append((slot, slot.material))
                    slot.material = accent
        scene.render.filepath = str(out / "arm_limited.png")
        bpy.ops.render.render(write_still=True)
        for slot, original in changed:
            slot.material = original
