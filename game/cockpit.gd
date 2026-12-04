extends Node3D

signal interaction(kind: String)

const CABIN = preload("res://content/cockpit.glb")
const DISPLAY = preload("res://cockpit_screen.gd")
const MFD_CENTER := Vector3(0.0, 1.008, -.697)
const MFD_SIZE := Vector2(.565, .256)
const TOUCH_CONTACT := MFD_CENTER + Vector3(.081, -.076, .001)
const BUTTON_CONTACT := Vector3(.397, 1.037, -.627)
const INDEX_TIP := Vector3(-.022, .073, -.151)
const ARM_UPPER := .302
const ARM_LOWER := .317
const PRESS_START := .60
const PRESS_END := .79
const RETURN_END := 1.38

var view: Camera3D
var detail_view: Camera3D
var inspection_view: Camera3D
var _torso: Node3D
var _key: Node3D
var _sticks: Array[Node3D]
var _pedals: Array[Node3D]
var _arms: Array[Array]
var _legs: Array[Array]
var _fingers: Array[Array]
var _mfd: Control
var _forward: Control
var _mfd_viewport: SubViewport
var _forward_viewport: SubViewport
var _rest_key: Vector3
var _rest_torso: Vector3
var _motion := Vector3.ZERO
var _load := Vector3.ZERO
var _turn := 0.0
var _brake := 0.0
var _reach_time := -1.0
var _reach_target := BUTTON_CONTACT
var _last_press_error := -1.0
var _reach_count := 0
var _return_count := 0
var _grip_error := 0.0
var _pedal_error := 0.0
var _page := false
var _screen_flash := 0.0
var _last_hand := Vector3.ZERO
var _last_right_grip := Vector3.ZERO
var _g_force_offset := 0.0
var _active := true


func _ready() -> void:
	var cabin := CABIN.instantiate() as Node3D
	add_child(cabin)
	_set_geometry_layers(cabin, 2)
	_torso = _take(cabin, "Torso")
	_key = _take(cabin, "ConfirmKey")
	_rest_torso = _torso.position
	_rest_key = _key.position
	_set_geometry_layers(_torso, 4)
	for side in ["L", "R"]:
		_sticks.append(_take(cabin, "Stick" + side))
		_pedals.append(_take(cabin, "Pedal" + side))
	for index in 2:
		_arms.append([_copy(cabin, "UpperArmMesh"), _copy(cabin, "LowerArmMesh"), _copy(cabin, "PalmMesh")])
		_legs.append([_copy(cabin, "ThighMesh"), _copy(cabin, "CalfMesh"), _copy(cabin, "BootMesh")])
		var hand: Array[Node3D] = []
		for joint in 14:
			hand.append(_copy(cabin, "FingerMesh"))
		_fingers.append(hand)
	for name in ["UpperArmMesh", "LowerArmMesh", "PalmMesh", "ThighMesh", "CalfMesh", "BootMesh", "FingerMesh"]:
		(cabin.find_child(name, true, false) as Node3D).hide()

	_forward = _screen(Vector3(0, 1.69, -1.678), Vector2(2.712, .976), Vector2i(1160, 418), true)
	_mfd = _screen(MFD_CENTER, MFD_SIZE, Vector2i(440, 201), false)
	_forward_viewport = _forward.get_parent() as SubViewport
	_mfd_viewport = _mfd.get_parent() as SubViewport
	view = _camera(Vector3(0, 1.643, .485), Vector3(0, 1.16, -1.65), 68)
	view.cull_mask = 2
	detail_view = _camera(Vector3(1.116, 1.57, -.39), Vector3(.161, 1.16, -.28), 59)
	inspection_view = _camera(Vector3(.04, .84, -.205), Vector3(0, .46, -.842), 68)
	_light(Vector3(0, 2.02, -.88), Color("9bd7fe"), 1.90, 3.1)
	_light(Vector3(-.94, 1.34, -.09), Color("a7d7ee"), .81, 2.00)
	_light(Vector3(.96, 1.28, .11), Color("f5cc9d"), 1.03, 1.86)
	_light(Vector3(0, .47, -.485), Color("91cada"), .28, 1.24)
	step(0, Vector3.ZERO, 0, Vector3.ZERO, 0, true)


func request_reach() -> void:
	_begin_reach(BUTTON_CONTACT)


