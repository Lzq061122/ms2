extends "res://integration/sim/airframe.gd"

const MODEL_PATH := "res://private_rx93/model.glb"
const PROFILE_PATH := "res://private_rx93/profile.json"
const Allocator = preload("res://integration/sim/rx93_allocation.gd")
# The palm sits on the right side of the grip. Fingers curl inward, across it.
const RIGHT_GRIP := Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)

var profile: Dictionary = {}
var carry_basis := Basis.IDENTITY
var optical_gaze := Basis.IDENTITY
var performance := 1.0
var shield_id := -1
var shoulder_id := -1
var shield_link := MeshInstance3D.new()
var shoulder_slide := MeshInstance3D.new()
# Matched to the imported thumb, index, middle, ring and little finger joints.
const SUPPORT_CURL := [[.167,.126], [.404,.864,.248], [.597,.933,.081], [.272,1.19,.156], [.403,.946,.208]]
const PRIMARY_CURL := [[.439,.153], [.367,.248,.511], [.268,1.637,.851], [.453,1.196,.393], [.555,.623,1.246]]
var finger_chains: Array = []
var outlet_bindings: Array[Dictionary] = []

static func available() -> bool:
	return ResourceLoader.exists(MODEL_PATH, "PackedScene") and FileAccess.file_exists(PROFILE_PATH)

func configure_response(scale: float) -> void:
	performance = scale
	steer_response = 34.0 * scale
	neck_response = 28.0 * scale
	aim_response = 17.0 * scale

func _ready() -> void:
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
	primary_grip_offset = Vector3(.407, -.69, 2.0)
	support_grip_offset = Vector3(-1.15, -.765, -.84)
	shield_id = skeleton.find_bone("シールド")
	shoulder_id = skeleton.find_bone("UpperArm_L")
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
		var curls := SUPPORT_CURL if side == "L" else PRIMARY_CURL
		for index in profile.finger_names[side].size():
			var chain: Array = profile.finger_names[side][index]
			var digits: Array[Dictionary] = []
			for name in chain:
				var id := skeleton.find_bone(name)
				var rest := skeleton.get_bone_global_rest(id).basis
				var curl_axis := rest.y.normalized().cross(Vector3.DOWN).normalized()
				digits.append({"id": id, "axis": rest.inverse() * curl_axis})
			finger_chains.append({"support": side == "L", "digits": digits, "curl": curls[index], "trigger": side == "R" and index == 1})
	arms[0].bend_hint = Vector3(-1.6, -.48, -.30)
	carry_basis = Basis(Vector3.BACK, PI * .43) * skeleton.get_bone_global_rest(arms[0].hand).basis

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
		jet.rated = float(outlet.rated) * performance
		jet.health = 1.0
		jet.mount = point
		jet.rest_force = axis
		jet.assembly.position = point
		jet.assembly.basis = Basis(Quaternion(Vector3.UP, -axis))
		outlet_bindings.append({"bone": skeleton.find_bone(outlet.attachment)})
	make_marker(shoulder_slide, Vector3(1.02, .96, 1), solid(Color("#505d6a")))
	shoulder_slide.visible = true
	make_marker(shield_link, Vector3(.43,.48,1), solid(Color("#495465")))
	shield_link.visible = true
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

func braced() -> bool:
	return support_weight >= .99 and primary_error < .01 and support_error < .01

func place_grips(gun: Transform3D, lift: float) -> void:
	var reach := smoothstep(.10, .94, lift)
	support_weight = smoothstep(.92, 1.0, reach)
	var shoulder := skeleton.get_bone_global_rest(shoulder_id)
	# Extend the inner shoulder block while the outer shell and jet mounts stay fixed.
	var advance := Vector3(.15, .24, -2.55 - maxf(0.0, aim_direction.x) * 1.50) * smoothstep(.0, .65, reach)
	shoulder_slide.position = shoulder.origin + advance * .5
	shoulder_slide.scale.z = absf(advance.z) + .32
	shoulder.origin += advance
	write_global_pose(shoulder_id, shoulder)
	# Project the common rifle onto both arm workspaces before placing either wrist.
	var nominal := gun
	for i in 5:
		gun = limit_grip_reach(arms[0], gun, support_grip_offset)
		gun = limit_grip_reach(arms[1], gun, primary_grip_offset)
	gun.origin = nominal.origin.lerp(gun.origin, smoothstep(.87, 1.0, reach))
	weapon_transform = limit_grip_reach(arms[1], gun, primary_grip_offset)
	pose_weapon(weapon_transform)
	arms[1].bend_hint = Vector3(.8, -1.35, .14).lerp(Vector3(1.0, -.44, -.49), reach)
	primary_error = solve_arm(arms[1], weapon_transform * primary_grip_offset, primary_hand_basis(gun.basis), 1.0, 1.0)
	var carry := Vector3(-4.46, 2.3, -1.05)
	var socket := weapon_transform * support_grip_offset
	var approach := Vector3(.65, -1.75, -1.15) * sin(PI * reach)
	var goal := carry.lerp(socket, reach) + approach
	# Finish perpendicular to the underside so the curled tips clear both sides.
	var align := smoothstep(.65, .90, reach)
	goal = goal.lerp(socket - gun.basis.y * (1.0 - reach) * 8.0, align)
	var palm := gun.basis * Basis(Vector3.UP, .16) * Basis(Vector3.BACK, PI)
	var grip := palm * skeleton.get_bone_global_rest(arms[0].hand).basis
	solve_arm(arms[0], goal, carry_basis.slerp(grip.orthonormalized(), smoothstep(.0, .90, reach)), 1.0, -1.0)
	support_error = skeleton.get_bone_global_pose(arms[0].hand).origin.distance_to(socket)
	place_shield(reach)
	pose_fingers(smoothstep(.95, 1.0, reach))

