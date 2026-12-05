"""Assemble the manufacturer's link meshes, then photograph the posed assembly in orthographic views."""
import bpy
import json
import math
import os
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from mathutils import Matrix, Vector, Euler
from bpy_extras.object_utils import world_to_camera_view

HERE = Path(__file__).resolve().parent
SOURCE = Path(os.environ.get("OP3_DESCRIPTION", "."))
OUT = HERE / "passes"
OUT.mkdir(exist_ok=True)
scene = bpy.context.scene
ids = {}
def vector(el, name):
    return Vector(tuple(-math.pi/2 if n == "${-pi*0.5}" else float(n) for n in el.get(name).split()))

def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    urdf = SOURCE / "urdf"
    macros = ET.parse(urdf / "robotis_op3.visuals.xacro").getroot()
    meshes = {e.get("name")[12:]: Path(e.find(".//mesh").get("filename")).name
              for e in macros if e.find(".//mesh") is not None}
    transforms = {"body_link": Matrix.Identity(4)}
    angles = {"r_sho_roll": -46, "l_sho_roll": 66, "r_el": 50, "l_el": -23,
              "r_sho_pitch": -30, "l_sho_pitch": 12, "head_pan": -14,
              "r_hip_pitch": 7,"r_knee": -12,"r_ank_pitch": 5}
    for source in sorted(urdf.glob("*.structure.*.xacro")):
        for joint in ET.parse(source).iter("joint"):
            parent = joint.find("parent").get("link").replace("${parent}", "body_link")
            origin = joint.find("origin")
            local = Matrix.Translation(vector(origin,"xyz")) @ Euler(vector(origin,"rpy")).to_matrix().to_4x4()
            axis = joint.find("axis")
            if axis is not None:
                local @= Matrix.Rotation(math.radians(angles.get(joint.get("name"),0)),4,vector(axis,"xyz"))
            transforms[joint.find("child").get("link")] = transforms[parent] @ local
    for index,(link,t) in enumerate(transforms.items(),1):
        if link not in meshes: continue
        bpy.ops.wm.stl_import(filepath=str(SOURCE/"meshes"/meshes[link]))
        ob=bpy.context.object
        ob.data.transform(Matrix.Scale(.001,4))
        ob.name=link
        ob.matrix_world=t
        ob["id"]=index
        ob["file"]=meshes[link]
        # Store the complete posed transform so each view starts from the same assembly.
        ob["origin_pose"]=[v for row in t for v in row]
        if link in ("body_link","r_sho_roll_link","r_el_link"):
            pieces=sorted((SOURCE/"study-shells").glob(Path(meshes[link]).stem+"-*.stl"))
            if not pieces: raise RuntimeError("Run split_source.py before assembling the master")
            for rank,piece in enumerate(pieces):
                bpy.ops.wm.stl_import(filepath=str(piece))
                part=bpy.context.object
                part.data.transform(Matrix.Scale(.001,4))
                part.matrix_world=t
                part.name=f"{link}-island-{rank:02}"
                part["origin_pose"]=list(ob["origin_pose"])
                part["file"]=meshes[link]
                part["parent_link"]=link
                part["rank"]=rank
                part["id"]=(40 if link=="body_link" else 76 if link=="r_sho_roll_link" else 86)+rank
                part.hide_render=True
                part.hide_set(True)
    bpy.ops.object.camera_add()
    scene.camera=bpy.context.object
    scene.camera.data.type="ORTHO"
    scene.camera.data.clip_start=.001
    scene.render.engine="BLENDER_WORKBENCH"
    scene.render.film_transparent=True
    scene.render.image_settings.color_mode="RGBA"
    scene.view_settings.view_transform="Standard"
    scene.render.resolution_percentage=100
    scene.render.dither_intensity=0
    scene.display.render_aa="8"
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/"OP3.blend"),compress=True)

