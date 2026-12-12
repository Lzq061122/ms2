extends Node3D
## Presentation for the original FT-01 flight test article.
## The parent owns movement and firing. This rig supplies the visible nozzle
## transforms, a real muzzle, and the hands that follow the weapon grips.

const Ft01 = preload("res://ft01_spec.gd")
const MODEL = Ft01.MODEL
const POSE_NAMES = ["Idle", "Boost", "Brake", "StrafeLeft", "StrafeRight", "TurnLeft", "TurnRight", "Aim"]
const MUZZLE = Ft01.MUZZLE
const PRIMARY_GRIP = Ft01.PRIMARY_GRIP
const SUPPORT_GRIP = Ft01.SUPPORT_GRIP
const PRIMARY_PALM = Ft01.PRIMARY_PALM
const SUPPORT_PALM = Ft01.SUPPORT_PALM
const AIM_LIMIT := 0.46

var primary_grip_offset := PRIMARY_GRIP - PRIMARY_PALM
var support_grip_offset := SUPPORT_GRIP - SUPPORT_PALM
var muzzle_local := MUZZLE
var two_handed := true
var muzzle: Marker3D
var skeleton: Skeleton3D
var clips: Dictionary = {}
var blend: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var arms: Array[Dictionary] = []
var engines: Array[Dictionary] = []
var chassis_id: int
var emitter_id: int
var visor_id: int
var chassis_rest_inverse: Transform3D
var aim_response := 17.0
var aim_direction := Vector3.FORWARD
var clock := 0.0
var primary_error := 0.0
var support_error := 0.0
var support_weight := 0.0
var weapon_transform := Transform3D.IDENTITY
var max_plume_power := 0.0
var yaw_plume_power := 0.0
var recoil := 0.0
var sample_pose := "Idle"


func _ready() -> void:
	var imported: Node3D = MODEL.instantiate()
	add_child(imported)
	skeleton = imported.find_children("*", "Skeleton3D", true, false)[0]
	var library: AnimationPlayer = imported.find_children("*", "AnimationPlayer", true, false)[0]
	for pose_name in POSE_NAMES:
		assert(library.has_animation(pose_name), "Missing Blender-authored pose " + pose_name)
		library.play(pose_name)
		library.advance(0.0)
		var frame: Array[Quaternion] = []
		for bone_id in range(skeleton.get_bone_count()):
			frame.append(skeleton.get_bone_pose_rotation(bone_id))
		clips[pose_name] = frame
	library.stop()
	library.active = false
	for side in ["L", "R"]:
		var upper_id := skeleton.find_bone("UpperArm_" + side)
		var lower_id := skeleton.find_bone("ForeArm_" + side)
		var hand_id := skeleton.find_bone("Hand_" + side)
		var upper_axis := skeleton.get_bone_global_rest(lower_id).origin - skeleton.get_bone_global_rest(upper_id).origin
		var lower_axis := skeleton.get_bone_global_rest(hand_id).origin - skeleton.get_bone_global_rest(lower_id).origin
		arms.append({
			"upper": upper_id, "lower": lower_id, "hand": hand_id,
			"upper_axis": upper_axis, "lower_axis": lower_axis,
		})
	chassis_id = skeleton.find_bone("Chassis")
	visor_id = skeleton.find_bone("Visor")
	emitter_id = skeleton.find_bone("Emitter")
	chassis_rest_inverse = skeleton.get_bone_global_rest(chassis_id).affine_inverse()
	muzzle = Marker3D.new()
	muzzle.name = "PrototypeBeamMuzzle"
	add_child(muzzle)
	for side in [-1.0, 1.0]:
		install_nozzle(Vector3(side * 1.73, 1.95, 3.23), Vector3.FORWARD, 0.62, 7.8)
		install_nozzle(Vector3(side * 1.91, 1.46, -1.57), Vector3.BACK, 0.33, 5.0)
		install_nozzle(Vector3(side * 2.70, 2.17, 2.16), Vector3.LEFT * side, 0.28, 4.8)
		install_nozzle(Vector3(side * 1.83, 0.84, 2.12), Vector3.UP, 0.31, 4.6)
		install_nozzle(Vector3(side * 1.36, 4.04, 2.16), Vector3.DOWN, 0.22, 3.7)
	step(0.0, Vector3.ZERO, 0.0, Vector3.FORWARD, 0.0, Vector3.ZERO, 0.0)


