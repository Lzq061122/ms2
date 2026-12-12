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
var diagnostic := ""
var sensor_in_cabin := Basis.IDENTITY
var focus := false
var zoom := 1.0
var focus_progress := 0.0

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
	var pixels := get_window().size.max(Vector2i(64,64))
	# A tall window is letterboxed around the same 16:9 glass.
	feed.size = Vector2i(maxi(pixels.x,ceili(pixels.y*16.0/9.0)),pixels.y)

func place_monitor(camera: Camera3D,sim) -> void:
	camera.global_transform = sim.get_sensor_pose().orthonormalized()
	camera.near = 0.09
	camera.far = 9000
	camera.fov = 82.0
	camera.cull_mask = 1|2

func place_full_body(camera: Camera3D,sim) -> void:
	var basis: Basis = sim.body.global_basis.orthonormalized()
	var pivot: Vector3 = sim.body.to_global(Vector3(0,0.2,0))
	camera.global_position = pivot + basis * Vector3(15,6,-22) * sim.camera_scale
	camera.look_at(pivot,basis.y)
	camera.fov = 48.0
	camera.near = 0.14
	camera.far = 9000
	camera.cull_mask = 1|2

func place_weapon_arm(camera: Camera3D,sim) -> void:
	var rig: Skeleton3D = sim.frame.skeleton
	var shoulder: Vector3 = rig.to_global(rig.get_bone_global_pose(sim.frame.arms[1].upper).origin)
	var wrist: Vector3 = rig.to_global(rig.get_bone_global_pose(sim.frame.arms[1].hand).origin)
	var basis: Basis = sim.body.global_basis.orthonormalized()
	var pivot := shoulder.lerp(wrist,0.63)
	camera.global_position = pivot + basis * Vector3(5.5,4.8,-6.4) * sim.camera_scale
	camera.look_at(pivot,basis.y)
	camera.fov = 48.0
	camera.near = 0.14
	camera.far = 9000
	camera.cull_mask = 1|2

func place_grip(camera: Camera3D,sim,offset: Vector3) -> void:
	# Frame the handle in rifle coordinates across raised and stowed poses.
	var rig: Skeleton3D = sim.frame.skeleton
	var gun: Transform3D = rig.global_transform * sim.frame.weapon_transform
	var pivot := gun * Vector3(0, -0.55, 0.72)
	camera.global_position = pivot + gun.basis * offset
	camera.look_at(pivot,gun.basis.y)
	camera.fov = 40.0
	camera.near = 0.05
	camera.far = 9000
	camera.cull_mask = 1|2

func step(sim,cabin,delta:float) -> void:
	focus_progress = move_toward(focus_progress,1.0 if focus else 0.0,delta/.16)
	zoom = 1.0 + smoothstep(0.0,1.0,focus_progress)
	seat_transform = cabin.get_eye_pose()
	sim.frame.view_request = looking
	var gaze: Vector2 = sim.frame.requested_gaze(looking)
	var head := Basis(Vector3.UP,gaze.x) * Basis(Vector3.RIGHT,gaze.y)
	if sim.ms_ifcs:
		# The eye follows the actual crown bearing, including its mechanical stops.
		head = sim.frame.optical_gaze
	eye.transform = Transform3D(head * seat_transform.basis,seat_transform.origin)
	globe.position = seat_transform.origin
	eye.fov = aperture
	eye.cull_mask = 1|2
	if inspection != "":
		eye.transform = cabin.inspection_pose(inspection)
		eye.cull_mask = 1|2|4
		eye.fov = 52.0
	if diagnostic == "head":
		place_monitor(sensor,sim)
	elif diagnostic == "arm":
		place_weapon_arm(sensor,sim)
	elif chasing:
		var basis: Basis = sim.body.global_basis.orthonormalized()
		var yaw_pitch := Basis(Vector3.UP,chase_orbit.x)*Basis(Vector3.RIGHT,-chase_orbit.y)
		var pivot: Vector3 = sim.body.global_position + basis * Vector3(0,0.8,0)
		var offset: Vector3 = basis*yaw_pitch*Vector3(0,0,26 * sim.camera_scale)
		var goal := pivot+offset
		sensor.global_position = goal if first_chase else sensor.global_position.lerp(goal,1.-exp(-delta*9.*sim.performance))
		# Use hull up to avoid a singular horizon when the player rolls beyond 90 degrees.
		sensor.look_at(pivot,basis.y)
		sensor.fov = 53.0
		sensor.cull_mask = 1|2
		first_chase = false
	else:
		place_monitor(sensor,sim)
		first_chase = true
	cabin.visible = not chasing and diagnostic.is_empty()
	sensor_in_cabin = sim.body.global_basis.orthonormalized().inverse() * sensor.global_basis.orthonormalized()
	var display: ShaderMaterial = globe.material_override
	display.set_shader_parameter("sensor_in_cabin",sensor_in_cabin)
	# Keep the display cone fixed. Zoom the live crown camera, not the eye.
	# Re-centre about the forward flight line, 15 degrees above the lens axis.
	var slope := tan(deg_to_rad(sensor.fov)*.5)
	if cabin.visible and zoom > 1.0:
		var depression := deg_to_rad(15.0)
		sensor.rotate_object_local(Vector3.RIGHT,depression - atan(tan(depression)/zoom))
		sensor.fov = rad_to_deg(2.0*atan(slope/zoom))
	display.set_shader_parameter("tan_half_fov",slope)
	display.set_shader_parameter("source_aspect",float(feed.size.x)/float(feed.size.y))
	display.set_shader_parameter("panorama_active",cabin.visible)