def photograph():
    scene=bpy.context.scene
    cam=scene.camera
    sh=scene.display.shading
    items=[o for o in scene.objects if "id" in o]
    views=[("elevation",(1,0,.005),"whole"),("oblique",(.84,-.62,.23),"whole"),
           ("structure",(.84,-.62,.23),"open"),("arm",(.8,-.72,.37),"arm"),
           ("exploded",(.8,-.72,.37),"explode"),("cutaway",(.84,-.62,.23),"cut"),
           ("links-detail",(-.64,-.84,.40),"islands"),("links-profile",(.21,-.96,.27),"islands")]
    metadata={}
    for label,direction,mode in views:
        for ob in items:
            t=ob["origin_pose"]
            ob.matrix_world=Matrix([t[i:i+4] for i in range(0,16,4)])
            parent=ob.get("parent_link")
            arm=ob.name.startswith(("r_sho","r_el"))
            ob.hide_render=bool(parent) or (mode in ("arm","explode","islands") and not arm) or (mode=="open" and ob.name in ("body_link","head_tilt_link"))
            if mode=="cut":
                if ob.name=="body_link": ob.hide_render=True
                if parent=="body_link":
                    dims=ob.dimensions
                    # Keep enclosed motor bodies and the lower frame. Open the large wrap and outer plates.
                    ob.hide_render=max(dims)>.09 and (ob.bound_box[6][2]>.058)
            if mode=="islands" and arm:
                ob.hide_render=not parent and ob.name!="r_sho_pitch_link"
                if parent=="r_sho_roll_link":
                    ob.location+=Vector((.010,-.033,-.012))*(1+ob["rank"]*.43)
                if parent=="r_el_link":
                    ob.location+=Vector((.045,-.099,-.055))*(1+ob["rank"]*.4)
            ob.hide_set(ob.hide_render)
            if mode=="explode" and arm:
                rank=0 if "pitch" in ob.name else 1 if "roll" in ob.name else 2
                ob.location += Vector((.004,-.044,-.010))*rank
        bpy.context.view_layer.update()
        visible=[o for o in items if not o.hide_render]
        direction=Vector(direction).normalized()
        basis=(-direction).to_track_quat("-Z","Y").to_matrix()
        # Project actual vertices: fitting object-aligned bounding boxes wastes substantial image area.
        plane=[basis.transposed() @ (o.matrix_world @ v.co) for o in visible for v in o.data.vertices]
        lo=Vector([min(p[i] for p in plane) for i in range(3)])
        hi=Vector([max(p[i] for p in plane) for i in range(3)])
        mid=basis@((lo+hi)/2)
        cam.location=mid+direction*2
        cam.rotation_euler=basis.to_euler()
        cam.data.ortho_scale=max(hi.x-lo.x,hi.y-lo.y)*1.07
        scene.render.resolution_x=scene.render.resolution_y=1250
        bpy.context.view_layer.update()
        # Separate contact shadows, surface ridges and exact per-link coverage.
        sh.type="SOLID";sh.light="STUDIO";sh.studio_light="paint.sl"
        sh.color_type="OBJECT";sh.show_shadows=True;sh.show_cavity=True
        sh.cavity_type="BOTH";sh.curvature_ridge_factor=1.3;sh.curvature_valley_factor=1.6
        sh.show_object_outline=False;  sh.show_specular_highlight=False
        scene.view_settings.view_transform="Standard";scene.display.render_aa="8"
        for ob in visible: ob.color=(.68,.68,.68,1)
        def snap(suffix):
            scene.render.filepath=str(OUT/f"{label}-{suffix}.png")
            bpy.ops.render.render(write_still=True)
        snap("form")
        sh.light="FLAT";sh.show_shadows=False;sh.show_cavity=False
        scene.view_settings.view_transform="Raw";scene.display.render_aa="OFF"
        for ob in visible: ob.color=(ob["id"]/255,0,0,1)
        snap("links")
        metadata[label]={o.name:{"id":o["id"],"mesh":o["file"]} for o in visible}
        if label=="oblique" and "--assemble" in sys.argv:
            sh.light="STUDIO"; sh.show_shadows=True; sh.show_cavity=True
            scene.view_settings.view_transform="Standard"
            for ob in visible: ob.color=(.68,.68,.68,1)
            bpy.ops.wm.save_as_mainfile(filepath=str(HERE/"OP3.blend"),compress=True)
    (OUT/"links.json").write_text(json.dumps(metadata,indent=2))
if "--assemble" in sys.argv: build()
photograph()