func step(delta: float, local_accel: Vector3, turn: float, aim: Vector3, aim_weight: float, thrust: Vector3, shot_pulse: float) -> void:
	clock += delta
	var response := 1.0 - exp(-8.5 * delta)
	var active_thrust := thrust.limit_length(1.0)
	var body_load := (active_thrust * 0.82 + (local_accel / 46.0).limit_length(1.0) * 0.18).limit_length(1.0)
	var weights := [
		0.0, maxf(-body_load.z, 0.0), maxf(body_load.z, 0.0),
		maxf(-body_load.x, 0.0), maxf(body_load.x, 0.0),
		maxf(turn, 0.0) * 0.8, maxf(-turn, 0.0) * 0.8, clampf(aim_weight, 0.0, 1.0),
	]
	for i in range(1, blend.size()):
		blend[i] = lerpf(blend[i], weights[i], response)
	sample_pose = POSE_NAMES[blend.find(blend.max())] if blend.max() > 0.12 else "Idle"
	blend_poses()

	var steady_aim := aim.normalized() if aim.length_squared() > 0.001 else Vector3.FORWARD
	if steady_aim.dot(Vector3.FORWARD) < cos(AIM_LIMIT):
		var lateral := Vector3(steady_aim.x, steady_aim.y, 0.0)
		if lateral.length_squared() < 0.000001:
			lateral = Vector3.RIGHT
		steady_aim = Vector3.FORWARD * cos(AIM_LIMIT) + lateral.normalized() * sin(AIM_LIMIT)
	aim_direction = aim_direction.lerp(steady_aim, 1.0 - exp(-aim_response * delta)).normalized()
	# The caller already times the raise. Use that same progress for the grip
	# and barrel so fire readiness and the visible pose agree on the first shot.
	var lift := smoothstep(0.02, 0.94, aim_weight)
	recoil = maxf(clampf(shot_pulse, 0.0, 1.0), recoil * exp(-10.0 * delta))
	var gun := weapon_pose(lift)
	place_grips(gun, lift)
	gun = weapon_transform

	muzzle.global_transform = skeleton.global_transform * gun * Transform3D(Basis.IDENTITY, muzzle_local)
	update_nozzles(active_thrust, clampf(turn, -1.0, 1.0))


func place_grips(gun: Transform3D, lift: float) -> void:
	var support_reach := smoothstep(0.19, 0.74, lift) if two_handed else 0.0
	support_weight = smoothstep(0.70, 0.94, lift) if two_handed else 0.0
	gun = limit_grip_reach(arms[1], gun, primary_grip_offset)
	if support_reach > 0.05:
		gun = limit_grip_reach(arms[0], gun, support_grip_offset, support_reach)
	weapon_transform = gun
	pose_weapon(gun)
	primary_error = solve_arm(arms[1], gun * primary_grip_offset, primary_hand_basis(gun.basis), 1.0, 1.0)
	support_error = solve_arm(arms[0], gun * support_grip_offset, gun.basis, support_reach, -1.0) if two_handed else 0.0


func pose_weapon(gun: Transform3D) -> void:
	write_global_pose(emitter_id, gun)


func primary_hand_basis(weapon_basis: Basis) -> Basis:
	return weapon_basis


