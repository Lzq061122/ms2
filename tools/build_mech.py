"""Build the original V2 flight test article and export an editable rigid armature.

Use Blender in background mode with --python tools/build_mech.py. Geometry
coordinates below use Godot axes (+Y up, -Z forward) and meters.
"""

import math
import shutil
from collections import defaultdict
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
PIECES = defaultdict(list)
BONES = {}
PALETTE = {
    "frame": ((0.030, 0.045, 0.060), 0.70, 0.34, 0),
    "graphite": ((0.081, 0.120, 0.148), 0.57, 0.37, 0),
    "slate": ((0.100, 0.220, 0.265), 0.55, 0.35, 0),
    "shell": ((0.535, 0.600, 0.580), 0.46, 0.34, 0),
    "lip": ((0.270, 0.340, 0.323), 0.62, 0.32, 0),
    "brass": ((0.660, 0.305, 0.073), 0.56, 0.33, 0),
    "steel": ((0.206, 0.252, 0.266), 0.79, 0.24, 0),
    "glass": ((0.025, 0.120, 0.136), 0.61, 0.17, 0),
    "signal": ((0.08, 0.88, 0.74), 0.25, 0.28, 2.7),
    "hot": ((1.00, 0.31, 0.045), 0.35, 0.28, 1.7),
    "letter": ((0.80, 0.82, 0.75), 0.18, 0.54, 0),
}


def xyz(point):
    x, y, z = point
    return Vector((x, -z, y))


def material(name, rgb, metallic, roughness, emission):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*rgb, 1)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if emission:
        shader.inputs["Emission Color"].default_value = (*rgb, 1)
        shader.inputs["Emission Strength"].default_value = emission
    return result


def attach(obj, bone, name, finish, bevel):
    obj.name = name
    obj.data.materials.append(MATERIALS[finish])
    if bevel:
        edge = obj.modifiers.new("Machined edge radius", "BEVEL")
        edge.width = bevel
        edge.segments = 2
        edge.harden_normals = True
        normal = obj.modifiers.new("Face-weighted normals", "WEIGHTED_NORMAL")
        normal.keep_sharp = True
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=edge.name)
        bpy.ops.object.modifier_apply(modifier=normal.name)
    PIECES[bone].append(obj)
    return obj


def section(center_x, center_z, y, half_x, half_z):
    cuts = (half_x * 0.29, half_z * 0.28)
    cx, cz = cuts
    rim = (
        (-half_x + cx, -half_z), (half_x - cx, -half_z),
        (half_x, -half_z + cz), (half_x, half_z - cz),
        (half_x - cx, half_z), (-half_x + cx, half_z),
        (-half_x, half_z - cz), (-half_x, -half_z + cz),
    )
    return [xyz((center_x + x, y, center_z + z)) for x, z in rim]


