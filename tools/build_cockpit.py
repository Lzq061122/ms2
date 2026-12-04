"""Author the isolated pilot station, then export manipulable glTF node groups."""

from math import radians
from pathlib import Path
import shutil

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'assets' / 'source' / 'cockpit.blend'
OUTPUT = ROOT / 'assets' / 'processed' / 'cockpit.glb'
GAME = ROOT / 'game' / 'content' / 'cockpit.glb'


def coords(values):
    x, y, z = values
    return (x, -z, y)


def material(name, rgb, metal=0.0, rough=0.46, glow=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*rgb, 1)
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Emission Color'].default_value = (*rgb, 1)
    shader.inputs['Emission Strength'].default_value = glow
    return mat


def empty(name, point=(0, 0, 0), parent=None):
    item = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(item)
    item.parent = parent
    item.location = coords(point)
    return item


def finish(item, name, mat, parent, bevel):
    item.name = name
    item.parent = parent
    item.data.materials.append(mat)
    if bevel:
        mod = item.modifiers.new('Machined edge', 'BEVEL')
        mod.width = bevel
        mod.segments = 2
        mod = item.modifiers.new('Panel normals', 'WEIGHTED_NORMAL')
        mod.keep_sharp = True
    return item


def box(name, point, size, mat, parent=None, bevel=0.009, pitch=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=coords(point))
    item = bpy.context.object
    x, y, z = size
    item.scale = (x, z, y)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    item.rotation_euler.x = radians(pitch)
    return finish(item, name, mat, parent, bevel)


def cylinder(name, start, end, radius, mat, parent=None, radius_top=None, verts=16):
    start, end = Vector(coords(start)), Vector(coords(end))
    direction = end - start
    bpy.ops.mesh.primitive_cone_add(
        vertices=verts, radius1=radius,
        radius2=radius if radius_top is None else radius_top,
        depth=direction.length, location=(start + end) / 2,
    )
    item = bpy.context.object
    item.rotation_euler = direction.to_track_quat('Z', 'Y').to_euler()
    for face in item.data.polygons:
        if len(face.vertices) == 4:
            face.use_smooth = True
    return finish(item, name, mat, parent, 0)


def capsule(name, point, size, mat, parent=None, pitch=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=coords(point))
    item = bpy.context.object
    x, y, z = size
    item.scale = (x / 2, z / 2, y / 2)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    item.rotation_euler.x = radians(pitch)
    for face in item.data.polygons:
        face.use_smooth = True
    return finish(item, name, mat, parent, 0)


