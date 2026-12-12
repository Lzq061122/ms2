extends "res://integration/sim/airframe.gd"

const MODEL_PATH := "res://private_rx93/model.glb"
const PROFILE_PATH := "res://private_rx93/profile.json"
const Allocator = preload("res://integration/sim/rx93_allocation.gd")
# The palm sits on the right side of the grip. Fingers curl inward, across it.
const RIGHT_GRIP := Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)

var profile: Dictionary = {}
var boarding := 0.0
var carry_basis := Basis.IDENTITY
var optical_gaze := Basis.IDENTITY
var shield_id := -1
var support_blend := 0.0
var shield_link := MeshInstance3D.new()
# Matched to the imported thumb, index, middle, ring and little finger joints.
const SUPPORT_CURL := [[.356,.279], [.443,1.149,.237], [.766,1.127,.302], [.357,1.052,.26], [1.03,.468,.125]]
const PRIMARY_CURL := [[.439,.153], [.367,.248,.511], [.268,1.637,.851], [.453,1.196,.393], [.555,.623,1.246]]
var finger_chains: Array = []
var outlet_bindings: Array[Dictionary] = []

static func available() -> bool:
	return ResourceLoader.exists(MODEL_PATH, "PackedScene") and FileAccess.file_exists(PROFILE_PATH)

func configure_response(scale: float) -> void:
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
	support_grip_offset = Vector3(-1.80, -.33, 1.80)
	shield_id = skeleton.find_bone("シールド")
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
	carry_basis = Basis(Quaternion(Vector3.LEFT,Vector3(.08,-.66,-1).normalized())) * skeleton.get_bone_global_rest(arms[0].hand).basis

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

func advance_support(lift: float, raised: bool, delta: float) -> void:
	var align := aim_direction.angle_to(Vector3.FORWARD) < deg_to_rad(9.1)
	var engage := two_handed and raised and lift >= .99 and align
	support_blend = move_toward(support_blend,1.0 if engage else 0.0,delta * 1.85)

func braced() -> bool:
	if primary_error > .01: return false
	return support_weight >= .99 and support_error < .01 if two_handed else support_blend <= .001

func place_grips(gun: Transform3D, lift: float) -> void:
	var reach := smoothstep(.0, 1.0, support_blend)
	support_weight = smoothstep(.94,1.0,reach)
	weapon_transform = limit_grip_reach(arms[1], gun, primary_grip_offset)
	pose_weapon(weapon_transform)
	arms[1].bend_hint = Vector3(.48,-1.12,.03).lerp(Vector3(2.0,.83,-1.36), reach)
	primary_error = solve_arm(arms[1], weapon_transform * primary_grip_offset, primary_hand_basis(gun.basis), 1.0, 1.0)
	arms[0].bend_hint = Vector3(-.75,-.74,.08).lerp(Vector3(-2.,.83,-1.36),reach)
	var carry := Vector3(-4.52,3.1,-3.10)
	var socket := weapon_transform * support_grip_offset
	var goal := carry.lerp(socket,reach) + Vector3(-1.58,-1.48,-.23)*sin(PI*reach)
	var palm := gun.basis * Basis(Vector3.UP,.16) * Basis(Vector3.BACK, PI)
	var grip := palm * skeleton.get_bone_global_rest(arms[0].hand).basis
	solve_arm(arms[0], goal, carry_basis.slerp(grip.orthonormalized(),smoothstep(.0,.97,reach)), 1.0,-1.0)
	support_error = skeleton.get_bone_global_pose(arms[0].hand).origin.distance_to(socket)
	place_shield(reach)
	pose_fingers(smoothstep(.82, .967, reach))

func place_shield(reach: float) -> void:
	var elbow := skeleton.get_bone_global_pose(arms[0].lower).origin
	var wrist := skeleton.get_bone_global_pose(arms[0].hand).origin
	var joint := skeleton.get_bone_global_rest(shield_id)
	var swing := Basis(Vector3.UP, -.39*reach) * Basis(Vector3.RIGHT,.19 - .13*reach)
	var rotation := swing * Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
	var mount := elbow.lerp(wrist,.015)
	var bracket := mount - swing.x * 2.2
	shield_link.position = mount.lerp(bracket,.5)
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
	var low := Vector3(4.50,3.20,-5.10)
	var high := Vector3(3.61 + aim_direction.x*2.6,6.47 + aim_direction.y*2.9,-7.15)
	var brace := Vector3(.68,6.66,-6.55) + aim_direction * 2.01 + Vector3.BACK*2.01
	var reach := smoothstep(.0,1.0,support_blend)
	var direction := Vector3(.12,-.27,-1).normalized().slerp(aim_direction,lift)
	var basis := Basis.looking_at(direction,Vector3.UP) * Basis(Vector3.BACK,-.06*reach)
	var point := low.lerp(high,lift).lerp(brace,reach)
	point += Vector3(.32,0,-.72)*sin(PI*lift) - Vector3.BACK*.47*sin(PI*reach)
	var raised_pose := Transform3D(basis,point + basis.z*recoil*.10)
	if boarding<=0.:return raised_pose
	var lowered := Basis(Vector3.RIGHT,-1.33)
	return raised_pose.interpolate_with(Transform3D(lowered,Vector3(5.35,2.17,-1.22)-lowered*primary_grip_offset),boarding)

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
