extends Node3D

var feed := SubViewport.new()
var sensor := Camera3D.new()
var eye := Camera3D.new()
var globe := MeshInstance3D.new()
var aperture := 62.0
var seat_transform := Transform3D.IDENTITY
var looking := Vector2.ZERO
var chase_orbit := Vector2(0.55, 0.24)
var chasing := false
var inspection := ""
var first_chase := true

func _ready() -> void:
	feed.name = "ExteriorWorld"
	feed.own_world_3d = true
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(feed)
	feed.add_child(sensor)
	sensor.near = 0.14
	sensor.far = 9000
	sensor.make_current()
	add_child(eye)
	eye.near = 0.024
	eye.far = 22.0
	eye.make_current()
	var surface := SphereMesh.new()
	surface.radius = 6.0
	surface.height = 12.0
	globe.mesh = surface
	globe.layers = 1
	globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var display := ShaderMaterial.new()
	display.shader = preload("res://integration/projection.gdshader")
	display.set_shader_parameter("optical_feed", feed.get_texture())
	globe.material_override = display
	add_child(globe)
	resize()
	get_viewport().size_changed.connect(resize)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#161e23")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b0bac1")
	env.ambient_light_energy = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var lighting := WorldEnvironment.new()
	lighting.environment = env
	add_child(lighting)
	light(Vector3(-37,-27,0), Color("#f5dbc0"),1.1)
	light(Vector3(-18,133,12), Color("#85b5d6"),0.62)

func light(angles: Vector3, tone: Color, power: float) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = tone
	lamp.light_energy = power
	lamp.layers = 6
	lamp.light_cull_mask = 6
	add_child(lamp)

func resize() -> void:
	feed.size = Vector2i(get_viewport().get_visible_rect().size).max(Vector2i(64,64))

func step(sim,cabin,delta:float) -> void:
	seat_transform = cabin.get_eye_pose()
	var head := Basis(Vector3.UP,looking.x) * Basis(Vector3.RIGHT,looking.y)
	eye.transform = Transform3D(head * seat_transform.basis,seat_transform.origin)
	globe.position = seat_transform.origin
	eye.fov = aperture
	eye.cull_mask = 1|2
	if inspection != "":
		eye.transform = cabin.inspection_pose(inspection)
		eye.cull_mask = 1|2|4
		eye.fov = 52.0
	if chasing:
		var basis: Basis = sim.body.global_basis.orthonormalized()
		var yaw_pitch := Basis(Vector3.UP,chase_orbit.x)*Basis(Vector3.RIGHT,-chase_orbit.y)
		var pivot: Vector3 = sim.body.global_position + basis * Vector3(0,0.8,0)
		var offset: Vector3 = basis*yaw_pitch*Vector3(0,0,26)
		var goal := pivot+offset
		sensor.global_position = goal if first_chase else sensor.global_position.lerp(goal,1.-exp(-delta*9.))
		# Use hull up to avoid a singular horizon when the player rolls beyond 90 degrees.
		sensor.look_at(pivot,basis.y)
		sensor.fov = 53.0
		sensor.cull_mask = 1|2
		first_chase = false
	else:
		var mount: Transform3D = sim.get_sensor_pose()
		sensor.global_transform = Transform3D(mount.basis.orthonormalized()*eye.basis,mount.origin)
		sensor.fov = eye.fov
		sensor.cull_mask = 1
		first_chase = true
	cabin.visible = not chasing