func manual_target_position() -> Vector2:
	return view.unproject_position(to_global(TOUCH_CONTACT))


func try_click(screen_pos: Vector2) -> bool:
	if not _active or _reach_time >= 0.0:
		return false
	var from := to_local(view.project_ray_origin(screen_pos))
	var ray := global_basis.inverse() * view.project_ray_normal(screen_pos)
	if ray.z >= -.001:
		return false
	var impact := from + ray * ((MFD_CENTER.z - from.z) / ray.z)
	var offset := Vector2(impact.x - MFD_CENTER.x, impact.y - MFD_CENTER.y)
	if absf(offset.x) <= MFD_SIZE.x * .5 and offset.y <= -.056 and offset.y >= -.113:
		# The tab accepts clicks across its width. The nearby center of the tab
		# is the command target so both corners can be triggered comfortably.
		_begin_reach(TOUCH_CONTACT)
		return true
	var button := from + ray * ((BUTTON_CONTACT.z - from.z) / ray.z)
	if absf(button.x - BUTTON_CONTACT.x) <= .046 and absf(button.y - BUTTON_CONTACT.y) <= .046:
		request_reach()
		return true
	return false


func set_feed_context(texture: Texture2D) -> void:
	_forward.feed_texture = texture
	_forward.queue_redraw()


func set_active(active: bool) -> void:
	_active = active
	visible = active
	if _forward_viewport and _mfd_viewport:
		var mode := SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
		_forward_viewport.render_target_update_mode = mode
		_mfd_viewport.render_target_update_mode = mode


func step(delta: float, movement: Vector3, turn: float, local_accel: Vector3, speed: float, coupled: bool, actual_output: float = -1.0, braking: bool = false) -> void:
	if not _active:
		return
	var blend := 1.0 - exp(-delta * 15.0)
	_motion = _motion.lerp(movement, blend)
	_turn = lerpf(_turn, turn, blend)
	_brake = lerpf(_brake, 1.0 if braking else 0.0, blend)
	_load = _load.lerp(local_accel.limit_length(26.0), 1.0 - exp(-delta * 8.4))
	var pressing := false
	var reach := 0.0
	if _reach_time >= 0:
		var previous := _reach_time
		_reach_time += delta
		if _reach_time < PRESS_START:
			reach = smoothstep(0.0, PRESS_START, _reach_time)
		elif _reach_time <= PRESS_END:
			reach = 1.0
		else:
			reach = 1.0 - smoothstep(PRESS_END, RETURN_END, _reach_time)
		pressing = previous < PRESS_START and _reach_time >= PRESS_START
		if _reach_time >= RETURN_END:
			_reach_time = -1.0
			_return_count += 1

	var pose_reach := smoothstep(0.0, .91, reach)
	var load_offset := Vector3(-_load.x * .0028, -absf(_load.z) * .0009 - _load.y * .0017, -_load.z * .0025)
	_g_force_offset = load_offset.length()
	_torso.position = _rest_torso + load_offset
	_torso.rotation = Vector3(-pose_reach * .55 - _load.z * .0018, -pose_reach * .104, _load.x * -.0041)
	_key.position = _rest_key
	if _reach_target == BUTTON_CONTACT and _reach_time >= PRESS_START and _reach_time < PRESS_END:
		_key.position.z -= .009 * sin(inverse_lerp(PRESS_START, PRESS_END, _reach_time) * PI)

	_grip_error = 0.0
	_pedal_error = 0.0
	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		_pose_leg(index, side)
		_pose_arm(index, side, reach if index == 1 else 0.0)
	if pressing:
		_page = not _page
		_reach_count += 1
		_screen_flash = .5
		interaction.emit("screen" if _reach_target != BUTTON_CONTACT else "tap")

	_screen_flash = maxf(0.0, _screen_flash - delta)
	_forward.speed = speed
	_forward.coupled = coupled
	_forward.heading += _turn * delta
	_forward.slide += Vector2(_motion.x * -18.0, _motion.y * 15.0) * delta
	_forward.queue_redraw()
	_mfd.speed = speed
	_mfd.coupled = coupled
	_mfd.power = clampf(actual_output if actual_output >= 0.0 else local_accel.length() / 40.0, 0, 1)
	_mfd.propulsion_page = _page
	_mfd.received = _screen_flash
	_mfd.queue_redraw()

	view.position = Vector3(0, 1.643, .485) + load_offset * .43 + Vector3(.016, -.024, -.102) * pose_reach
	view.look_at(to_global(Vector3(0, 1.16 - pose_reach * .13, -1.65)))
	view.fov = 68.0 + clampf(-_load.z * .21, -.6, 5.0)


