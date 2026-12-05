extends "res://mech.gd"

var lens := Marker3D.new()
var wrist_alarm := MeshInstance3D.new()
var port_alarm := MeshInstance3D.new()
var lens_rest := Transform3D(Basis.IDENTITY, Vector3(0, 6.55, -0.80))
var rotation_load := Vector3.ZERO

func _ready() -> void:
	super()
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

func blend_poses() -> void:
	var raised := blend[7]
	var maneuver := maxf(maxf(blend[1],blend[2]),maxf(blend[3],blend[4]))
	blend[7] *= 1.0 - 0.83 * maneuver
	super()
	blend[7] = raised
	for i in [-1,1]:
		var thigh := skeleton.find_bone("Thigh_L" if i < 0 else "Thigh_R")
		var q := Quaternion(Vector3.RIGHT, rotation_load.x * (0.22 + i * 0.10))
		q *= Quaternion(Vector3.FORWARD, rotation_load.z * (0.16 + i * 0.09))
		skeleton.set_bone_pose_rotation(thigh, skeleton.get_bone_pose_rotation(thigh) * q)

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
