extends "res://mech.gd"

var lens := Marker3D.new()
var wrist_alarm := MeshInstance3D.new()
var port_alarm := MeshInstance3D.new()
# The crown bearing points the actual optical glass twelve degrees below the skull reference.
var lens_rest := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12.0)), Vector3(0, 6.65, -1.08))
var view_request := Vector2.ZERO
var steer_request := Vector2.ZERO
var steer_angles := Vector2.ZERO
var head_angles := Vector2.ZERO
var mixed_pose := true
var vertical_load := 0.0
var finger_id := -1
var switch_id := -1
var rotation_load := Vector3.ZERO

func _ready() -> void:
	super()
	finger_id = skeleton.find_bone("TriggerFinger")
	switch_id = skeleton.find_bone("PulseSwitch")
	for engine in engines:
		engine.assembly.queue_free()
	engines.clear()
	# These three opposed pairs on each side provide both translation and turning.
	for side: float in [-1.0, 1.0]:
		var suffix := "P" if side < 0 else "S"
		add_jet("MAIN-" + suffix, Vector3(side * 1.73, 1.95, 3.25), Vector3.FORWARD, 255000, 0.61, 8.0)
		add_jet("RETRO-" + suffix, Vector3(side * 1.91, 1.46, -1.58), Vector3.BACK, 220000, 0.34, 5.4)
		for sign_axis: float in [-1.0, 1.0]:
			var side_id := "L" if sign_axis < 0.0 else "R"
			add_jet("SIDE-" + suffix + side_id, Vector3(-sign_axis * 2.27, 1.65 + side * 2.05, 0), Vector3.RIGHT * sign_axis, 150000, 0.31, 4.5)
			var lift_id := "D" if sign_axis < 0.0 else "U"
			add_jet("LIFT-" + suffix + lift_id, Vector3(0, 1.65 - sign_axis * 1.48, side * 1.85), Vector3.UP * sign_axis, 155000, 0.31, 4.8)
	make_crown()
	var alarm_material := solid(Color("#ff7136"), 2.5)
	make_marker(wrist_alarm, Vector3(1.04, 0.29, 0.40), alarm_material)
	make_marker(port_alarm, Vector3(0.85, 0.30, 0.35), alarm_material)
	port_alarm.position = engines[0].point + Vector3(0,0.58,0)
	for geometry in find_children("*", "VisualInstance3D", true, false):
		geometry.layers = 2
	update_mounts()