func diagnostics() -> Dictionary:
	var phase := "grip"
	if _reach_time >= 0.0:
		if _reach_time < PRESS_START:
			phase = "reach"
		elif _reach_time < PRESS_END:
			phase = "press"
		else:
			phase = "return"
	return {
		"phase": phase,
		"grip_error_m": _grip_error,
		"pedal_error_m": _pedal_error,
		"press_error_m": _last_press_error,
		"confirm_count": _reach_count,
		"reach_complete": _return_count,
		"right_wrist_m": _last_hand,
		"right_grip_target_m": _last_right_grip,
		"body_offset_m": _g_force_offset,
		"propulsion_page": _page,
	}


func _begin_reach(target: Vector3) -> void:
	if _reach_time < 0.0:
		_reach_target = target
		_reach_time = 0.0


func _pose_arm(index: int, side: float, reach: float) -> void:
	var stick := _sticks[index]
	stick.rotation = Vector3(_motion.z * .223, _turn * .17 if index == 1 else 0.0, -_motion.x * .22)
	var grip := stick.transform * Vector3(side * .026, .219, .085)
	var grip_basis := stick.basis * Basis(Vector3.FORWARD, side * .04)
	var wrist_basis := Basis(grip_basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, reach))
	var contact := _reach_target + Vector3(0, 0, _key.position.z - _rest_key.z)
	var point := contact - INDEX_TIP
	var leave_grip := grip + Vector3(side * .004, .032, .131)
	var inside_path := point + Vector3(-side * .285, .142, .094)
	var desired := grip.bezier_interpolate(leave_grip, inside_path, point, reach)
	var shoulder := _torso.transform * Vector3(side * .223, .622, -.115)
	# Pull the wrist clear of the control first, then carry it around the inner
	# edge of the grip while the elbow folds toward the center of the cabin.
	var grip_pole := Vector3(side * .75, -.79, .51)
	var reach_pole := Vector3(-side, -.90, .79)
	var pole := grip_pole.lerp(reach_pole, smoothstep(0.0, .54, reach))
	var solution := _joint(shoulder, desired, ARM_UPPER, ARM_LOWER, pole)
	var elbow := solution[0]
	var wrist := solution[1]
	var arm: Array = _arms[index]
	_bone(arm[0], shoulder, elbow, ARM_UPPER)
	_bone(arm[1], elbow, wrist, ARM_LOWER)
	(arm[2] as Node3D).transform = Transform3D(wrist_basis, wrist)
	var tip := _pose_fingers(index, side, Transform3D(wrist_basis, wrist), reach)
	if reach <= .001:
		_grip_error = maxf(_grip_error, wrist.distance_to(grip))
	if index == 1:
		_last_hand = wrist
		_last_right_grip = grip
		if _reach_time >= PRESS_START and _reach_time < PRESS_END:
			_last_press_error = tip.distance_to(contact)


func _pose_fingers(index: int, side: float, palm: Transform3D, reach: float) -> Vector3:
	var tip := Vector3.ZERO
	var joints: Array = _fingers[index]
	for digit in 4:
		var y := .019 + digit * .018
		var offset := .007 if digit == 0 else 0.0
		var grip := [Vector3(side * .041, y, -.020), Vector3(side * .028, y, -.061 + offset),
			Vector3(side * .003, y, -.102 + offset), Vector3(-side * .028, y, -.113 + offset)]
		var finger := [Vector3(side * .033, y, -.026), Vector3(side * .019, y - .014, -.048),
			Vector3(-side * .012, y - .016, -.054), Vector3(-side * .031, y - .013, -.041)]
		if digit == 3:
			finger = [Vector3(.026, .073, -.029), Vector3(.009, .076, -.072),
				Vector3(-.014, .074, -.112), INDEX_TIP]
		for segment in 3:
			var base := palm * (grip[segment] as Vector3).lerp(finger[segment], reach)
			var end := palm * (grip[segment + 1] as Vector3).lerp(finger[segment + 1], reach)
			_bone(joints[digit * 3 + segment], base, end, .035)
			if digit == 3 and segment == 2:
				tip = end
	var thumb_base := Vector3(-side * .040, .043, -.019)
	var thumb_joint := Vector3(-side * .065, .079, -.058).lerp(Vector3(-side * .053, .043, -.039), reach)
	var thumb_tip := Vector3(-side * .055, .108, -.080).lerp(Vector3(-side * .033, .034, -.066), reach)
	_bone(joints[12], palm * thumb_base, palm * thumb_joint, .035)
	_bone(joints[13], palm * thumb_joint, palm * thumb_tip, .035)
	return tip


