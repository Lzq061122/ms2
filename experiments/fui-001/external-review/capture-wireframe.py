"""Capture Blender's wireframe viewport from the saved camera without saving the file."""
import traceback
from pathlib import Path

import bpy

output = Path(__file__).resolve().parent / "images" / "master-wireframe.png"


def capture():
    try:
        window = bpy.context.window_manager.windows[0]
        area = next(area for area in window.screen.areas if area.type == "VIEW_3D")
        region = next(region for region in area.regions if region.type == "WINDOW")
        space = area.spaces.active
        scene = window.scene
        for obj in scene.objects:
            if obj.type == "MESH":
                obj.hide_set(obj.hide_render)
                obj.select_set(False)
        space.region_3d.view_perspective = "CAMERA"
        space.shading.type = "WIREFRAME"
        space.shading.color_type = "SINGLE"
        space.shading.single_color = (0.85, 0.85, 0.85)
        space.shading.light = "FLAT"
        space.shading.background_type = "VIEWPORT"
        space.shading.background_color = (0.62, 0.62, 0.62)
        space.overlay.show_overlays = False
        scene.render.resolution_percentage = 100
        scene.render.film_transparent = False
        output.parent.mkdir(exist_ok=True)
        scene.render.image_settings.file_format = "PNG"
        scene.render.filepath = str(output)
        with bpy.context.temp_override(window=window, area=area, region=region):
            bpy.ops.render.opengl(write_still=True, view_context=True)
        print("Wireframe capture:", output, flush=True)
    except Exception:
        traceback.print_exc()
    finally:
        bpy.ops.wm.quit_blender()


bpy.app.timers.register(capture, first_interval=1.5)
