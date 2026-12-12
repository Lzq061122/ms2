extends "res://integration/sim/airframe.gd"

const MODEL_PATH := "res://private_rx93/model.glb"
const PROFILE_PATH := "res://private_rx93/profile.json"
const Allocator = preload("res://integration/sim/rx93_allocation.gd")
# The palm sits on the right side of the grip. Fingers curl inward, across it.
const RIGHT_GRIP := Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)

var profile: Dictionary = {}
var left_hand_basis := Basis.IDENTITY
var finger_chains: Array = []
var outlet_bindings: Array[Dictionary] = []

static func available() -> bool:
	return ResourceLoader.exists(MODEL_PATH, "PackedScene") and FileAccess.file_exists(PROFILE_PATH)

func _ready() -> void:
	steer_response = 34.0
	neck_response = 28.0
	var model: PackedScene = load(MODEL_PATH)
	var imported: Node3D = model.instantiate()
	add_child(imported)
	skeleton = imported.find_children("*", "Skeleton3D", true, false)[0]
	profile = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
	chassis_id = skeleton.find_bone("Chassis")
	emitter_id = skeleton.find_bone("Emitter")
	visor_id = skeleton.find_bone("Visor")
	# In rifle space the grip descends below the receiver at Z ~= 0.60.
	# The hand's knuckles are 1.27 m forward of its wrist in this model.
	primary_grip_offset = Vector3(0.38, -0.64, 1.97)
	two_handed = false
	muzzle_local = Allocator.vector(profile.muzzle)
	for side in ["L", "R"]:
		var shoulder := skeleton.find_bone("UpperArm_" + side)
		var elbow := skeleton.find_bone("ForeArm_" + side)
		var hand := skeleton.find_bone("Hand_" + side)
		arms.append({
			"upper": shoulder, "lower": elbow, "hand": hand,
			"upper_axis": skeleton.get_bone_global_rest(elbow).origin - skeleton.get_bone_global_rest(shoulder).origin,
			"lower_axis": skeleton.get_bone_global_rest(hand).origin - skeleton.get_bone_global_rest(elbow).origin,
		})
		for chain in profile.finger_names[side]:
			var digits: Array[Dictionary] = []
			for name in chain:
				var id := skeleton.find_bone(name)
				var rest := skeleton.get_bone_global_rest(id).basis
				var curl_axis := rest.y.normalized().cross(Vector3.DOWN).normalized()
				digits.append({"id": id, "axis": rest.inverse() * curl_axis})
			finger_chains.append({"side": side, "digits": digits, "name": chain[0]})
	left_hand_basis = Basis(Vector3.BACK, PI * .43) * skeleton.get_bone_global_rest(arms[0].hand).basis

	lens.name = "RX93MainMonitor"
	lens_rest = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-15.0)), Allocator.vector(profile.lens))
	add_child(lens)
	muzzle = Marker3D.new()
	muzzle.name = "RX93RifleMuzzle"
	add_child(muzzle)
	for outlet in profile.outlets:
		var point := Allocator.vector(outlet.origin)
		var axis := Allocator.vector(outlet.force).normalized()
		install_nozzle(point, axis, outlet.opening, outlet.length)
		var jet: Dictionary = engines.back()
		jet.id = outlet.id
		jet.rated = float(outlet.rated)
		jet.health = 1.0
		jet.mount = point
		jet.rest_force = axis
		jet.assembly.position = point
		jet.assembly.basis = Basis(Quaternion(Vector3.UP, -axis))
		outlet_bindings.append({"bone": skeleton.find_bone(outlet.attachment)})
	var warning := solid(Color("#ff7136"), 2.5)
	make_marker(wrist_alarm, Vector3(.45, .17, .22), warning)
	make_marker(port_alarm, Vector3(.43, .20, .19), warning)
	port_alarm.position = Vector3(engines[0].mount) + Vector3(0, .45, 0)
	for geometry in find_children("*", "VisualInstance3D", true, false):
		geometry.layers = 2
	step(0.0, Vector3.ZERO, 0.0, Vector3.FORWARD, 0.0, Vector3.ZERO, 0.0)
	update_mounts()