func _pose_leg(index: int, side: float) -> void:
	var pedals := _pedals[index]
	var throttle := -_motion.z * .70 + side * _turn * .60 + _motion.y * .25
	var push := clampf(lerpf(throttle, -.60, _brake), -.68, 1.0)
	pedals.rotation.x = .22 * push
	var ankle := pedals.transform * Vector3(0, .107, .176)
	var hip := Vector3(side * .147, .78, .225)
	var solution := _joint(hip, ankle, .484, .489, Vector3(side * .37, .95, .19))
	var leg: Array = _legs[index]
	_bone(leg[0], hip, solution[0], .427)
	_bone(leg[1], solution[0], solution[1], .417)
	(leg[2] as Node3D).transform = Transform3D(pedals.basis * Basis(Vector3.RIGHT, -.13), solution[1])
	_pedal_error = maxf(_pedal_error, solution[1].distance_to(ankle))


func _joint(base: Vector3, target: Vector3, upper: float, lower: float, pole: Vector3) -> Array[Vector3]:
	var axis := (target - base).normalized()
	var length := clampf(base.distance_to(target), .054, upper + lower - .001)
	var span := (length * length + upper * upper - lower * lower) / (2.0 * length)
	var height := sqrt(maxf(upper * upper - span * span, 0.0))
	var bend := (pole - axis * axis.dot(pole)).normalized()
	return [base + axis * span + bend * height, base + axis * length]


func _bone(node: Node3D, start: Vector3, finish: Vector3, length: float) -> void:
	var axis := (finish - start).normalized()
	var outward := Vector3.BACK if absf(axis.dot(Vector3.BACK)) < .90 else Vector3.UP
	var normal := (outward - axis * outward.dot(axis)).normalized()
	var frame := Basis(axis.cross(normal), axis, normal)
	frame.y *= start.distance_to(finish) / length
	node.transform = Transform3D(frame, start)


func _screen(at: Vector3, meters: Vector2, pixels: Vector2i, forward: bool) -> Control:
	var display_viewport := SubViewport.new()
	display_viewport.size = pixels
	display_viewport.disable_3d = true
	display_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(display_viewport)
	var display: Control = DISPLAY.new()
	display.is_forward = forward
	display_viewport.add_child(display)
	var surface := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = meters
	surface.mesh = quad
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = display_viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	surface.material_override = material
	surface.layers = 2
	add_child(surface)
	surface.position = at
	return display


func _camera(at: Vector3, towards: Vector3, fov: float) -> Camera3D:
	var camera := Camera3D.new()
	camera.near = .043
	camera.far = 38
	camera.fov = fov
	camera.cull_mask = 6
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("111d25")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("adc0c6")
	environment.ambient_light_energy = .30
	camera.environment = environment
	add_child(camera)
	camera.position = at
	camera.look_at(to_global(towards))
	return camera


func _light(at: Vector3, color: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.light_specular = .31
	light.light_cull_mask = 6
	light.layers = 6
	light.omni_range = radius
	light.omni_attenuation = 1.6
	add_child(light)
	light.position = at


func _take(cabin: Node3D, name: String) -> Node3D:
	var item := cabin.find_child(name, true, false) as Node3D
	item.reparent(self, false)
	return item


func _copy(cabin: Node3D, name: String) -> Node3D:
	var original := cabin.find_child(name, true, false)
	var item := original.duplicate() as Node3D
	add_child(item)
	return item


func _set_geometry_layers(root: Node, layers: int) -> void:
	if root is VisualInstance3D:
		root.layers = layers
	for child in root.get_children():
		_set_geometry_layers(child, layers)