func solid(tint: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = 0.6
	m.roughness = 0.35
	m.emission_enabled = glow > 0
	m.emission = tint
	m.emission_energy_multiplier = glow
	return m

func make_marker(node: MeshInstance3D, size: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.material_override = material
	add_child(node)
	node.visible = false

func lens_disk(parent: Node3D, depth: float, radius: float, length: float, mat: Material) -> void:
	var disc := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = length
	shape.radial_segments = 20
	disc.mesh = shape
	disc.rotation.x = PI * 0.5
	disc.position.z = depth
	disc.material_override = mat
	parent.add_child(disc)

func make_crown() -> void:
	lens.name = "CrownSingleOptic"
	add_child(lens)
	var housing := MeshInstance3D.new()
	make_marker(housing, Vector3(0.76,0.60,0.82), solid(Color("#56666c")))
	housing.reparent(lens, false)
	housing.visible = true
	housing.position.z = 0.49
	var foot := MeshInstance3D.new()
	make_marker(foot,Vector3(.58,.43,1.14),solid(Color("#48505a")))
	foot.reparent(lens,false)
	foot.position = Vector3(0,-.30,.82)
	foot.visible = true
	lens_disk(lens, 0.12, 0.27, 0.24, solid(Color("#263538")))
	lens_disk(lens, 0.025, 0.185, 0.08, solid(Color("#8af1e5"),1.25))

func add_jet(id: String, point: Vector3, axis: Vector3, rated: float, opening: float, length: float) -> void:
	install_nozzle(point, axis, opening, length)
	var jet: Dictionary = engines.back()
	jet.id = id
	jet.rated = rated
	jet.health = 1.0
	jet.mount = point
	jet.backpack = id.begins_with("MAIN") or id.begins_with("RETRO")
	var collar := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = opening * 1.16
	ring.bottom_radius = opening * 0.95
	ring.height = opening * 0.68
	collar.mesh = ring
	collar.material_override = solid(Color("#495864"))
	add_child(collar)
	collar.position = point
	jet.collar = collar
	collar.visible = not jet.backpack
	collar.basis = Basis(Quaternion(Vector3.UP, -axis))
	jet.assembly.position = point
	jet.assembly.basis = collar.basis

func step(delta: float, local_accel: Vector3, turn: float, aim: Vector3, aim_weight: float, thrust: Vector3, shot_pulse: float) -> void:
	var amount := 1.0 - exp(-delta * 6.5)
	vertical_load = lerpf(vertical_load, thrust.y, amount)
	# The helmet can lead the hull before the thrusters have rotated the body.
	steer_angles = steer_angles.lerp(steer_request, 1.0-exp(-delta*20.0))
	var gaze := requested_gaze(view_request)
	var neck_goal := gaze.clamp(Vector2(-1.257,-0.593),Vector2(1.257,0.733))
	# When the observer crosses straight aft, stay on the reached side of the neck stop.
	if absf(gaze.x)>2.35 and absf(head_angles.x)>1.18:
		neck_goal.x = signf(head_angles.x)*1.257
	head_angles = head_angles.lerp(neck_goal, 1.0-exp(-delta*16.0))
	super(delta, local_accel, turn, aim, aim_weight, thrust, shot_pulse)
	if finger_id >= 0:
		# The control phalanx parks alongside the housing. Only a pulse closes the final travel.
		var rest := skeleton.get_bone_rest(finger_id).basis.get_rotation_quaternion()
		var travel := lerpf(-0.32, -0.11, aim_weight) + recoil * 0.24
		skeleton.set_bone_pose_rotation(finger_id, Quaternion(Vector3.UP, travel) * rest)
		var switch_travel := -0.11 + recoil * 0.24
		var switch_rest := skeleton.get_bone_rest(switch_id).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(switch_id, Quaternion(Vector3.UP,switch_travel)*switch_rest)

func requested_gaze(independent: Vector2) -> Vector2:
	var lead := Basis(Vector3.UP,steer_angles.x)*Basis(Vector3.RIGHT,steer_angles.y)
	var observation := Basis(Vector3.UP,independent.x)*Basis(Vector3.RIGHT,independent.y)
	var ray := -(lead*observation).z
	return Vector2(atan2(-ray.x,-ray.z),asin(clampf(ray.y,-1.0,1.0)))

func blend_poses() -> void:
	var saved: Array[float] = blend.duplicate()
	var maneuver := maxf(maxf(blend[1],blend[2]),maxf(blend[3],blend[4]))
	blend[7] *= 1.0 - 0.60 * maneuver
	for i in range(1,7):
		blend[i] *= 0.56 if mixed_pose else 0.12
	super()
	blend.assign(saved)
	for i in [-1,1]:
		var thigh := skeleton.find_bone("Thigh_L" if i < 0 else "Thigh_R")
		var shin := skeleton.find_bone("Shin_L" if i < 0 else "Shin_R")
		var knee := (0.28 if i > 0 else 0.41)*absf(vertical_load)
		var q := Quaternion(Vector3.RIGHT, rotation_load.x * (0.22 + i * 0.10) + knee)
		q *= Quaternion(Vector3.FORWARD, rotation_load.z * (0.16 + i * 0.09) + vertical_load*i*.10)
		skeleton.set_bone_pose_rotation(thigh, skeleton.get_bone_pose_rotation(thigh) * q)
		skeleton.set_bone_pose_rotation(shin,skeleton.get_bone_pose_rotation(shin)*Quaternion(Vector3.RIGHT,-1.45*knee))
	# Neck servos remove most torso roll and pitch while retaining the moving neck pivot.
	var visor := skeleton.get_bone_global_pose(visor_id)
	var pose_delta := (visor.basis*skeleton.get_bone_global_rest(visor_id).basis.inverse()).orthonormalized()
	var stabilized := Basis.IDENTITY.slerp(pose_delta,0.10)
	var look_axis := Basis(Vector3.UP,head_angles.x)*Basis(Vector3.RIGHT,head_angles.y)
	visor.basis = stabilized * look_axis * skeleton.get_bone_global_rest(visor_id).basis
	write_global_pose(visor_id,visor)

func weapon_pose(lift: float) -> Transform3D:
	var lateral := blend[4] - blend[3]
	var fore_aft := blend[1] - blend[2]
	var neck := skeleton.get_bone_global_pose(visor_id).origin
	var low := Vector3(2.96,-0.76,-1.48)
	# The machine raises the outboard control grip alongside the crown, preserving an open sightline down the centre.
	var high := neck + Vector3(1.33,0.62,-4.66)
	high += Vector3(-lateral*.17 + rotation_load.y*.14,-absf(lateral)*.09 - vertical_load*.10,fore_aft*.17)
	# Bring the firing hand across the chest on left traverse. On the open right, the elbow can pivot in place.
	high.x += minf(aim_direction.x,0.0)*4.1 + maxf(aim_direction.x,0.0)*.22
	high.y += aim_direction.y*.85
	var direction := Vector3(.17,-.68,-1.0).normalized().slerp(aim_direction,lift)
	var weapon_axes := Basis.looking_at(direction,Vector3.UP)
	var cant := lerpf(-0.08,0.09,lift) + lateral*.065 - rotation_load.z*.04
	weapon_axes = weapon_axes * Basis(Vector3.BACK,cant)
	var anchor := low.lerp(high,lift) + weapon_axes.z * recoil * 0.13
	return Transform3D(weapon_axes,anchor)

func update_mounts() -> void:
	var head_delta := skeleton.get_bone_global_pose(visor_id) * skeleton.get_bone_global_rest(visor_id).affine_inverse()
	lens.global_transform = skeleton.global_transform * head_delta * lens_rest
	var wrist := skeleton.find_bone("ForeArm_R")
	if is_instance_valid(wrist_alarm) and wrist_alarm.is_inside_tree():
		wrist_alarm.global_transform = skeleton.global_transform * skeleton.get_bone_global_pose(wrist) * Transform3D(Basis.IDENTITY, Vector3(0, -0.45, -0.66))
	var chassis_pose := skeleton.get_bone_global_pose(chassis_id) * chassis_rest_inverse
	for jet in engines:
		if jet.backpack:
			jet.mount = to_local(skeleton.to_global(chassis_pose * Vector3(jet.point)))
			jet.assembly.position = jet.mount
	if port_alarm.is_inside_tree():
		port_alarm.position = Vector3(engines[0].mount) + Vector3(0,0.55,0)

func update_nozzles(_thrust: Vector3, _turn: float) -> void:
	for jet in engines:
		var power := float(jet.power)
		var assembly: Node3D = jet.assembly
		assembly.visible = power > 0.016
		if assembly.visible:
			var size: float = jet.opening * (0.66 + power * 0.40)
			for i in range(3):
				var plume: MeshInstance3D = jet.jets[i]
				var reach: float = jet.length * power * (1.0 - i * 0.19) * (1.0 + 0.06 * sin(clock * 42.0))
				plume.position = Vector3.UP * reach * 0.5
				plume.scale = Vector3(size, reach, size)
