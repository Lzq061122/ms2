"""Render the same editable section master under an area-light rig with physically based materials."""
import bpy
from pathlib import Path
from mathutils import Vector
D=Path(__file__).resolve().parent
scene=bpy.context.scene
materials={
    "housing":((.11,.20,.23),.68,.28),"rib":((.18,.31,.33),.76,.31),
    "race":((.45,.55,.58),.88,.19),"ball":((.67,.73,.79),.94,.13),
    "cage":((.55,.27,.085),.7,.28),"section":((.69,.30,.09),.57,.33),
    "cover":((.27,.38,.40),.72,.28),"seal":((.045,.057,.07),.18,.35),
    "spindle":((.40,.49,.54),.83,.25),"fastener":((.34,.40,.42),.82,.22)}
def material(role):
    m=bpy.data.materials.new(role);m.use_nodes=True
    base,metal,rough=materials[role];bs=m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value=(*base,1);bs.inputs["Metallic"].default_value=metal
    bs.inputs["Roughness"].default_value=rough
    return m
palette={role:material(role) for role in materials}
for o in scene.objects:
    if "role" in o:
        o.data.materials.clear();o.data.materials.append(palette[o["role"]])
def softbox(name,pos,size,energy,tint,target):
    bpy.ops.object.light_add(type="AREA",location=pos);o=bpy.context.object
    o.name=name;o.data.shape="DISK";o.data.size=size;o.data.energy=energy;o.data.color=tint
    o.rotation_euler=(Vector(target)-o.location).to_track_quat("-Z","Y").to_euler()
softbox("Large cool key",(1,-4,6),4.5,680,(.87,.94,1),(0,0,1))
softbox("Warm rim",(-4,2,4),3.5,940,(1,.84,.63),(0,0,1))
softbox("Silver strip",(4,3,2),2.7,510,(.73,.88,1),(0,0,1))
softbox("Lower bounce",(-2,-3,-2),3.7,255,(.86,.93,1),(0,0,0))
scene.world=bpy.data.worlds.new("Studio grey");scene.world.use_nodes=True
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value=(.32,.37,.4,1)
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.45
scene.render.engine="CYCLES";scene.cycles.samples=48;scene.cycles.use_denoising=False
# The file also works on CPU-only machines.
prefs=bpy.context.preferences.addons["cycles"].preferences
try:
    prefs.compute_device_type="OPTIX";prefs.get_devices()
    if any(d.type=="OPTIX" for d in prefs.devices):
        for dev in prefs.devices:dev.use=dev.type=="OPTIX"
        scene.cycles.device="GPU"
except (TypeError,RuntimeError):pass
scene.view_settings.view_transform="AgX"
scene.render.filepath=str(D/"passes/bearing-open-beauty.png")
bpy.ops.render.render(write_still=True)