func weapon_pose(lift: float) -> Transform3D:
	var carry_direction := Vector3(0.16 - blend[3] * 0.18, -0.74 + blend[2] * 0.32, -1.0).normalized()
	var barrel_direction := carry_direction.lerp(aim_direction, lift).normalized()
	var gun_basis := Basis.looking_at(barrel_direction, Vector3.UP)
	var carrier := Vector3(3.47, -0.67, -1.18).lerp(Vector3(1.38, 2.66, -2.63), lift)
	carrier.x += (blend[4] - blend[3]) * (1.0 - lift) * 0.42
	carrier.y += (blend[2] * 0.76 - blend[1] * 0.10) * (1.0 - lift)
	carrier.z += blend[1] * (1.0 - lift) * 0.43
	carrier.y += sin(clock * 2.9) * 0.036
	carrier += gun_basis.z * recoil * 0.43
	gun_basis = gun_basis.rotated(gun_basis.x, recoil * 0.069)
	return Transform3D(gun_basis, carrier)


func blend_poses() -> void:
	var total := 1.0
	for index in range(1, blend.size()):
		total += blend[index] * 3.35
	for bone_id in range(skeleton.get_bone_count()):
		var rest: Quaternion = clips["Idle"][bone_id]
		var result := rest
		var accumulated := 1.0
		for index in range(1, blend.size()):
			var weight := blend[index] * 3.35
			if weight <= 0.001:
				continue
			var pose_rotation: Quaternion = clips[POSE_NAMES[index]][bone_id]
			accumulated += weight
			result = result.slerp(pose_rotation, weight / accumulated)
		skeleton.set_bone_pose_rotation(bone_id, result)
	var glance := sin(clock * 1.64) * 0.012 / total
	skeleton.set_bone_pose_rotation(visor_id, skeleton.get_bone_pose_rotation(visor_id) * Quaternion(Vector3.UP, glance))


func limit_grip_reach(arm: Dictionary, gun: Transform3D, anchor: Vector3, weight: float = 1.0) -> Transform3D:
	var shoulder := skeleton.get_bone_global_pose(arm.upper).origin
	var primary := gun * anchor - shoulder
	var upper: Vector3 = arm.upper_axis
	var lower: Vector3 = arm.lower_axis
	var limit := (upper.length() + lower.length()) * 0.96
	if primary.length() > limit:
		gun.origin -= primary.normalized() * (primary.length() - limit) * weight
	return gun


func solve_arm(arm: Dictionary, goal: Vector3, grip_basis: Basis, weight: float, side: float) -> float:
	var current_hand := skeleton.get_bone_global_pose(arm.hand)
	if weight <= 0.001:
		return current_hand.origin.distance_to(goal)
	var upper_axis: Vector3 = arm.upper_axis
	var lower_axis: Vector3 = arm.lower_axis
	var shoulder := skeleton.get_bone_global_pose(arm.upper).origin
	var contact := current_hand.origin.lerp(goal, weight)
	var reach := contact - shoulder
	var direction := reach.normalized()
	var upper_length := upper_axis.length()
	var lower_length := lower_axis.length()
	var distance := clampf(reach.length(), 0.25, upper_length + lower_length - 0.035)
	var bend_hint: Vector3 = arm.get("bend_hint", Vector3(side * 0.52, -1.05, 0.27))
	var perpendicular := (bend_hint - direction * bend_hint.dot(direction)).normalized()
	var along := (upper_length * upper_length - lower_length * lower_length + distance * distance) / (2.0 * distance)
	var height := sqrt(maxf(0.0, upper_length * upper_length - along * along))
	var elbow := shoulder + direction * along + perpendicular * height
	var wrist := shoulder + direction * distance
	var upper_rotation := Quaternion(upper_axis.normalized(), (elbow - shoulder).normalized())
	var lower_rotation := Quaternion(lower_axis.normalized(), (wrist - elbow).normalized())
	var upper_rest := skeleton.get_bone_global_rest(arm.upper).basis.orthonormalized()
	var lower_rest := skeleton.get_bone_global_rest(arm.lower).basis.orthonormalized()
	write_global_pose(arm.upper, Transform3D(Basis(upper_rotation) * upper_rest, shoulder))
	write_global_pose(arm.lower, Transform3D(Basis(lower_rotation) * lower_rest, elbow))
	var hand_basis := current_hand.basis.orthonormalized().slerp(grip_basis, weight)
	write_global_pose(arm.hand, Transform3D(hand_basis, wrist))
	return skeleton.get_bone_global_pose(arm.hand).origin.distance_to(goal)


