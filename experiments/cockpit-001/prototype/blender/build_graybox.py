"""Graybox builder for candidate comparison (V2-COCKPIT-001).

Usage:
    blender -b --python build_graybox.py -- <A|B> <out.glb> <out_layout.json>

Deliberately crude: boxes, quads and one sphere per control. The point is to
measure forward-view clearance, MFD pixel occupancy and reach in the real
camera before committing to a detailed build.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo  # noqa: E402
import layout  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
KEY, OUT_GLB, OUT_JSON = argv[0], argv[1], argv[2]
L = layout.build(KEY)

bpy.ops.wm.read_factory_settings(use_empty=True)

# Flat colour coding so the analysis script can measure regions by colour.
M_SHELL = geo.make_mat("gb_shell", (0.30, 0.31, 0.33), roughness=0.9)
M_PANO = geo.make_mat("gb_pano", (0.05, 0.16, 0.55), roughness=0.9)
M_MFD = geo.make_mat("gb_mfd", (0.05, 0.55, 0.16), roughness=0.9)
M_SEAT = geo.make_mat("gb_seat", (0.55, 0.50, 0.20), roughness=0.9)
M_CTRL = geo.make_mat("gb_ctrl", (0.85, 0.35, 0.05), roughness=0.9)
M_BODY = geo.make_mat("gb_body", (0.55, 0.12, 0.45), roughness=0.9)
M_PEDAL = geo.make_mat("gb_pedal", (0.10, 0.55, 0.60), roughness=0.9)

eye = Vector(L["eye"])
hip = Vector(L["h_point"])
spine = Vector(L["spine"])

# ---- shell: faceted ring from the surround facets, floor and ceiling --------
shell = geo.Part("GB_Shell")
for f in L["pano_facets"]["live"] + L["pano_facets"]["dead"]:
    c = Vector(f["center"])
    n = Vector(f["normal"])
    u = Vector(f["u"])
    # structural frame behind each facet (facets themselves are separate quads)
    shell.box((f["w"] + 0.06, 0.05, f["h"] + 0.5), tuple(c - n * 0.05 + Vector((0, 0, -0.25))),
              M_SHELL, rot=geo.rot_from_axes(u, n, (0, 0, 1)))
shell.box((2.0, 2.2, 0.06), (0, -0.15, -0.03), M_SHELL)
shell.box((2.0, 2.2, 0.06), (0, -0.15, 1.95), M_SHELL)
shell.finish()

pano = geo.Part("GB_Pano")
for f in L["pano_facets"]["live"]:
    pano.quad([Vector(c) for c in f["corners"]], M_PANO)
pano.finish()

# ---- MFDs ------------------------------------------------------------------
mfd = geo.Part("GB_MFD")
for key in ("center", "right", "left"):
    f = L["mfd"][key]
    mfd.quad([Vector(c) for c in f["corners"]], M_MFD)
mfd.finish()

# ---- seat ------------------------------------------------------------------
seat = geo.Part("GB_Seat")
back_rot = geo.rot_from_axes((1, 0, 0), Vector((0, spine.z, -spine.y)).normalized(), spine)
seat.box((0.44, 0.10, 0.62), tuple(hip + spine * 0.33 + Vector((0, -spine.z, spine.y)) * 0.10), M_SEAT, rot=back_rot)
seat.box((0.44, 0.50, 0.10), tuple(hip + Vector((0, 0.14, -0.09))), M_SEAT)
# Headrest: 0.08 deep, set 0.09 behind the spine so its front face stays 0.05
# behind the eye point and never enters the driver view.
seat.box((0.20, 0.08, 0.24), tuple(hip + spine * 0.80 + Vector((0, -spine.z, spine.y)) * 0.09), M_SEAT, rot=back_rot)
seat.finish()

# ---- Arm Raker balls + consoles -------------------------------------------
ctrl = geo.Part("GB_Ctrl")
for side, key in ((1, "right"), (-1, "left")):
    b = Vector(L["ball"][key])
    ctrl.sphere(L["ball"]["radius"], tuple(b), M_CTRL)
    x0, x1 = L["console"]["x_range"]
    ctrl.box((x1 - x0, 0.80, L["console"]["top_z"]), (side * (x0 + x1) * 0.5, 0.05, L["console"]["top_z"] * 0.5), M_SHELL)
ctrl.finish()

# ---- pedals ----------------------------------------------------------------
ped = geo.Part("GB_Pedal")
tilt = math.radians(L["pedal"]["tilt_from_horizontal_deg"])
for key in ("right", "left"):
    c = Vector(L["pedal"][key])
    ped.box((0.11, 0.26, 0.02), tuple(c), M_PEDAL, rot=Matrix.Rotation(tilt, 4, "X"))
ped.finish()

# ---- body proxy ------------------------------------------------------------
# Split so the driver camera can hide head + torso (the eye point sits inside
# them) while keeping arms and legs visible for reach / pedal validation.
# Naming convention: "_NODRV" marks geometry hidden in the first-person view.
core = geo.Part("GB_Body_NODRV")
pr = L["proxy"]
core.sphere(0.11, tuple(Vector(pr["head_center"])), M_BODY)
core.tube_between(tuple(hip), tuple(Vector(pr["head_center"]) - Vector((0, 0, 0.10))), 0.15, M_BODY)
core.finish()

limbs = geo.Part("GB_Body_Limbs")
for s in (1, -1):
    sh = Vector(pr["shoulder_r"]) * Vector((s, 1, 1))
    ball = Vector(L["ball"]["right" if s > 0 else "left"])
    hp = Vector(pr["hip_r"]) * Vector((s, 1, 1))
    kn = Vector(pr["knee_r"]) * Vector((s, 1, 1))
    an = Vector(pr["ankle_r"]) * Vector((s, 1, 1))
    limbs.tube_between(tuple(sh), tuple(ball), 0.045, M_BODY)
    limbs.tube_between(tuple(hp), tuple(kn), 0.07, M_BODY)
    limbs.tube_between(tuple(kn), tuple(an), 0.05, M_BODY)
limbs.finish()

# ---- export ----------------------------------------------------------------
bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_apply=True, export_yup=True)
import json  # noqa: E402
with open(OUT_JSON, "w", encoding="utf-8") as fh:
    json.dump(layout.to_json(L), fh, ensure_ascii=False, indent=1)
print("GRAYBOX_OK", KEY, OUT_GLB)