func place_shield(reach: float) -> void:
	var elbow := skeleton.get_bone_global_pose(arms[0].lower).origin
	var wrist := skeleton.get_bone_global_pose(arms[0].hand).origin
	var joint := skeleton.get_bone_global_rest(shield_id)
	var swing := Basis(Vector3.UP, -.33 * reach) * Basis(Vector3.BACK, .21 * reach)
	var rotation := swing * Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
	var clearance := lerpf(1.30, 2.51, reach) + .68 * sin(PI * reach)
	var bracket := elbow.lerp(wrist, .06) - swing.x * clearance
	var mount := elbow.lerp(wrist, .12)
	shield_link.position = mount.lerp(bracket, .5)
	shield_link.basis = Basis.looking_at(bracket - mount, Vector3.UP)
	shield_link.scale.z = bracket.distance_to(mount) + .28
	write_global_pose(shield_id, Transform3D(rotation * joint.basis, bracket))

func pose_fingers(reach: float) -> void:
	for chain in finger_chains:
		for i in chain.digits.size():
			var digit: Dictionary = chain.digits[i]
			var joint := int(digit.id)
			var angle: float = chain.curl[i]
			if chain.support:
				angle = lerpf(.18, angle, reach)
			elif chain.trigger and i == 2:
				angle += .04 * recoil
			if digit.axis.length_squared() > .001:
				var local_rest := skeleton.get_bone_rest(joint).basis.get_rotation_quaternion()
				skeleton.set_bone_pose_rotation(joint, local_rest * Quaternion(digit.axis, angle))

func primary_hand_basis(weapon_basis: Basis) -> Basis:
	return weapon_basis * RIGHT_GRIP * skeleton.get_bone_global_rest(arms[1].hand).basis

func pose_weapon(gun: Transform3D) -> void:
	gun.basis *= skeleton.get_bone_global_rest(emitter_id).basis
	write_global_pose(emitter_id, gun)

func weapon_pose(lift: float) -> Transform3D:
	var low := Vector3(4.50, 3.20, -5.10)
	var side_load := blend[4] - blend[3]
	var high := Vector3(2.02 + side_load*.06, 7.44 - blend[2]*.10, -5.98 - blend[1]*.06)
	high.x += aim_direction.x * 2.18
	high.y += aim_direction.y * 2.60
	var direction := Vector3(.12, -.27, -1).normalized().slerp(aim_direction, lift)
	var basis := Basis.looking_at(direction, Vector3.UP)
	return Transform3D(basis, low.lerp(high, lift) + Vector3(.25, 0, -1.09)*sin(PI*lift) + basis.z * recoil * .12)

func update_mounts() -> void:
	var head_delta := skeleton.get_bone_global_pose(visor_id) * skeleton.get_bone_global_rest(visor_id).affine_inverse()
	lens.global_transform = skeleton.global_transform * head_delta * lens_rest
	# The neck stops at 42 degrees. A bounded elevation bearing at the same
	# optical centre continues tracking beyond that stop without moving the eye.
	var gaze := requested_gaze(view_request)
	var tilt := clampf(gaze.y - head_angles.y, -.64, .74)
	optical_gaze = Basis(Vector3.UP, head_angles.x) * Basis(Vector3.RIGHT, head_angles.y + tilt)
	lens.global_basis = skeleton.global_basis * optical_gaze * lens_rest.basis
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
