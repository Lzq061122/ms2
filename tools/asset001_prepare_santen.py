"""Prepare the locally obtained さんてん RX-93 for the Godot flight sample.

Blender arguments after -- are the imported .blend and a private output folder.
The source is the full-equipment PMD imported at scale 1 with MMD Tools.
"""
import json
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

CENTER_Z = 12.0
SIDES = [("左", "L"), ("右", "R")]
RENAMES = {"上半身": "Chassis", "頭": "Visor", "ライフル": "Emitter"}
for jp, en in SIDES:
    for source_name, role in (("腕", "UpperArm"), ("ひじ", "ForeArm"), ("手首", "Hand"),
                              ("足", "Thigh"), ("ひざ", "Shin"), ("足首", "Foot")):
        RENAMES[jp + source_name] = f"{role}_{en}"


def engine_vector(vector):
    return [-vector.x, vector.z, vector.y]


def engine_point(vector):
    point = engine_vector(vector)
    point[1] -= CENTER_Z
    return point


def main(source, output, sortie=False):
    bpy.ops.wm.open_mainfile(filepath=str(source), use_scripts=False)
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    body = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    bone_groups = {g.index: g.name for g in body.vertex_groups if g.name in rig.data.bones}
    owner = [bone_groups[max((g for g in v.groups if g.group in bone_groups),
                             key=lambda group: group.weight).group] for v in body.data.vertices]
    profile = measure_profile(body, rig, owner)
    body.shape_key_clear()

    detached = {"サーベル", "サーベル鍔", "サーベルB1", "サーベルB2", "予備サーベル", "予備サーベルB",
                "バズーカ", "バズーカ握り", "(納)バズーカ", "(納)バズーカ握り"}
    if sortie:
        detached -= {"(納)バズーカ", "(納)バズーカ握り"}
    rig.data.pose_position = "REST"
    funnel_origins = [side + "FF" + n for side, n in [
        ("左","１"),("右","１"),("左","２"),("右","２"),("左","３"),("右","３")]]
    equipment = {}
    for i, name in enumerate(funnel_origins):
        bone = rig.data.bones[name]
        # Six detached units in the source layout; stow them on the left fan rail.
        target = Vector((2.2 + .69*i, 3.95 + .38*i, 14.46 + .74*i))
        yaw = Matrix.Rotation(-.50, 3, "Z")
        equipment[name] = (bone.head_local.copy(), target, yaw, "ランドセル")
    shield = rig.data.bones["シールド"].head_local.copy()
    shield_basis = Matrix.Rotation(1.5707963, 3, "Z") @ Matrix.Rotation(-1.5707963, 3, "Y")
    equipment["シールド"] = (shield, Vector((7.2, .10, 20.20)), shield_basis, "シールド")

    by_destination = {}
    for node, (origin, goal, rot, target) in equipment.items():
        matching = [bone.name for bone in rig.data.bones
                    if bone.name == node
                    or (node == "シールド" and bone.name.startswith("シールドミサイル"))
                    or (node != "シールド" and bone.name.startswith(node))]
        for name in matching:
            by_destination[name] = (origin, goal, rot, target)
    pending = {}
    for i, v in enumerate(body.data.vertices):
        info = by_destination.get(owner[i])
        if info:
            origin, goal, rot, dest = info
            v.co = goal + rot @ (v.co - origin)
            pending[i] = owner[i] if sortie and dest == "ランドセル" else dest
    for index, dest in pending.items():
        for g in list(body.data.vertices[index].groups):
            body.vertex_groups[g.group].remove([index])
        body.vertex_groups[dest].add([index], 1.0, "REPLACE")

    # Remove the old emitter meshes and reference-only accessories from the ship skin.
    discarded = {i for i, name in enumerate(owner) if name in detached}
    helper_materials = {9, 10, 11, 12, 24, 25, 26}
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.delete(bm, geom=[face for face in bm.faces
        if face.material_index in helper_materials or all(v.index in discarded for v in face.verts)],
        context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(body.data)
    bm.free()

    # Convert the source +Y-back coordinates to the project's +Y-forward convention.
    reframe = Matrix.Rotation(3.141592653589793, 4, "Z")
    reframe.translation = Vector((0, 0, -CENTER_Z))
    for obj in (rig, body):
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = reframe @ world
    bpy.ops.object.select_all(action="DESELECT")
    for obj in (rig, body):
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for pbone in rig.pose.bones:
        for constraint in list(pbone.constraints):
            pbone.constraints.remove(constraint)
        pbone.matrix_basis.identity()
    rig.animation_data_clear()
    rig.data.pose_position = "POSE"
    bpy.ops.object.mode_set(mode="EDIT")
    if sortie:
        # Rebase the existing wing hinges with their skins. Leave the six roots
        # attached to the pack so ordinary flight needs no per-frame correction.
        for name in funnel_origins:
            origin, goal, rot, _ = equipment[name]
            for bone in rig.data.edit_bones:
                if bone.name.startswith(name):
                    bone.use_connect = False
                    for prop in ("head", "tail"):
                        point = getattr(bone, prop)
                        original = reframe.inverted() @ point
                        setattr(bone, prop, reframe @ (goal + rot @ (original - origin)))
    # Retain the shield as one rigid assembly on a pivot at its inner bracket.
    shield_joint = rig.data.edit_bones["シールド"]
    shield_joint.use_connect = False
    shield_joint.parent = rig.data.edit_bones["左ひじ"]
    shield_joint.head = Vector((-7.2, -0.94, 8.2))
    shield_joint.tail = shield_joint.head + Vector((-1.0, 0, 0))
    rig.data.edit_bones["ライフル"].parent = rig.data.edit_bones["上半身"]
    rig.data.edit_bones["ライフル"].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for jp, en in RENAMES.items():
        rig.data.bones[jp].name = en
        if (group := body.vertex_groups.get(jp)) is not None:
            group.name = en

    body.name = "RX-93 hull and equipment"
    rig.name = "RX-93 articulated rig"
    body.parent = rig
    for index, old in enumerate(list(body.data.materials)):
        body.data.materials[index] = material_for(index, old)
    profile["finger_names"] = {
        side: [[f"{jp}{digit}{n}" for n in ("１","２","３") if f"{jp}{digit}{n}" in rig.data.bones]
               for digit in ("親指","人指","中指","薬指","小指")] for jp,side in SIDES
    }

    bpy.context.view_layer.update()
    output.mkdir(parents=True, exist_ok=True)
    if not sortie:
        (output/"profile.json").write_text(json.dumps(profile,ensure_ascii=False,indent=2),encoding="utf-8")
    bpy.ops.export_scene.gltf(filepath=str(output/"model.glb"), export_format="GLB",
                             use_selection=True, export_animations=False, export_morph=False)
    bpy.ops.wm.save_as_mainfile(filepath=str(output.parents[1]/"sortie-rig.blend" if sortie else source.parent/"prepared.blend"))


def measure_profile(body, rig, owner):
    # The author included collapsed exhaust meshes. Their rest centers and extended axes
    # locate the outlets even when the visible ring is part of a larger mesh.
    specs = [
        ("ランドセル", "左上バーニア", 145000, .40, 4.7),
        ("ランドセル", "右上バーニア", 145000, .40, 4.7),
        ("ランドセル", "左下バーニア", 145000, .40, 4.7),
        ("ランドセル", "右下バーニア", 145000, .40, 4.7),
        ("左肩", "バーニア肩左1", 142000, .26, 3.4),
        ("右肩", "バーニア肩右1", 142000, .26, 3.4),
        ("左肩", "バーニア肩左2", 62000, .21, 2.6),
        ("右肩", "バーニア肩右2", 62000, .21, 2.6),
        ("足後方", "左ひざ", 152000, .41, 3.2),
        ("足後方", "右ひざ", 152000, .41, 3.2),
        ("足靴底", "左足首", 105000, .37, 3.2),
        ("足靴底", "右足首", 105000, .37, 3.2),
        ("足前方", "左ひざ", 92500, .31, 2.9),
        ("足前方", "右ひざ", 92500, .31, 2.9),
    ]
    outlets = []
    for i, (shape, owner_bone, capacity, radius, length) in enumerate(specs):
        key = body.data.shape_keys.key_blocks[shape]
        far = sorted(((key.data[v.index].co - v.co).length, v.index)
                     for v in body.data.vertices if owner[v.index] == owner_bone)[-30:]
        origin = sum((body.data.vertices[j].co for _,j in far),Vector()) / len(far)
        tip = sum((key.data[j].co for _,j in far),Vector()) / len(far)
        axis = (tip - origin).normalized()
        side = -1 if origin.x < 0 else 1
        if shape == "ランドセル":
            axis = rig.data.bones[owner_bone].vector.normalized()
        elif shape in {"左肩", "右肩"}:
            axis = rig.data.bones[owner_bone].vector.normalized()
        elif shape == "足靴底":
            axis = Vector((0, 0, -1))
        elif shape == "足前方":
            axis.x = 0
        elif shape == "足後方":
            axis.x = .078 * side
        origin += axis*.04
        outlets.append(dict(id=f"RX-{i+1:02}", attachment=RENAMES.get(owner_bone, owner_bone),
                            origin=engine_point(origin), force=engine_vector(-axis.normalized()),
                            rated=capacity, opening=radius, length=length))
    rifle = rig.data.bones["ライフル"].head_local
    muzzle = rig.data.bones["ライフル銃口"].head_local
    return dict(lens=engine_point(Vector((0.0, -1.20, 21.40))),
                muzzle=engine_vector(muzzle-rifle), outlets=outlets)


def material_for(index, old):
    colors = [(.70,.73,.77), (.032,.037,.047), (.042,.061,.115), (.135,.105,.088),
              (.78,.43,.052), (.95,.66,.10), (.58,.036,.040), (.40,.43,.48), (.034,.75,.40)]
    material = bpy.data.materials.new(f"RX-93 {index + 1:02}")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    rgb = colors[index] if index < len(colors) else (.70,.73,.77)
    material.diffuse_color = (*rgb, 1.0)
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = .23
    bsdf.inputs["Roughness"].default_value = .43
    if index == 8:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 1.2
    if 13 <= index <= 23:
        image = next((n.image for n in old.node_tree.nodes if n.type=="TEX_IMAGE"
                      and n.image and n.image.name.lower().endswith(".png")), None)
        if image:
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = image
            material.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
            material.node_tree.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    return material


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--")+1:]
    main(Path(args[0]).resolve(), Path(args[1]).resolve(), "--sortie" in args[2:])