def armor(bone, name, center, size, finish, top=1.0, bottom=1.0, lean=(0, 0), bevel=0.035):
    x, y, z = center
    w, h, d = (a / 2 for a in size)
    lower = section(x, z, y - h, w * bottom, d * bottom)
    upper = section(x + lean[0], z + lean[1], y + h, w * top, d * top)
    faces = [tuple(range(8)), tuple(reversed(range(8, 16)))]
    for i in range(8):
        j = (i + 1) % 8
        faces.append((i + 8, j + 8, j, i))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(lower + upper, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return attach(obj, bone, name, finish, bevel)


def cylinder(bone, name, start, end, radius, finish, sides=16, taper=None, bevel=0.025):
    a, b = xyz(start), xyz(end)
    axis = b - a
    bpy.ops.mesh.primitive_cone_add(
        vertices=sides,
        radius1=radius,
        radius2=radius if taper is None else taper,
        depth=axis.length,
        location=(a + b) / 2,
        rotation=axis.to_track_quat("Z", "Y").to_euler(),
    )
    obj = bpy.context.object
    for poly in obj.data.polygons:
        poly.use_smooth = len(poly.vertices) == 4
    return attach(obj, bone, name, finish, bevel)


def bolts(bone, points, axis=(0, 0, -1), radius=0.083):
    for point in points:
        tip = tuple(v + direction * 0.058 for v, direction in zip(point, axis))
        cylinder(bone, "Flush fastener", point, tip, radius, "steel", 6, bevel=0.012)


def grille(bone, center, count, span, finish="frame", horizontal=True):
    x, y, z = center
    for index in range(count):
        offset = (index - (count - 1) / 2) * 0.17
        pos = (x, y + offset, z) if horizontal else (x + offset, y, z)
        size = (span, .079, .079) if horizontal else (.079, span, .079)
        armor(bone, "Vent fin", pos, size, finish, bevel=0.01)


def stencil(bone, text, pos, size, finish="letter"):
    curve = bpy.data.curves.new("Recessed stencil", type="FONT")
    curve.body = text
    curve.size = size
    curve.extrude = 0.001
    obj = bpy.data.objects.new(f"Stencil {text}", curve)
    bpy.context.collection.objects.link(obj)
    obj.location = xyz(pos)
    obj.rotation_euler = (math.pi * 0.5, 0, math.pi)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")
    return attach(bpy.context.object, bone, f"Stencil {text}", finish, 0)


def bone(name, parent, point):
    BONES[name] = (parent, point)


def torso():
    bone("Pelvis", None, (0, 0, 0))
    bone("Chassis", "Pelvis", (0, 0.75, 0))
    bone("Visor", "Chassis", (0, 4.80, 0.11))
    armor("Pelvis", "Split abdominal frame", (0, .03, .1), (3.25, 1.66, 2.4), "frame")
    armor("Pelvis", "Belly drive bellows", (0, .61, -.18), (2.51, 1.45, 1.80), "steel", 1, .84)
    grille("Pelvis", (0, .40, -1.095), 5, 1.73)
    armor("Pelvis", "Front pelvis skirt", (0, -.35, -1.18), (1.21, 1.11, .51), "slate", 1, .63)
    armor("Pelvis", "Fastener bracket", (0, -.22, -1.45), (.46, .62, .10), "brass", .90, 1)
    armor("Chassis", "Torsion box", (0, 2.68, .13), (4.12, 3.42, 2.6), "frame", 1.08, .69, bevel=.13)
    armor("Chassis", "Reinforced mantle", (0, 3.49, -.01), (4.52, 1.64, 2.75), "graphite", 1.0, .86)
    armor("Chassis", "Central hatch casting", (0, 2.67, -1.28), (1.73, 2.60, .86), "slate", .89, .69, (0, -.21), .09)
    armor("Chassis", "Protected recess", (0, 2.56, -1.73), (1.19, 1.45, .26), "frame", 1, .78)
    armor("Chassis", "Registration plate", (0, 2.57, -1.87), (.87, .46, .048), "slate")
    stencil("Chassis", "FT-01", (.34, 2.50, -1.902), .26)
    armor("Chassis", "System telemetry slit", (0, 3.48, -1.92), (.84, .12, .14), "signal")
    for side in (-1, 1):
        armor("Chassis", "Layered shoulder mantle", (side * 1.54, 3.36, -1.42), (1.61, 1.91, .57),
              "shell", 1.09, .72, (side * .17, -.07), .077)
        armor("Chassis", "Forward vent opening", (side * 1.58, 2.92, -1.73), (1.24, .72, .12),
              "frame", .98, .71)
        grille("Chassis", (side * 1.59, 2.92, -1.815), 3, .77, "lip")
        armor("Chassis", "Armor edge insert", (side * 1.56, 3.88, -1.72), (.90, .135, .098), "brass")
        bolts("Chassis", [(side * 1.91, 3.70, -1.75), (side * 1.24, 2.39, -1.66)])
        armor("Pelvis", "Hip floating armor", (side * 1.66, -.32, -.30), (1.03, 1.34, 2.38),
              "slate", .99, .77, (side * .17, 0))
        armor("Pelvis", "Hip skirt insert", (side * 1.77, -.76, -1.27), (.66, .58, .23), "brass", 1.0, .72)
        cylinder("Chassis", "Side service cylinder", (side * 1.71, 1.03, .49),
                 (side * 2.0, 2.30, .78), .25, "steel")
    cylinder("Chassis", "Armored neck swivel", (0, 4.18, .05), (0, 5.07, .05), .64, "frame")
    armor("Visor", "Single pressure-shell crown", (0, 5.46, .07), (2.52, 1.90, 1.88),
          "slate", .83, .74, (0, .21), .115)
    armor("Visor", "Sensor cavity", (0, 5.51, -.90), (2.31, .74, .38), "frame", .98, .82)
    armor("Visor", "Continuous sensor glazing", (0, 5.55, -1.10), (2.06, .46, .18), "glass", .98, .78)
    armor("Visor", "Sensor slit", (0, 5.55, -1.218), (1.57, .14, .055), "signal", 1.0, .95, bevel=.009)
    armor("Visor", "Lower face rake", (0, 5.03, -.86), (1.33, .47, .56), "graphite", 1.0, .68)
    armor("Visor", "Composite brow", (0, 5.89, -.91), (2.05, .25, .43), "shell", .91, .99)
    armor("Visor", "Faceplate leading rib", (0, 5.1, -1.16), (.54, .27, .075), "steel", .81, .95)
    for side in (-1, 1):
        cylinder("Visor", "Swivel bearing cap", (side * .94, 5.38, .24),
                 (side * 1.31, 5.38, .24), .41, "steel", 12)
        armor("Visor", "Hinge guard", (side * 1.09, 5.12, -.54), (.52, .72, .88), "shell",
              .97, .73, (side * .13, 0))
        armor("Visor", "Crown guide paint", (side * .68, 6.35, .17), (.14, .055, .80), "brass")
    cylinder("Visor", "Rangefinder aerial", (.86, 5.86, .75), (.94, 6.62, .95), .043, "steel", 8, .023, 0)


def nozzle(bone_name, mouth, direction, radius):
    def at(distance):
        return tuple(mouth[i] + direction[i] * distance for i in range(3))

    cylinder(bone_name, "Vectoring hinge", at(-.93), at(-.52), radius * .84, "steel")
    cylinder(bone_name, "Insulated nozzle bell", at(-.56), at(-.09), radius * .63, "frame", 18, radius)
    cylinder(bone_name, "Ceramic throat rim", at(-.13), at(0), radius, "lip", 18)
    cylinder(bone_name, "Black throat", at(-.08), at(.019), radius * .79, "frame", 16, bevel=0)
    cylinder(bone_name, "Igniter ring", at(-.046), at(.035), radius * .41, "signal", 14, bevel=0)


def backpack():
    armor("Chassis", "Thrust frame", (0, 2.39, 1.68), (3.73, 3.05, 1.75), "frame", .93, 1.10)
    armor("Chassis", "Radiator tower", (0, 2.81, 2.32), (1.43, 3.07, .71), "slate", .66, 1)
    grille("Chassis", (0, 2.67, 2.72), 8, .89, "steel")
    armor("Chassis", "Backplane marker", (0, 3.63, 2.68), (.49, .16, .08), "hot")
    for side in (-1, 1):
        armor("Chassis", "Engine insulation cowl", (side * 1.70, 2.27, 1.98), (1.42, 2.94, 2.12),
              "shell", .83, 1.04, (side * -.15, 0), .115)
        armor("Chassis", "Engine cowl stripe", (side * 2.23, 2.38, 2.69), (.25, 1.72, .58),
              "brass", .79, 1.0)
        armor("Chassis", "Spall bracket", (side * 2.37, 1.46, 2.05), (.31, 1.03, 1.65), "slate",
              .59, 1, (side * -.04, .12))
        nozzle("Chassis", (side * 1.73, 1.95, 3.20), (0, 0, 1), .73)
        nozzle("Chassis", (side * 2.67, 2.17, 2.16), (side, 0, 0), .32)
        nozzle("Chassis", (side * 1.83, .88, 2.12), (0, -1, 0), .35)
        nozzle("Chassis", (side * 1.36, 4.00, 2.16), (0, 1, 0), .24)
        armor("Chassis", "Brake nozzle root fairing", (side * 1.91, 1.43, -.86), (.91, .89, 1.39),
              "slate", .89, .82)
        nozzle("Chassis", (side * 1.91, 1.46, -1.53), (0, 0, -1), .38)
        bolts("Chassis", [(side * 2.26, 3.08, 2.69), (side * 1.36, 3.08, 2.69)], (0, 0, 1))


def limbs():
    for side, suffix in ((-1, "L"), (1, "R")):
        upper, lower, hand = (prefix + suffix for prefix in ("UpperArm_", "ForeArm_", "Hand_"))
        thigh, shin, foot = (prefix + suffix for prefix in ("Thigh_", "Shin_", "Foot_"))
        shoulder = (side * 2.67, 3.65, .05)
        elbow = (side * 3.34, 1.08, .04)
        wrist = (side * 3.55, -1.49, -.13)
        hip = (side * 1.15, -.35, .12)
        knee = (side * 1.29, -3.88, -.40)
        ankle = (side * 1.43, -7.22, .07)
        bone(upper, "Chassis", shoulder)
        bone(lower, upper, elbow)
        bone(hand, lower, wrist)
        bone(thigh, "Pelvis", hip)
        bone(shin, thigh, knee)
        bone(foot, shin, ankle)

        cylinder(upper, "Shoulder yoke", (side * 2.36, 3.62, .06), (side * 3.65, 3.62, .06),
                 .79, "frame")
        armor(upper, "Shoulder apex", (side * 3.13, 3.67, .10), (2.20, 1.33, 2.18), "shell",
              .85, 1, (side * -.20, .07), .11)
        armor(upper, "Sloped shoulder skirt", (side * 3.36, 2.91, .09), (1.72, .72, 1.80), "slate",
              1, .72, (side * -.08, 0), .075)
        armor(upper, "Shoulder serial field", (side * 3.20, 3.68, -1.015), (1.13, .38, .112), "graphite")
        stencil(upper, "0" + ("8" if side > 0 else "7"), (side * 3.20 + .25, 3.57, -1.076), .36)
        armor(upper, "Shoulder marker", (side * 3.24, 3.94, -1.021), (.83, .084, .075), "brass")
        if side < 0:
            armor(upper, "Independent range telemetry pod", (-3.77, 4.05, .39), (.86, 1.07, 1.76),
                  "slate", .70, .92, (.12, .29), .067)
            cylinder(upper, "Telemetry pod contact face", (-3.84, 4.07, -.41),
                     (-3.84, 4.07, -.61), .31, "frame", 12)
            cylinder(upper, "Telemetry pod glass", (-3.84, 4.07, -.61),
                     (-3.84, 4.07, -.655), .14, "glass", 12)
            cylinder(upper, "Guarded antenna", (-3.77, 4.48, .83), (-3.88, 4.94, 1.13),
                     .046, "steel", 8, .022, 0.0)
        else:
            armor(upper, "Shoulder equipment rail", (3.86, 3.92, .25), (.44, .42, 1.62),
                  "slate", .82, 1.0, bevel=.035)
        cylinder(upper, "Upper arm truss", shoulder, elbow, .59, "graphite", 10)
        armor(upper, "Upper arm composite shell", (side * 3.16, 2.36, .06), (1.19, 1.62, 1.47),
              "slate", 1.01, .75, (side * -.13, -.03), .075)
        cylinder(upper, "Parallel upper actuator", (side * 2.85, 2.96, .45),
                 (side * 3.12, 1.36, .54), .16, "steel", 10)
        cylinder(lower, "Elbow hinge", (side * 2.81, 1.07, .04), (side * 3.94, 1.07, .04), .53, "frame")
        cylinder(lower, "Outer elbow drive cap", (side * 3.93, 1.07, .04),
                 (side * 4.05, 1.07, .04), .34, "brass", 12)
        cylinder(lower, "Main forearm spar", elbow, wrist, .50, "frame", 10)
        armor(lower, "Forearm service fairing", (side * 3.50, -.19, .01), (1.40, 1.91, 1.64), "shell",
              1.08, .75, (side * -.09, .08), .077)
        armor(lower, "Forearm flange", (side * 3.98, -.15, .13), (.44, 1.68, 1.33), "slate", 1, .69)
        armor(lower, "Forearm locator", (side * 3.51, .34, -.87), (.43, .20, .08), "brass")
        grille(lower, (side * 3.50, -.45, -.83), 4, .61, "graphite")
        cylinder(lower, "Wrist slip ring", (wrist[0], -1.42, -.13), (wrist[0], -1.22, -.13), .36, "steel")
        build_hand(hand, wrist, side)

        cylinder(thigh, "Thigh carbon strut", hip, knee, .75, "frame", 12)
        armor(thigh, "Tapered upper greave", (side * 1.25, -2.26, -.15), (1.63, 2.48, 1.77), "slate",
              1.04, .80, (side * -.05, .22), .09)
        armor(thigh, "Offset thigh shell", (side * 1.41, -2.14, -.54), (1.67, 2.31, 1.57), "shell",
              1.03, .83, (side * -.10, .19), .08)
        armor(thigh, "Thigh plate inner edge", (side * .77, -2.40, -1.12), (.15, 1.61, .22), "brass",
              .91, 1, (side * -.03, .08))
        bolts(thigh, [(side * 1.37, -3.10, -1.27), (side * 1.75, -3.10, -1.27)])
        cylinder(shin, "Knee cross shaft", (side * .53, -3.88, -.40),
                 (side * 2.05, -3.88, -.40), .63, "frame", 16)
        cylinder(shin, "Knee service cap", (side * 1.98, -3.88, -.40),
                 (side * 2.18, -3.88, -.40), .45, "steel")
        cylinder(shin, "Rear hydraulic rod", (side * 1.23, -4.23, .35),
                 (side * 1.43, -7.12, .75), .31, "steel")
        cylinder(shin, "Rod sleeve", (side * 1.27, -4.36, .38),
                 (side * 1.35, -5.75, .57), .44, "frame")
        armor(shin, "Rear drum packing", (side * 1.47, -5.48, .11), (1.76, 2.84, 1.92), "slate",
              .83, 1.03, (side * -.13, -.39), .095)
        armor(shin, "Front segmented greave", (side * 1.45, -5.47, -.48), (1.88, 2.61, 1.43), "shell",
              .77, 1.03, (side * -.10, -.17), .115)
        armor(shin, "Kneecap", (side * 1.31, -4.10, -1.35), (1.15, .91, .73), "graphite",
              .98, .73, (0, -.10), .052)
        armor(shin, "Knee locator", (side * 1.31, -3.94, -1.768), (.49, .14, .055), "signal")
        armor(shin, "Calf heat channel", (side * 1.51, -5.76, -1.22), (1.06, .68, .165), "slate",
              .94, 1.02)
        grille(shin, (side * 1.51, -5.76, -1.317), 3, .81, "frame")
        cylinder(foot, "Ankle pivot", (side * .91, -7.21, .11), (side * 2.03, -7.21, .11), .49, "steel")
        armor(foot, "Foot support plate", (side * 1.47, -7.75, -.42), (1.86, .81, 3.06), "graphite",
              .86, 1, (0, -.10), .075)
        armor(foot, "Toe impact shell", (side * 1.47, -7.57, -1.48), (1.77, .53, 1.21), "slate",
              .84, 1, (0, .15), .071)
        armor(foot, "Toe visibility stripe", (side * 1.47, -7.54, -2.08), (1.32, .13, .13), "brass")
        armor(foot, "Split sole pad", (side * 1.47, -8.15, -.52), (1.65, .19, 2.71), "frame")


def build_hand(bone_name, wrist, side):
    wx, wy, wz = wrist
    x, y, z = wx - side*.39, wy + .60, wz - .56
    cylinder(bone_name, "Offset wrist coupling", wrist, (x+side*.25,y-.15,z+.08),
             .23, "frame", 10)
    armor(bone_name, "Dorsal slide", (x+side*.34,y-.33,z+.20),
          (.24,.47,.48), "slate", 1.0,.75, bevel=.025)
    armor(bone_name, "Armored metacarpals", (x + side * .24, y, z + .04), (.50, .54, .54),
          "graphite", .90, 1)
    armor(bone_name, "Palm impact cap", (x + side * .40, y, z + .04), (.18, .52, .50), "slate")
    near = 1 if side > 0 else -1
    for row in range(4):
        fy = y - .23 + row * .153
        joint = (x + side * .28, fy, z + near*.16)
        knuckle = (x - side * .06, fy, z + near*.29)
        tip = (x - side * .205, fy, z + near*.035)
        digit = bone_name
        if side > 0 and row == 3:
            digit = "TriggerFinger"
            bone(digit, bone_name, joint)
            tip = (x - .16, fy, z + .40)
        cylinder(digit, "Finger proximal", joint, knuckle, .076, "steel", 8)
        cylinder(digit, "Finger distal", knuckle, tip, .067, "graphite", 8)
        cylinder(digit, "Knuckle bearing", (knuckle[0],fy-.048,knuckle[2]),
                 (knuckle[0],fy+.048,knuckle[2]), .089, "steel", 10)
        armor(digit, "Phalanx face", (x + side * .10, fy, z + near*.255),
              (.24,.094,.105), "shell", bevel=.014)
    cylinder(bone_name, "Opposed thumb link", (x + side * .23, y + .18, z - near*.16),
             (x - side * .16, y + .09, z - near*.19), .107, "steel", 8)



GUN_ORIGIN = (3.0, -1.0, -1.0)


def rifle():
    bone("Emitter", "Chassis", GUN_ORIGIN)
    x, y, z = GUN_ORIGIN

    def at(point):
        return tuple(offset + value for offset, value in zip(GUN_ORIGIN, point))

    def part(name, pos, size, finish, bevel=.037):
        armor("Emitter", name, at(pos), size, finish, bevel=bevel)

    part("Receiver", (0, .13, -.23), (.75, .75, 2.70), "graphite")
    part("Energy feed module", (.37, .19, -.45), (.33, .54, 1.66), "slate")
    part("Stock", (0, .025, 1.08), (.40, .46, .69), "frame")
    part("Stock pad", (0, .02, 1.43), (.57, .69, .17), "slate")
    part("Stock rail", (0, .31, .87), (.41, .16, 1.04), "steel")
    part("Isolated heat sink", (0, .21, -1.83), (.81, .58, 1.01), "shell")
    part("Emitter jacket", (0, .10, -2.39), (.69, .62, .97), "slate")
    part("Open support guard", (-.45, -.11, -.93), (.31, .66, .59), "frame")
    # The raised split cooling rail exposes the long axis from above and behind the receiver.
    for side in (-1,1):
        part("Dorsal conduit rail", (side*.24,.58,-1.8), (.11,.21,2.60), "steel", .025)
        for j in range(5):
            part("Insulated conduit segment", (side*.24,.694,-.81-j*.43), (.085,.035,.28), "signal", .008)
        part("Emitter sight ear", (side*.27,.62,-3.41), (.10,.33,.23), "slate", .015)
    part("Front alignment bridge", (0,.45,-3.41), (.62,.08,.24), "steel")
    part("Front alignment bead", (0,.56,-3.41), (.075,.17,.09), "brass", .01)
    part("Crown witness stripe", (-.23,.55,-1.78), (.18,.04,.85), "brass", .01)
    for index in range(4):
        part("Dorsal emitter rib", (0,.45,-2.15-index*.17), (.56,.07,.07), "graphite", .01)
    part("Gun heat indicator", (.47, .22, -1.36), (.054, .15, .63), "signal", .012)
    part("Service stencil panel", (.54, .22, -.43), (.063, .29, .88), "frame")
    part("Rifle paint stripe", (.55, .20, -.81), (.064, .23, .12), "brass")
    part("Rifle paint stripe", (.55, .20, -.59), (.064, .23, .12), "brass")
    for index in range(6):
        part("Recessed emitter channel", (.411, .16, -1.55 - index * .131), (.079, .18, .056), "frame", .012)
    # This machine grip stands above the carrier. Its thumb and four digits enclose a clear hand space.
    part("Aft control socket", (.27,.53,.06), (.91,.25,.44), "slate")
    cylinder("Emitter", "Rear grip", at((.60,.56,.09)), at((.60,1.28,-.02)), .151, "frame")
    part("Grip upper stop", (.60,1.30,-.02), (.36,.075,.34), "graphite")
    pivot = (.88,1.159,.195)
    bone("PulseSwitch", "Emitter", at(pivot))
    part("Switch bearing bracket", (.76,1.32,.14), (.39,.11,.21), "graphite", .02)
    cylinder("Emitter", "Switch spindle", at((.88,1.24,.195)), at((.88,1.35,.195)), .078, "steel", 12)
    cylinder("PulseSwitch", "Pulse switch bellcrank", at((.88,1.255,.195)), at((.487,1.255,.535)),
             .046, "graphite", 8)
    armor("PulseSwitch", "Pulse switch contact", at((.487,1.159,.5355)), (.16,.17,.11), "brass", bevel=.013)
    part("Support yoke", (-.50,-.27,-.24), (.81,.17,.52), "slate")
    cylinder("Emitter", "Support grip", at((-.84,-1.08,-.24)), at((-.84,-.29,-.24)), .15, "graphite")
    cylinder("Emitter", "Coil heat shield", at((0, .07, -2.77)), at((0, .07, -3.46)), .27, "steel", 12)
    cylinder("Emitter", "Emitter ring housing", at((0, .07, -3.44)), at((0, .07, -3.79)), .43, "frame", 12)
    cylinder("Emitter", "Focusing throat", at((0, .07, -3.73)), at((0, .07, -3.81)), .25, "graphite", 12)
    cylinder("Emitter", "Emitter ready lamp", at((0, .07, -3.785)), at((0, .07, -3.825)), .094, "hot", 12)


def rig_and_bind():
    bpy.ops.object.select_all(action="DESELECT")
    data = bpy.data.armatures.new("FT-01 mechanical rig")
    obj = bpy.data.objects.new("Flight test rigid skeleton", data)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    obj.show_in_front = True
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, point) in BONES.items():
        part = data.edit_bones.new(name)
        part.head = xyz(point)
        part.tail = xyz((point[0], point[1] + .84, point[2]))
        if parent:
            part.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone_name, parts in PIECES.items():
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()
        mesh = bpy.context.object
        mesh.name = f"{bone_name} rigid shell"
        mesh.parent = obj
        weights = mesh.vertex_groups.new(name=bone_name)
        weights.add(range(len(mesh.data.vertices)), 1.0, "REPLACE")
        deform = mesh.modifiers.new("Rigid shell skin", "ARMATURE")
        deform.object = obj
    return obj