func write_global_pose(bone_id: int, pose: Transform3D) -> void:
	var parent := skeleton.get_bone_parent(bone_id)
	var pose_local := skeleton.get_bone_global_pose(parent).affine_inverse() * pose if parent >= 0 else pose
	skeleton.set_bone_pose(bone_id, pose_local)


func install_nozzle(point: Vector3, force: Vector3, opening: float, length: float) -> void:
	var assembly := Node3D.new()
	add_child(assembly)
	assembly.visible = false
	var outer := create_exhaust(assembly, Color(0.06, 0.47, 0.96, 0.22), 1.0, 0.048)
	var mantle := create_exhaust(assembly, Color(0.10, 0.73, 1.0, 0.42), 0.76, 0.055)
	var core := create_exhaust(assembly, Color(0.52, 0.95, 1.0, 0.85), 0.42, 0.07)
	engines.append({
		"point": point, "force": force, "length": length, "opening": opening,
		"assembly": assembly, "jets": [outer, mantle, core], "power": 0.0,
	})


func create_exhaust(assembly: Node3D, tint: Color, base_radius: float, tip_radius: float) -> MeshInstance3D:
	var jet := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = tip_radius
	cone.bottom_radius = base_radius
	cone.height = 1.0
	cone.radial_segments = 12
	cone.rings = 1
	jet.mesh = cone
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gas := StandardMaterial3D.new()
	gas.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gas.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gas.albedo_color = tint
	jet.material_override = gas
	assembly.add_child(jet)
	return jet


func update_nozzles(thrust: Vector3, turn: float) -> void:
	max_plume_power = 0.0
	yaw_plume_power = 0.0
	var chassis := skeleton.get_bone_global_pose(chassis_id) * chassis_rest_inverse
	for engine in engines:
		var force: Vector3 = engine.force
		var mouth: Vector3 = engine.point
		var linear_power := maxf(0.0, thrust.dot(force))
		var yaw_power := maxf(0.0, -signf(mouth.x) * force.z * turn) * 0.46
		var power := minf(1.0, linear_power + yaw_power)
		engine.power = linear_power
		max_plume_power = maxf(max_plume_power, power)
		yaw_plume_power = maxf(yaw_plume_power, yaw_power)
		var assembly: Node3D = engine.assembly
		assembly.position = skeleton.position + skeleton.basis * (chassis * mouth)
		assembly.visible = power > 0.028
		if not assembly.visible:
			continue
		assembly.basis = Basis(Quaternion(Vector3.UP, -force))
		var variation := 0.93 + 0.12 * sin(clock * 46.0 + assembly.position.x * 4.0)
		var base_length := float(engine.length) * power * variation
		var opening := float(engine.opening) * (0.65 + power * 0.69)
		for layer in range(3):
			var jet: MeshInstance3D = engine.jets[layer]
			var reach := base_length * (1.0 - layer * 0.22)
			jet.position = Vector3.UP * reach * 0.5
			jet.scale = Vector3(opening, reach, opening)


func active_nozzles() -> Array[Dictionary]:
	var active: Array[Dictionary] = []
	for engine in engines:
		if engine.power <= 0.028:
			continue
		var assembly: Node3D = engine.assembly
		active.append({"position": assembly.global_position,
			"force_direction": (global_basis * Vector3(engine.force)).normalized(),
			"power": engine.power})
	return active


func diagnostics() -> Dictionary:
	return {
		"pose": sample_pose,
		"primary_contact_m": primary_error,
		"support_contact_m": support_error,
		"support_grip_weight": support_weight,
		"active_nozzles": active_nozzles().size(),
		"max_nozzle_power": max_plume_power,
		"yaw_nozzle_power": yaw_plume_power,
		"skeleton_bones": skeleton.get_bone_count(),
		"blender_poses": clips.size(),
		"chassis_tilt_deg": rad_to_deg(skeleton.get_bone_global_pose(chassis_id).basis.y.angle_to(Vector3.UP)),
		"muzzle_forward": -muzzle.global_basis.z,
	}
