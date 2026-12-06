import bpy, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0,0,0.5))
ob = bpy.context.active_object
ob.name = "ProbeBox"
mat = bpy.data.materials.new("ProbeMat")
mat.use_nodes = True
bsdf = mat.node_tree.nodes.get("Principled BSDF")
bsdf.inputs["Base Color"].default_value = (0.8, 0.2, 0.1, 1.0)
ob.data.materials.append(mat)
out = sys.argv[sys.argv.index("--")+1]
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_apply=True)
print("BLENDER_EXPORT_OK", out)