def flight_poses(armature):
    """Key pose library. Values are local anatomical rotations in degrees."""
    poses = {
        "Idle": {"Chassis": (-2, 1, 0), "Visor": (3, 0, 0),
                 "UpperArm_L": (-4, 0, -6), "ForeArm_L": (-15, -2, 0),
                 "Thigh_L": (8, -3, -5), "Thigh_R": (13, 2, 3),
                 "Shin_L": (-11, 0, 0), "Shin_R": (-20, 0, 0),
                 "Foot_L": (7, 0, 0), "Foot_R": (10, 0, 0)},
        "Boost": {"Pelvis": (-17, 0, 0), "Chassis": (-36, -7, 6), "Visor": (38, 5, -4),
                  "UpperArm_L": (-23, 1, -10), "ForeArm_L": (-32, 0, 1),
                  "Thigh_L": (26, -6, -6), "Thigh_R": (-15, 8, 4),
                  "Shin_L": (-69, 0, 0), "Shin_R": (-44, 0, 0),
                  "Foot_L": (24, 0, 0), "Foot_R": (20, 0, 0)},
        "Brake": {"Pelvis": (12, 0, -2), "Chassis": (21, 0, 5), "Visor": (-26, 0, 0),
                  "UpperArm_L": (30, 5, -33), "ForeArm_L": (-48, 1, -4),
                  "Thigh_L": (15, -11, -24), "Thigh_R": (-18, 10, 20),
                  "Shin_L": (-65, 0, 0), "Shin_R": (-37, 0, 0),
                  "Foot_L": (27, 0, 0), "Foot_R": (19, 0, 0)},
        "StrafeLeft": {"Pelvis": (4, -6, -16), "Chassis": (-2, 7, -21), "Visor": (1, -18, 27),
                       "UpperArm_L": (12, -8, -29), "ForeArm_L": (-45, 0, 0),
                       "Thigh_L": (-19, 4, -23), "Thigh_R": (25, 4, 10),
                       "Shin_L": (-32, 0, 0), "Shin_R": (-54, 0, 0)},
        "StrafeRight": {"Pelvis": (4, 6, 16), "Chassis": (-2, -7, 21), "Visor": (1, 18, -27),
                        "UpperArm_L": (-16, 4, -21), "ForeArm_L": (-36, 0, 0),
                        "Thigh_L": (28, -4, -7), "Thigh_R": (-19, -4, 25),
                        "Shin_L": (-52, 0, 0), "Shin_R": (-33, 0, 0)},
        "TurnLeft": {"Pelvis": (0, 10, -8), "Chassis": (-2, 20, -7), "Visor": (0, 24, 7),
                     "UpperArm_L": (-11, -8, -11), "ForeArm_L": (-28, 0, -8),
                     "Thigh_L": (2, -11, -13), "Thigh_R": (28, -5, 7),
                     "Shin_L": (-25, 0, 0), "Shin_R": (-51, 0, 0)},
        "TurnRight": {"Pelvis": (0, -10, 8), "Chassis": (-2, -20, 7), "Visor": (0, -24, -7),
                      "UpperArm_L": (-16, 10, -11), "ForeArm_L": (-39, 0, 0),
                      "Thigh_L": (26, 6, -9), "Thigh_R": (3, 13, 11),
                      "Shin_L": (-49, 0, 0), "Shin_R": (-25, 0, 0)},
        "Aim": {"Pelvis": (0, 5, 0), "Chassis": (-1, 6, -2), "Visor": (0, -8, 1),
                "Thigh_L": (11, -3, -9), "Thigh_R": (22, 4, 9),
                "Shin_L": (-23, 0, 0), "Shin_R": (-42, 0, 0)},
    }
    armature.animation_data_create()
    for name, rotations in poses.items():
        action = bpy.data.actions.new(name)
        armature.animation_data.action = action
        for pose in armature.pose.bones:
            pose.rotation_mode = "XYZ"
            pose.rotation_euler = tuple(math.radians(v) for v in rotations.get(pose.name, (0, 0, 0)))
            for frame in (1, 25):
                pose.keyframe_insert(data_path="rotation_euler", frame=frame, group=pose.name)
        track = armature.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 1, action)
        track.mute = True
    armature.animation_data.action = None
    for pose in armature.pose.bones:
        pose.rotation_euler = (0, 0, 0)
    bpy.context.scene.frame_set(1)


def save(armature):
    for directory in ("assets/source", "assets/processed", "game/content"):
        (ROOT / directory).mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets/source/mech.blend"), compress=True)
    processed = ROOT / "assets/processed/mech.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(processed),
        export_format="GLB",
        export_materials="EXPORT",
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
    )
    shutil.copyfile(processed, ROOT / "game/content/mech.glb")


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = 24
MATERIALS = {name: material(name, *values) for name, values in PALETTE.items()}
torso()
backpack()
limbs()
rifle()
model = rig_and_bind()
flight_poses(model)
save(model)
