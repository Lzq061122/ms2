"""An original sectioned rolling-element bearing demonstrator. Dimensions are drawing units."""
from pathlib import Path
import json
import math
import sys
import bpy
from mathutils import Vector, Matrix

D=Path(__file__).resolve().parent
S=160
def radii(r,a):
    return r(a) if callable(r) else r
def lobe(a):
    return 1.18+.24*max(0,math.cos(6*(a-math.pi/6)))**3
def mesh(name,verts,faces,role):
    data=bpy.data.meshes.new(name);data.from_pydata(verts,[],faces);data.update()
    ob=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(ob)
    ob["role"]=role
    return ob
def turned(name,profile,role,start=0,end=360,steps=S):
    closed=end-start>=359.999
    count=steps if closed else steps+1;verts=[];faces=[];m=len(profile)
    for k in range(count):
        a=math.radians(start+(end-start)*k/steps)
        for rad,z in profile:
            r=radii(rad,a);verts.append((r*math.cos(a),r*math.sin(a),z))
    for k in range(steps):
        q=(k+1)%count
        for j in range(m):
            h=(j+1)%m
            faces.append((k*m+j,q*m+j,q*m+h,k*m+h))
    ob=mesh(name,verts,faces,role)
    if not closed:
        ends=(*range(m),*range((count-1)*m,count*m))
        cap=mesh("cut-"+name,[verts[i] for i in ends],[tuple(range(m)),tuple(reversed(range(m,m*2)))],"section")
        cap["belongs"]=name
    return ob
def hollow(name,ri,ro,z,h,role,start=0,end=360,ch=.025):
    out1=(lambda a:radii(ro,a)-ch) if callable(ro) else ro-ch
    return turned(name,[(ri+ch,z),(out1,z),(ro,z+ch),(ro,z+h-ch),(out1,z+h),(ri+ch,z+h),(ri,z+h-ch),(ri,z+ch)],role,start,end)
def bore(ob,x,y,z,r,depth):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=r,depth=depth,location=(x,y,z))
    cutter=bpy.context.object
    mod=ob.modifiers.new("bolt hole","BOOLEAN");mod.operation="DIFFERENCE";mod.solver="EXACT";mod.object=cutter
    bpy.context.view_layer.objects.active=ob;bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter,do_unlink=True)
def shell(name,ri,ro,z,h,role,drill=False):
    ob=hollow(name,ri,ro,z,h,role,-8,231)
    if drill:
        # Close the open shell for the boolean; cap faces receive their own overlay at rendering time.
        import bmesh
        bm=bmesh.new();bm.from_mesh(ob.data)
        boundary=[e for e in bm.edges if e.is_boundary];bmesh.ops.holes_fill(bm,edges=boundary,sides=0)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]);bm.to_mesh(ob.data);bm.free()
        for deg in (30,90,150,210):
            a=math.radians(deg);bore(ob,math.cos(a)*1.25,math.sin(a)*1.25,z+h/2,.066,h+.3)
    return ob
