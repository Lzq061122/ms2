extends MeshInstance3D

var lines := ImmediateMesh.new()
var ink := StandardMaterial3D.new()

func _ready() -> void:
	mesh = lines
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.no_depth_test = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false

func arrow(tip: Vector3, color: Color) -> void:
	if tip.length_squared() < 0.002:
		return
	var axis := tip.normalized()
	var side := axis.cross(Vector3.UP)
	if side.length_squared() < 0.01:
		side = axis.cross(Vector3.RIGHT)
	var fin := side.normalized() * minf(0.24, tip.length()*0.15)
	var back := tip - axis * fin.length() * 2.0
	for v in [Vector3.ZERO,tip,tip,back+fin,tip,back-fin]:
		lines.surface_set_color(color)
		lines.surface_add_vertex(v)

func update_vectors(sim) -> void:
	if not visible:
		return
	global_position = sim.get_sensor_pose().origin + sim.flight_reference * Vector3(-3.0,0.1,-15.0)
	lines.clear_surfaces()
	lines.surface_begin(Mesh.PRIMITIVE_LINES, ink)
	arrow(-sim.flight_reference.z * 4.0, Color.AQUA)
	arrow(sim.flight_reference.x * 2.0, Color.LIGHT_SKY_BLUE)
	arrow(sim.flight_reference.y * 2.0, Color.LIGHT_SKY_BLUE)
	arrow(sim.requested_velocity_world * 0.08, Color.YELLOW)
	arrow(sim.body.linear_velocity * 0.08, Color.LIME_GREEN)
	arrow(sim.actual_force_world / sim.body.mass * 0.14, Color.ORANGE)
	arrow(sim.body.angular_velocity * 4.0, Color.MAGENTA)
	lines.surface_end()
