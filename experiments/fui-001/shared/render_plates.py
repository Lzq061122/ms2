"""Render the loaded, editable inspection master without rewriting its geometry or saving over it."""
import json
from pathlib import Path
import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parent / "art"

def render_views(save_master=None):
    OUT.mkdir(exist_ok=True)
    parts={o:o["region"] for o in bpy.context.scene.objects if "region" in o}
    s=bpy.context.scene
    cam=s.camera
    if cam is None or not parts:
        raise ValueError("Open the Blender inspection master before rendering its plates")
    sh=s.display.shading
    colors={"head":[220,40,40],"torso":[45,160,80],"pelvis":[40,70,200],"r_arm":[230,130,35],"l_arm":[75,205,220],"r_leg":[130,65,200],"l_leg":[220,65,160],"pack":[180,180,45]}
    colors.update({f"fin{i+1}":[45+19*i,30+10*i,125-13*i] for i in range(6)})
    (OUT/"regions.json").write_text(json.dumps(colors,indent=2)+"\n",encoding="utf8",newline="\n")
    body=set(colors)
    def camera(direction,target,scale,size):
        d=Vector(direction).normalized()
        cam.location=Vector(target)+d*34
        cam.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler()
        cam.data.ortho_scale=scale
        s.render.resolution_x,s.render.resolution_y=size
        s.render.resolution_percentage=100
    def show(groups,structure=False):
        for o,k in parts.items():
            o.hide_render=k not in groups or (structure and not o["structural"])
            o.hide_set(o.hide_render)
    def render(name):
        s.render.filepath=str(OUT/(name+".png"))
        bpy.ops.render.render(write_still=True)
    show(body)
    camera((.045,1,.035),(0,0,-.38),16.9,(720,840))
    if save_master:
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(save_master),compress=True)
    render("front")
    show(body,True)
    render("frame")
    show(body)
    for name,d in [("back",(-.11,-1,.07)),("side",(1,.06,.06))]:
        camera(d,(0,0,-.38),16.9,(720,840))
        render(name)
    for name,group,direction in [("arm","r_arm",(1.25,1,.36)),("rifle","rifle",(1,-.20,.20)),("shield","shield",(.34,1,.18)),("launcher","launcher",(.12,1,.18)),("fin","fin",(.46,1,.19))]:
        show({group})
        bpy.context.view_layer.update()
        pts=[o.matrix_world@Vector(p) for o,k in parts.items() if k==group for p in o.bound_box]
        middle=(Vector(tuple(min(p[j] for p in pts) for j in range(3)))+Vector(tuple(max(p[j] for p in pts) for j in range(3))))*.5
        camera(direction,middle,1,(640,640))
        rot=cam.rotation_euler.to_matrix().inverted()
        plane=[rot@(p-middle) for p in pts]
        cam.data.ortho_scale=2.08*max(max(abs(p.x),abs(p.y)) for p in plane)
        render(name)
    # Flat unlit values with no edge antialiasing give an exact per-pixel picking pass.
    sh.light="FLAT"
    sh.color_type="OBJECT"
    sh.show_shadows=sh.show_cavity=sh.show_object_outline=False
    s.display.render_aa="OFF"
    s.view_settings.view_transform="Raw"
    for o,k in parts.items():
        o.color=tuple(v/255 for v in colors.get(k,[0,0,0]))+(1,)
    show(body)
    camera((.045,1,.035),(0,0,-.38),16.9,(720,840))
    render("front_id")
    show(body,True)
    render("frame_id")

if __name__ == "__main__":
    render_views()
