extends StaticBody3D

const SCREEN_MASK := 1 << 19
var meters: Vector2
var slot: int
var viewport: SubViewport
var ink: Node2D

func build(index: int, dimensions: Vector2, painter: Node2D) -> void:
	slot = index
	meters = dimensions
	collision_layer = SCREEN_MASK
	collision_mask = 0
	var box := BoxShape3D.new()
	box.size = Vector3(meters.x, meters.y, .002)
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position.z = -.001
	add_child(collider)
	viewport = SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(600, 380)
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	ink = painter
	viewport.add_child(painter)
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = meters
	glass.mesh = quad
	glass.layers = 2
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var phosphor := StandardMaterial3D.new()
	phosphor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	phosphor.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	phosphor.albedo_texture = viewport.get_texture()
	glass.material_override = phosphor
	add_child(glass)

func uv_at(world_point: Vector3) -> Vector2:
	var p := to_local(world_point)
	return Vector2(.5 + p.x/meters.x, .5 - p.y/meters.y)

func world_at(uv: Vector2) -> Vector3:
	return to_global(Vector3((uv.x-.5)*meters.x, (.5-uv.y)*meters.y, 0))
