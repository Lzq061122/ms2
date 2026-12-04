"""Blender -b --python this_file. Generate the editable illustration master and passes."""
import ast
import sys
from pathlib import Path
import bpy
from mathutils import Matrix
from math import radians

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
# Reuse the project's modelling functions, without invoking its game export driver.
src = REPO / "tools/build_mech.py"
tree = ast.parse(src.read_text(encoding="utf8"))
tree.body = tree.body[:next(i for i, n in enumerate(tree.body)
                           if isinstance(n, ast.Expr) and isinstance(n.value, ast.Call)
                           and ast.unparse(n.value.func) == "bpy.ops.wm.read_factory_settings")]
model = {"__file__": str(src)}
exec(compile(tree, str(src), "exec"), model)
bpy.ops.wm.read_factory_settings(use_empty=True)
model["MATERIALS"] = {k:model["material"](k, *v) for k,v in model["PALETTE"].items()}
parts = {}
bones = model["PIECES"]
for build, default in [("torso","torso"),("backpack","pack"),("limbs",""),("rifle","rifle")]:
    before = set(bpy.data.objects)
    model[build]()
    for bone, objects in bones.items():
        for obj in set(objects)-before:
            if default == "torso":
                region = {"Visor":"head","Pelvis":"pelvis"}.get(bone,"torso")
            elif default:
                region = default
            else:
                region = bone[-1].lower() + ("_arm" if bone.startswith(("UpperArm","ForeArm","Hand")) else "_leg")
            parts[obj] = region

sys.path.insert(0,str(HERE))
from inspection_fittings import fit
fit(model, parts)

# Three original unscaled service symbols. Their geometry exists only in this display study.
armor, cyl = model["armor"], model["cylinder"]
def plate(key, name, center, size, mat, top=1.0, bottom=1.0, lean=(0,0)):
    obj = armor(key,name,center,size,mat,top,bottom,lean)
    parts[obj]=key
def tube(key,name,a,b,r,mat):
    parts[cyl(key,name,a,b,r,mat,12)] = key
plate("shield","Shield central spine",(0,0,0),(0.8,4.3,0.45),"graphite",.85,.50)
for s in [-1,1]:
    plate("shield","Shield wing",(s*.51,.24,0),(1.08,3.65,.32),"shell",1.12,.3,(s*.11,0))
    plate("shield","Inset rib",(s*.48,.38,-.17),(.15,2.65,.12),"slate",1,.35)
plate("shield","Shield serial band",(0,.84,-.22),(1.52,.21,.10),"brass")
tube("launcher","Sealed test canister",(-2.4,0,0),(2.2,0,0),.41,"slate")
for x in [-2.35,-1.94,-.3,.35,1.54,2]:
    tube("launcher","Retaining band",(x,0,0),(x+.14,0,0),.47,"steel")
plate("launcher","Identification block",(-.15,.35,0),(1.75,.31,.68),"shell")
plate("launcher","Interface key",(-.2,-.46,0),(.47,.50,.34),"brass")
plate("fin","Remote service unit",(.0,0,0),(.76,3.55,.47),"graphite",.73,.56)
for s in [-1,1]:
    plate("fin","Deployable vane",(s*.32,.17,-.07),(.32,3.35,.46),"shell",.92,.46,(s*.14,0))
plate("fin","Service bus",(0,.23,-.245),(.28,2.40,.15),"slate")
for y in [-.81,.80,1.08]:
    plate("fin","Dock indexing stripe",(0,y,-.30),(.64,.12,.12),"brass")
# Six linked devices fold back into the port-side service cradle. Unequal tip
# heights keep their six IDs visible to the frontal inspection camera.
bpy.context.view_layer.update()
prototype=[o for o,k in parts.items() if k=="fin"]
tube("pack","Remote rack cradle",(-1.25,3.42,1.87),(-3.31,2.97,1.83),.28,"steel")
for i in range(6):
    transform=(Matrix.Translation((-2.03-.46*i,-1.83-.19*i,5.37-.28*i))
               @ Matrix.Rotation(radians(-4.0-3.6*i),4,"Y")
               @ Matrix.Diagonal((.77,1.0,1.19,1.0)))
    for source in prototype:
        obj=source.copy()
        obj.name=f"Unit {i+1:02d} {source.name}"
        bpy.context.collection.objects.link(obj)
        obj.matrix_world=transform@source.matrix_world
        parts[obj]=f"fin{i+1}"
for o, k in parts.items():
    o["region"] = k
    o["structural"] = o.data.materials[0].name in {"frame","graphite","steel","glass","signal"}
    col = bpy.data.collections.get(k)
    if not col:
        col = bpy.data.collections.new(k)
        bpy.context.scene.collection.children.link(col)
    for c in list(o.users_collection): c.objects.unlink(o)
    col.objects.link(o)

s=bpy.context.scene
s.render.engine="BLENDER_WORKBENCH"
s.render.film_transparent=True
s.render.dither_intensity=0
s.render.image_settings.color_mode="RGBA"
s.render.image_settings.file_format="PNG"
s.view_settings.view_transform="Standard"
s.display.render_aa="16"
sh=s.display.shading
sh.light="STUDIO"
sh.studio_light="paint.sl"
sh.color_type="MATERIAL"
sh.show_shadows=True
sh.show_cavity=True
sh.cavity_type="BOTH"
sh.curvature_ridge_factor=1.55
sh.curvature_valley_factor=1.25
sh.show_object_outline=True
sh.object_outline_color=(.018,.039,.056)
sh.show_specular_highlight=False
cam=bpy.data.objects.new("Orthographic inspection camera",bpy.data.cameras.new("Inspection"))
s.collection.objects.link(cam)
s.camera=cam
cam.data.type="ORTHO"
palette={"shell":(.58,.75,.77),"slate":(.16,.36,.43),"graphite":(.065,.13,.18),"frame":(.04,.076,.099),"steel":(.30,.49,.51),"signal":(.33,.98,.87),"glass":(.07,.27,.32),"brass":(.70,.47,.21),"hot":(.95,.42,.14),"letter":(.82,.93,.90),"lip":(.26,.42,.43)}
for name, rgb in palette.items():
    model["MATERIALS"][name].diffuse_color=(*rgb,1)

from render_plates import render_views
render_views(HERE/"inspection.blend")