def make():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Back flange, outer race, inner race, rolling elements, cage, spindle and removable cover.
    shell("rear-flange",1.01,lobe,-.47,.20,"housing",True)
    shell("outer-housing",.98,1.17,-.26,.84,"housing")
    for j in range(4):shell("housing-rib-"+str(j),1.12,1.24,-.21+j*.19,.085,"rib")
    turned("outer-race",[(.922,-.12),(1.015,-.12),(1.04,-.09),(1.04,.32),(1.01,.35),(.922,.35),(.898,.31),(.94,.19),(.951,.116),(.94,.05),(.898,-.076)],"race",-8,255)
    turned("inner-race",[(.51,-.15),(.677,-.15),(.716,-.11),(.716,-.067),(.675,.025),(.66,.11),(.675,.20),(.716,.286),(.716,.32),(.678,.36),(.51,.36)],"race")
    for i in range(16):
        a=2*math.pi*i/16
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=16,radius=.144,location=(.805*math.cos(a),.805*math.sin(a),.105))
        ob=bpy.context.object;ob.name=f"ball-{i+1:02}";ob["role"]="ball"
        for f in ob.data.polygons:f.use_smooth=True
    for z in (-.055,.251):hollow("retainer-"+str(z),.755,.859,z,.025,"cage",ch=.004)
    for i in range(16):
        a=2*math.pi*(i+.5)/16
        bpy.ops.mesh.primitive_cylinder_add(vertices=12,radius=.036,depth=.33,location=(.805*math.cos(a),.805*math.sin(a),.105))
        o=bpy.context.object;o.name=f"cage-spacer-{i+1:02}";o["role"]="cage"
    shell("faceplate",.756,lobe,.60,.17,"cover",True)
    hollow("seal-ring",.60,.775,.795,.07,"seal",start=13,end=311,ch=.015)
    turned("hollow-spindle",[(.241,-.68),(.43,-.68),(.49,-.62),(.50,.39),(.566,.43),(.566,.51),(.49,.55),(.438,.58),(.438,1.04),(.397,1.09),(.24,1.09)],"spindle")
    def splines(a):return .407+.045*max(-.3,min(1,math.cos(18*a)*1.85))
    turned("splined-sleeve",[(.345,.94),(splines,.94),(splines,1.37),(.382,1.41),(.345,1.41)],"spindle",steps=288)
    for i,z in enumerate((.67,.77)):
        hollow(f"spindle-ring-{i}",.407,.461,z,.045,"seal",ch=.008)
    for i,deg in enumerate((30,90,150,210)):
        a=math.radians(deg)
        hexsocket=lambda angle:.049/math.cos((angle+math.pi/6)%(math.pi/3)-math.pi/6)
        o=turned(f"cover-socket-{i+1}",[(.024,.79),(.071,.79),(.087,.803),(.087,.864),(.079,.876),(hexsocket,.876),(hexsocket,.823),(.024,.823)],"fastener",steps=48)
        o.location.x=1.25*math.cos(a);o.location.y=1.25*math.sin(a)
    items=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    for i,o in enumerate(items,1):
        o["plate_id"]=i;o["z0"]=o.location.z
    scene=bpy.context.scene
    bpy.ops.object.camera_add();scene.camera=bpy.context.object
    scene.camera.data.type="ORTHO"
    scene.render.engine="BLENDER_WORKBENCH";scene.render.film_transparent=True
    scene.render.resolution_x=1560;scene.render.resolution_y=1160;scene.render.resolution_percentage=100
    scene.render.dither_intensity=0;scene.render.image_settings.color_mode="RGBA"
    bpy.context.preferences.filepaths.save_version=0
def render():
    scene=bpy.context.scene;sh=scene.display.shading;cam=scene.camera;out=D/"passes"
    metadata={}
    items=[o for o in scene.objects if "plate_id" in o]
    for name,explode in (("bearing-closed",False),("bearing-open",True)):
        for o in items:
            role=o["role"]; owner=o.get("belongs",o.name)
            shift=0.
            if explode:
                if owner.startswith(("faceplate","cover-socket")):shift=1.30
                if owner.startswith("seal-ring"):shift=1.80
                if role=="spindle" or owner.startswith("spindle-ring"):shift=2.19
                if owner.startswith("rear-flange"):shift=-.43
            o.location.z=o["z0"]+shift
        direction=Vector((4,-7,5.5)).normalized()
        basis=(-direction).to_track_quat("-Z","Y").to_matrix()@Matrix.Rotation(math.radians(57),3,"Z")
        bpy.context.view_layer.update()
        pts=[basis.transposed()@(o.matrix_world@v.co) for o in items for v in o.data.vertices]
        lo=Vector([min(p[i] for p in pts) for i in range(3)]);hi=Vector([max(p[i] for p in pts) for i in range(3)])
        cam.location=basis@((lo+hi)*.5)+direction*12;cam.rotation_euler=basis.to_euler()
        cam.data.ortho_scale=max(hi.x-lo.x,(hi.y-lo.y)*1560/1160)*1.06
        sh.light="STUDIO";sh.studio_light="paint.sl";sh.color_type="OBJECT";sh.show_specular_highlight=True
        sh.show_cavity=True;sh.cavity_type="BOTH";sh.curvature_ridge_factor=1.2;sh.curvature_valley_factor=1.5
        sh.show_shadows=True;scene.display.render_aa="16";scene.view_settings.view_transform="Standard"
        for ob in items:ob.color=(.55,.55,.55,1)
        if explode and "--create" in sys.argv:bpy.ops.wm.save_as_mainfile(filepath=str(D/"bearing-study.blend"),compress=True)
        for suffix in ("form","links"):
            if suffix=="links":
                sh.light="FLAT";sh.show_cavity=False;sh.show_shadows=False;sh.show_specular_highlight=False
                scene.view_settings.view_transform="Raw";scene.display.render_aa="OFF"
                for ob in items:ob.color=(ob["plate_id"]/255,0,0,1)
            scene.render.filepath=str(out/f"{name}-{suffix}.png");bpy.ops.render.render(write_still=True)
        metadata[name]={o.name:{"id":o["plate_id"],"role":o["role"]} for o in items}
    (out/"bearing-links.json").write_text(json.dumps(metadata,indent=2))
if "--create" in sys.argv:make()
render()