func blend_poses() -> void:
	var rest := skeleton.get_bone_global_rest(visor_id)
	var look_axis := Basis(Vector3.UP, head_angles.x) * Basis(Vector3.RIGHT, head_angles.y)
	write_global_pose(visor_id, Transform3D(look_axis * rest.basis, rest.origin))
	var side_load := blend[4] - blend[3]
	var forward_load := blend[1] - blend[2]
	var left_wrist := Vector3(-4.46 + side_load * .32, 2.3 + blend[2]*.27, -1.05 - forward_load*.52)
	solve_arm(arms[0], left_wrist, left_hand_basis, 1.0, -1.0)
	for chain in finger_chains:
		var is_trigger_hand: bool = chain.side == "R"
		var finger_name: String = chain.get("name","")
		var is_thumb := finger_name.ends_with("親指１")
		var is_index := finger_name.ends_with("人指１")
		for i in chain.digits.size():
			var digit: Dictionary = chain.digits[i]
			var joint := int(digit.id)
			# Index stays near the trigger in standby; the other three wrap the
			# grip and the thumb opposes them. The left hand stays relaxed.
			var angle := 0.25
			if is_trigger_hand:
				if is_thumb:
					angle = 0.34 if i == 0 else 0.48
				elif is_index:
					angle = 0.28 if i == 0 else 0.46 + recoil * 0.12
				else:
					angle = 0.50 if i == 0 else 0.76
			if digit.axis.length_squared() > .001:
				var local_rest := skeleton.get_bone_rest(joint).basis.get_rotation_quaternion()
				skeleton.set_bone_pose_rotation(joint, local_rest * Quaternion(digit.axis, angle))

func primary_hand_basis(weapon_basis: Basis) -> Basis:
	return weapon_basis * RIGHT_GRIP * skeleton.get_bone_global_rest(arms[1].hand).basis

func pose_weapon(gun: Transform3D) -> void:
	gun.basis *= skeleton.get_bone_global_rest(emitter_id).basis
	write_global_pose(emitter_id, gun)

func weapon_pose(lift: float) -> Transform3D:
	var low := Vector3(4.36, 2.41, -1.38)
	var side_load := blend[4] - blend[3]
	var high := Vector3(3.34 + side_load*.20, 7.28 - blend[2]*.27, -4.02 - blend[1]*.42)
	high.x += minf(aim_direction.x, 0.0) * 2.75
	high.y += aim_direction.y*.8
	var direction := Vector3(.07, -.78, -1).normalized().slerp(aim_direction, lift)
	var basis := Basis.looking_at(direction, Vector3.UP)
	return Transform3D(basis, low.lerp(high, lift) + basis.z * recoil * .18)

func update_mounts() -> void:
	var head_delta := skeleton.get_bone_global_pose(visor_id) * skeleton.get_bone_global_rest(visor_id).affine_inverse()
	lens.global_transform = skeleton.global_transform * head_delta * lens_rest
	wrist_alarm.position = skeleton.get_bone_global_pose(arms[1].hand).origin + Vector3(.3, .20, .04)

func update_nozzles(thrust: Vector3, turn: float) -> void:
	for i in engines.size():
		var jet: Dictionary = engines[i]
		var plume: Node3D = jet.assembly
		plume.basis = Basis(Quaternion(Vector3.UP, -Vector3(jet.force)))
		if i < 4:
			var id: int = outlet_bindings[i].bone
			var rest := skeleton.get_bone_global_rest(id)
			var rotation := Basis(Quaternion(jet.rest_force, jet.force))
			var outlet: Vector3 = jet.mount
			write_global_pose(id, Transform3D(rotation * rest.basis, outlet + rotation * (rest.origin - outlet)))
	super(thrust, turn)