def plate(name, profile, front_z, depth, mat, parent, bevel=0.013):
    verts = [coords((x, y, z)) for z in (front_z, front_z - depth) for x, y in profile]
    count = len(profile)
    faces = [tuple(range(count)), tuple(reversed(range(count, 2 * count)))]
    faces += [(i, i + count, (i + 1) % count + count, (i + 1) % count) for i in range(count)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    item = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(item)
    return finish(item, name, mat, parent, bevel)


def chamfer_rect(name, x, y, width, height, z, depth, mat, parent, corner=.065):
    left, right = x - width / 2, x + width / 2
    bottom, top = y - height / 2, y + height / 2
    return plate(name, [(left + corner, bottom), (right - corner, bottom),
                        (right, bottom + corner), (right, top - corner),
                        (right - corner, top), (left + corner, top),
                        (left, top - corner), (left, bottom + corner)], z, depth, mat, parent)


def trace(name, a, b, mat, parent, radius=.013):
    cylinder(name, a, b, radius, mat, parent, verts=8)


def build_structure(m, station):
    box('Footwell', (0, .12, -.62), (2.66, .13, 3.0), m['body'], station, .035)
    box('Floor insert', (0, .19, -.53), (1.20, .035, 1.69), m['black'], station)
    for index in range(9):
        box('Floor traction', (0, .216, -1.22 + index * .14), (1.12, .018, .025), m['edge'], station, .003)

    chamfer_rect('Monitor bulkhead', 0, 1.64, 3.60, 1.52, -1.81, .13, m['body'], station, .20)
    chamfer_rect('Monitor face', 0, 1.68, 2.94, 1.22, -1.72, .12, m['shell'], station, .11)
    chamfer_rect('Recessed display well', 0, 1.69, 2.76, 1.008, -1.691, .037, m['black'], station, .035)
    box('Upper instrument brow', (0, 2.226, -1.64), (2.89, .072, .24), m['dark'], station, .021)
    box('Lower instrument trim', (0, 1.155, -1.65), (2.86, .048, .15), m['edge'], station)
    box('Overhead armored shell', (0, 2.45, -.38), (3.19, .15, 2.82), m['dark'], station, .045)
    box('Overhead equipment spine', (0, 2.345, -.74), (.724, .104, 1.88), m['body'], station, .031)
    box('Overhead lamp face', (0, 2.288, -.86), (.483, .012, 1.16), m['dark'], station, .019)
    box('Rear pressure wall', (0, 1.32, .96), (3.04, 2.24, .18), m['dark'], station, .034)
    box('Forward footwell shield', (0, .677, -1.673), (2.85, .936, .118), m['dark'], station, .026)
    for side in (-1, 1):
        box('Pressure hull interior', (side * 1.62, 1.28, -.496), (.192, 2.36, 3.22), m['dark'], station, .058)
        box('Pressure hull rib', (side * 1.48, 1.44, -.58), (.142, 1.63, .19), m['body'], station, .035)
        box('Side equipment bay', (side * 1.472, 1.42, -.65), (.090, .638, .85), m['body'], station, .046)
        box('Side equipment inset', (side * 1.406, 1.435, -.674), (.067, .545, .746), m['black'], station, .030)
        for row in range(3):
            z = -.895 + .218 * row
            box('Side equipment shield', (side * 1.374, 1.44, z), (.078, .451, .169), m['dark'], station, .026)
            box('Side equipment strip', (side * 1.328, 1.554, z), (.017, .022, .101), m['blue'] if row == 0 else m['edge'], station, .004)
            box('Side equipment led', (side * 1.328, 1.490, z), (.017, .024, .024), m['amber'], station, .004)
        trace('Pressure rib shadow edge', (side * 1.403, 1.15, -1.30), (side * 1.403, 1.97, -1.30), m['edge'], station, .013)
        trace('Overhead lamp strip', (side * .217, 2.278, -1.32), (side * .217, 2.278, -.395), m['blue'], station, .009)
        plate('Window armored pillar', [(side * x, y) for x, y in ((1.33, 1.1), (1.57, 1.10), (1.84, 2.19), (1.63, 2.42), (1.47, 2.37))][::side], -1.52, .12, m['dark'], station, .032)
        for x in (1.38, 1.58):
            trace('Rib edge', (side * x, 1.22, -1.49), (side * (x + .22), 2.25, -1.49), m['edge'], station, .019)
        trace('Monitor rail light', (side * .89, 2.218, -1.50), (side * 1.33, 2.218, -1.50), m['blue'], station, .010)
        for index in range(5):
            x = side * (1.02 + .063 * index)
            box('Monitor lamp', (x, 1.154, -1.564), (.037, .017, .014), m['amber'] if index == 4 else m['blue'], station, .002)
        box('Lateral undercut skin', (side * 1.33, .91, -.16), (.17, .74, 2.59), m['body'], station, .045)
        box('Lateral console skin', (side * .98, .75, -.57), (.59, .31, 1.49), m['dark'], station, .039)
        box('Lateral console rim', (side * .98, .923, -.61), (.547, .09, 1.40), m['edge'], station, .026)
        box('Lateral console cap', (side * .98, .967, -.61), (.492, .044, 1.34), m['body'], station, .022)
        for index in range(5):
            box('Cooling slots', (side * 1.08, .992, -.97 + index * .068), (.213, .015, .025), m['black'], station, .004)
        for index in range(4):
            x = side * (.82 + index * .095)
            box('Switch socket', (x, 1.002, -.51), (.068, .022, .064), m['black'], station)
            box('Switch', (x, 1.027, -.51), (.034, .043, .037), m['shell'], station, .005, 13 if index > 1 else -10)
            box('Toggle lamp', (x, 1.015, -.421), (.031, .010, .029), m['amber'] if index == 2 else m['blue'], station, .003)
            box('Warning decal', (x, .992, -.299), (.037, .005, .018), m['amber'], station, .001)
        trace('Side rail', (side * 1.27, 1.027, .14), (side * 1.27, 1.027, -1.32), m['edge'], station, .022)
        trace('Overhead rib', (side * 1.36, 2.14, -1.58), (side * 1.12, 2.42, .47), m['dark'], station, .043)
        trace('Overhead guide', (side * 1.32, 2.18, -1.22), (side * 1.25, 2.28, -.47), m['blue'], station, .012)

    box('Console lower bridge', (0, .65, -.99), (.94, .27, .59), m['dark'], station, .041, -9)
    box('Console mounting shell', (0, .949, -.88), (.84, .285, .26), m['body'], station, .039)
    chamfer_rect('Multi-function display bezel', 0, 1.005, .68, .333, -.727, .069, m['edge'], station, .048)
    chamfer_rect('Multi-function display inset', 0, 1.008, .60, .282, -.713, .029, m['black'], station, .034)
    for index in range(5):
        box('Menu tab', (-.208 + index * .103, .822, -.703), (.065, .024, .019), m['shell'], station, .004)
    chamfer_rect('Bridge utility block', 0, .695, .39, .169, -.698, .050, m['black'], station, .029)
    for index in range(5):
        box('Routed bridge vent', (-.141 + index * .069, .694, -.679), (.031, .085, .015), m['edge'], station, .004)
    chamfer_rect('Confirm switch guard', .397, 1.037, .113, .113, -.672, .073, m['amber'], station, .023)
    chamfer_rect('Confirm switch socket', .397, 1.037, .077, .075, -.653, .041, m['black'], station, .009)
    box('Pedal carriage', (0, .305, -1.003), (.82, .16, .31), m['body'], station, .027)
    for side in (-1, 1):
        cylinder('Pedal actuator', (side * .25, .30, -.90), (side * .25, .36, -1.14), .039, m['edge'], station)
        box('Hand-control pedestal', (side * .451, .479, -.187), (.228, .593, .255), m['body'], station, .035)
        cylinder('Hand control mount', (side * .451, .746, -.185), (side * .451, .893, -.185), .113, m['black'], station)
        for layer in range(3):
            y = .868 + .016 * layer
            cylinder('Rubber gaiter', (side * .451, y, -.185), (side * .451, y + .015, -.185), .088 - .014 * layer, m['dark'], station, verts=16)

    box('Seat pedestal', (0, .338, .45), (.605, .26, .62), m['body'], station, .040)
    box('Seat pan', (0, .58, .34), (.59, .153, .62), m['dark'], station, .038)
    box('Seat cushion', (0, .658, .32), (.518, .115, .565), m['cloth'], station, .065)
    box('Seat back shell', (0, 1.10, .618), (.60, .98, .192), m['body'], station, .063, -8)
    box('Seat back padding', (0, 1.10, .511), (.480, .87, .15), m['cloth'], station, .046, -8)
    box('Head restraint', (0, 1.668, .673), (.405, .278, .137), m['cloth'], station, .062, -8)
    for side in (-1, 1):
        box('Seat rail', (side * .338, .455, .310), (.078, .092, .74), m['edge'], station)
        box('Hip restraint', (side * .324, .759, .315), (.157, .167, .556), m['cloth'], station, .041)
        box('Shoulder restraint', (side * .31, 1.35, .62), (.13, .31, .21), m['dark'], station, .032)


def build_controls(m, rig):
    for side, label in ((-1, 'L'), (1, 'R')):
        stick = empty('Stick' + label, (side * .451, .885, -.185), rig)
        cylinder('Stick actuator stem', (0, .015, 0), (0, .181, 0), .026, m['edge'], stick)
        cylinder('Ribbed grip', (0, .208, 0), (0, .333, 0), .034, m['dark'], stick, .039)
        for index in range(4):
            y = .213 + index * .027
            cylinder('Grip ring', (0, y, 0), (0, y + .006, 0), .038, m['black'], stick)
        box('Thumb switch crown', (-side * .018, .322, .002), (.071, .057, .070), m['body'], stick, .015)
        box('Thumb switch', (-side * .030, .353, -.002), (.028, .014, .035), m['amber'], stick, .005)
        box('Trigger', (0, .295, -.041), (.039, .046, .026), m['shell'], stick, .008, -12)
        pad = empty('Pedal' + label, (side * .25, .38, -.82), rig)
        box('Pedal metal frame', (0, .055, 0), (.184, .206, .064), m['edge'], pad, .017, -21)
        box('Pedal grip rubber', (0, .055, .032), (.145, .175, .031), m['dark'], pad, .019, -21)
        for index in range(5):
            box('Pedal contact rib', (0, -.008 + .031 * index, .071 - .012 * index), (.119, .010, .021), m['shell'], pad, .002, -21)
    key = empty('ConfirmKey', (.397, 1.037, -.642), rig)
    chamfer_rect('Confirm button', 0, 0, .062, .056, .013, .027, m['key'], key, .008)


def build_pilot(m, rig):
    torso = empty('Torso', (0, .695, .351), rig)
    capsule('Flight suit torso', (0, .39, .013), (.53, .72, .411), m['pilot'], torso, -8)
    capsule('Collar', (0, .69, -.001), (.256, .101, .218), m['dark'], torso)
    capsule('Chest insulation', (0, .431, -.157), (.404, .375, .108), m['cloth'], torso)
    capsule('Hip padding', (0, .097, -.032), (.452, .248, .380), m['pilot'], torso)
    for side in (-1, 1):
        trace('Harness main', (side * .172, .656, -.10), (side * .124, .171, -.198), m['belt'], torso, .027)
        box('Harness adjuster', (side * .133, .391, -.214), (.066, .119, .028), m['edge'], torso, .008)
        capsule('Harness shoulder anchor', (side * .155, .623, -.101), (.115, .145, .071), m['belt'], torso, -22)
    box('Harness clasp', (0, .214, -.205), (.169, .065, .044), m['amber'], torso, .010)
    helmet = empty('Helmet', (0, .863, -.014), torso)
    capsule('Helmet shell', (0, 0, .013), (.276, .326, .286), m['shell'], helmet)
    box('Visor gasket', (0, .012, -.102), (.264, .127, .113), m['dark'], helmet, .040, 4)
    capsule('Visor side profile', (0, .014, -.119), (.250, .094, .102), m['black'], helmet)
    box('Breathing regulator', (0, -.079, -.092), (.168, .073, .113), m['dark'], helmet, .033, -10)
    for index in range(3):
        box('Respirator vent', (-.035 + index * .034, -.079, -.153), (.019, .034, .008), m['edge'], helmet, .003)
    for side in (-1, 1):
        cylinder('Helmet communications', (side * .115, -.002, .025), (side * .149, -.002, .025), .044, m['amber'], helmet)
        trace('Helmet guide', (side * .077, .077, -.133), (side * .105, .061, -.117), m['blue'], helmet, .004)
    # Arm and leg geometry is built in bone space, along local +Y.
    upper = empty('UpperArmMesh', parent=rig)
    capsule('Upper sleeve volume', (0, .139, 0), (.151, .338, .142), m['pilot'], upper)
    capsule('Shoulder webbing', (0, .041, .014), (.170, .141, .164), m['cloth'], upper)
    for y in (.147, .199, .244):
        cylinder('Sleeve piping', (0, y, 0), (0, y + .009, 0), .067, m['belt'], upper)
    lower = empty('LowerArmMesh', parent=rig)
    capsule('Forearm sleeve volume', (0, .145, 0), (.116, .314, .108), m['pilot'], lower)
    capsule('Elbow pad', (0, .017, .006), (.128, .111, .116), m['pilot'], lower)
    box('Forearm protector', (0, .158, .036), (.103, .148, .055), m['cloth'], lower, .025)
    cylinder('Wrist gauntlet', (0, .233, 0), (0, .312, 0), .053, m['belt'], lower, .044)
    box('Wrist locator', (0, .257, .044), (.053, .025, .014), m['amber'], lower, .004)
    palm = empty('PalmMesh', parent=rig)
    box('Glove palm', (0, .034, -.018), (.087, .094, .047), m['glove'], palm, .019)
    box('Glove dorsal panel', (0, .041, .005), (.067, .072, .018), m['cloth'], palm, .010)
    for y in (.020, .046):
        box('Glove closure seam', (0, y, .016), (.052, .008, .006), m['amber'], palm, .002)
    finger = empty('FingerMesh', parent=rig)
    capsule('Finger segment', (0, .0175, 0), (.0185, .052, .019), m['glove'], finger)
    capsule('Finger pad', (0, .0170, .007), (.0155, .035, .012), m['cloth'], finger)
    thigh = empty('ThighMesh', parent=rig)
    capsule('Thigh', (0, .202, 0), (.198, .515, .218), m['pilot'], thigh)
    box('Thigh pad', (0, .221, .081), (.148, .235, .080), m['cloth'], thigh, .043)
    calf = empty('CalfMesh', parent=rig)
    capsule('Lower leg', (0, .20, 0), (.135, .482, .128), m['pilot'], calf)
    capsule('Knee cushion', (0, .017, .009), (.165, .166, .142), m['dark'], calf)
    boot = empty('BootMesh', parent=rig)
    box('Boot sole', (0, -.025, -.027), (.138, .045, .226), m['black'], boot, .018, -6)
    box('Boot upper', (0, .020, -.037), (.128, .087, .204), m['cloth'], boot, .032, -6)
    for index in range(3):
        box('Boot seam', (0, .068 - index * .004, -.052 - index * .023), (.10, .012, .011), m['belt'], boot, .004)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = {
        'body': material('Slate painted aluminum', (.075, .150, .206), .47),
        'dark': material('Obsidian baked enamel', (.037, .068, .085), .36),
        'black': material('Recess rubber', (.011, .017, .021), .06, .79),
        'edge': material('Ceramic-coated hard edge', (.233, .315, .367), .51, .41),
        'shell': material('Titanium enclosure', (.272, .359, .404), .41),
        'cloth': material('Technical fabric', (.081, .118, .126), 0, .84),
        'pilot': material('Petrol flight suit', (.100, .205, .221), .02, .78),
        'glove': material('Graphite suede glove', (.094, .148, .153), .04, .79),
        'belt': material('Harness webbing', (.36, .270, .132), .05, .9),
        'amber': material('Safety amber', (.995, .342, .044), .07, .48, .20),
        'key': material('Pulsed amber key', (1, .385, .056), .07, .36, .75),
        'blue': material('Cerulean guide lamp', (.078, .494, .674), .13, .32, 1.24),
    }
    root = empty('PilotStation')
    build_structure(materials, empty('Station', parent=root))
    rig = empty('MovingParts', parent=root)
    build_controls(materials, rig)
    build_pilot(materials, rig)

    for path in (SOURCE, OUTPUT, GAME):
        path.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE))
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT), export_format='GLB', export_apply=True,
        export_cameras=False, export_lights=False,
    )
    shutil.copyfile(OUTPUT, GAME)


if __name__ == '__main__':
    main()
