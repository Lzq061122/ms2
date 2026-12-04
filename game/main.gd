extends Node3D

const Flight := preload("res://flight.gd")
const TestRange := preload("res://range.gd")
const Beam := preload("res://beam.gd")
const HUD := preload("res://hud.gd")
const Replay := preload("res://replay.gd")
const Cockpit := preload("res://cockpit.gd")
const Mech := preload("res://mech.gd")
const Sound := preload("res://sound.gd")
const BINDINGS := {
	"forward": KEY_W, "reverse": KEY_S, "strafe_left": KEY_A, "strafe_right": KEY_D,
	"ascend": KEY_SPACE, "descend": KEY_CTRL, "yaw_left": KEY_Q, "yaw_right": KEY_E,
	"brake": KEY_SHIFT, "mode": KEY_C, "detail": KEY_V, "manual": KEY_F,
	"interact": KEY_R, "fire": MOUSE_BUTTON_LEFT, "aim": MOUSE_BUTTON_RIGHT,
	"show_a": KEY_1, "show_b": KEY_2, "show_c": KEY_3, "help": KEY_H, "inspect": KEY_I
}
const CAPTURES := {"A": [1.7, 2.97, 4.25, 7.55, 8.16, 11.51, 12.30], "B": [1.00, 2.15, 4.52, 6.45, 8.20, 11.24, 12.31, 13.85], "C": [2.25, 6.65, 8.12, 11.63, 13.60]}

var ship := Flight.new()
var stage := TestRange.new()
var effects := Beam.new()
var mech := Mech.new()
var cockpit := Cockpit.new()
var sound := Sound.new()
var interface := HUD.new()
var replay := Replay.new()
var chase := Camera3D.new()
var monitor_camera := Camera3D.new()
var monitor_view := SubViewport.new()
var use_real_monitor := false
var prototype := "A"
var play_replay := false
var detail := false
var pedal_view := false
var show_help := true
var is_headless := false
var elapsed := 0.0
var aim_weight := 0.0
var was_aiming := false
var aim_offset := Vector2.ZERO
var recoil := 0.0
var cooldown := 0.0
var shot_count := 0
var hit_count := 0
var phase := "Ready"
var capture_dir := ""
var telemetry_path := ""
var captures := 0
var screenshot_pending := false
var finished := false
var ticks := 0
var real_start := 0
var events: Array[Dictionary] = []
var states: Array[Dictionary] = []
var frame_intervals: Array[float] = []
var frame_time := 0
var pressed_last: Dictionary = {}
var audio_record_path := ""
var capture_clock := "real clock"
var audio_recorder: AudioEffectRecord

func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--prototype="):
			prototype = argument.get_slice("=", 1).to_upper()
		elif argument == "--replay":
			play_replay = true
		elif argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
		elif argument.begins_with("--telemetry="):
			telemetry_path = argument.trim_prefix("--telemetry=")
		elif argument.begins_with("--wav="):
			audio_record_path = argument.trim_prefix("--wav=")
		elif argument == "--fixed-capture":
			capture_clock = "fixed simulation"
	if prototype not in Replay.RUN_TIME:
		push_error("Choose prototype A, B or C.")
		get_tree().quit(2)
		return
	is_headless = DisplayServer.get_name() == "headless"
	make_inputs()
	add_child(stage)
	add_child(ship)
	ship.add_child(mech)
	add_child(effects)
	cockpit.position = Vector3(0.0, -300.0, 0.0)
	add_child(cockpit)
	cockpit.interaction.connect(cockpit_event)
	add_child(sound)
	make_cameras()
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(interface)
	select_view(true)
	if audio_record_path != "":
		audio_recorder = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, audio_recorder)
		audio_recorder.set_recording_active(true)
	print("REGZ V2 prototype=", prototype, " | display=", DisplayServer.get_name(), " | renderer=", RenderingServer.get_current_rendering_method(), " | gpu=", RenderingServer.get_video_adapter_name(), " | physics=", ProjectSettings.get_setting("physics/3d/physics_engine"))
	real_start = Time.get_ticks_usec()
	frame_time = real_start

func make_inputs() -> void:
	for action: String in BINDINGS:
		InputMap.add_action(action)
		if action in ["fire", "aim"]:
			var button := InputEventMouseButton.new()
			button.button_index = BINDINGS[action]
			InputMap.action_add_event(action, button)
		else:
			var key := InputEventKey.new()
			key.physical_keycode = BINDINGS[action]
			InputMap.action_add_event(action, key)

func make_cameras() -> void:
	chase.fov = 53.0
	chase.near = 0.22
	chase.far = 1800.0
	chase.cull_mask = 1
	add_child(chase)
	monitor_view.size = Vector2i(640, 360)
	monitor_view.world_3d = get_viewport().world_3d
	monitor_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(monitor_view)
	monitor_camera.fov = 77.0
	monitor_camera.near = 0.25
	monitor_camera.far = 1700.0
	monitor_camera.cull_mask = 1
	monitor_view.add_child(monitor_camera)
	monitor_camera.make_current()
	if cockpit.has_method("set_feed_context"):
		cockpit.call("set_feed_context", monitor_view.get_texture())
		use_real_monitor = true

func inside() -> bool:
	return prototype == "A" or (prototype == "C" and not detail)

func select_view(reset_camera := false) -> void:
	if cockpit.has_method("set_active"):
		cockpit.call("set_active", inside())
	var eye: Camera3D = chase
	if inside():
		eye = cockpit.view
		if prototype == "A" and detail and cockpit.get("detail_view") is Camera3D:
			eye = cockpit.get("detail_view")
		if prototype == "A" and pedal_view and cockpit.get("inspection_view") is Camera3D:
			eye = cockpit.get("inspection_view")
	eye.make_current()
	monitor_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if inside() and use_real_monitor and not is_headless else SubViewport.UPDATE_DISABLED
	if reset_camera:
		move_cameras(1.0)
	if not is_headless and not play_replay:
		update_pointer()

func update_pointer() -> void:
	var mouse_mode := Input.MOUSE_MODE_VISIBLE if inside() and Input.is_action_pressed("manual") else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != mouse_mode:
		Input.mouse_mode = mouse_mode

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().quit()
	if play_replay:
		return
	if event is InputEventMouseMotion and not inside() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		aim_offset -= event.relative * 0.00165
		aim_offset = aim_offset.clamp(Vector2(-0.63, -0.46), Vector2(0.63, 0.46))
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and inside() and Input.is_action_pressed("manual"):
		click_screen(event.position)
		get_viewport().set_input_as_handled()

func just_pressed(action: String) -> bool:
	var down := Input.is_action_pressed(action)
	var result := down and not bool(pressed_last.get(action, false))
	pressed_last[action] = down
	return result

func read_controls() -> void:
	if not play_replay:
		if not is_headless:
			update_pointer()
		for name: String in ["A", "B", "C"]:
			if just_pressed("show_" + name.to_lower()) and name != prototype:
				prototype = name
				detail = false
				pedal_view = false
				select_view(true)
	if just_pressed("help"):
		show_help = not show_help
	if just_pressed("detail"):
		detail = not detail
		pedal_view = false
		select_view()
		record_event("view", {"interior": inside(), "detail": detail})
	if just_pressed("inspect") and prototype == "A":
		pedal_view = not pedal_view
		detail = false
		select_view()
		record_event("pedal_view", {"active": pedal_view})
	if just_pressed("mode"):
		ship.coupled = not ship.coupled
		sound.event("mode")
		record_event("flight_mode", {"coupled": ship.coupled})
	if just_pressed("interact") and inside():
		cockpit.request_reach()
		record_event("reach_request")

func _physics_process(delta: float) -> void:
	if finished:
		return
	ticks += 1
	elapsed = ticks * delta
	if play_replay:
		replay.step(self, prototype, elapsed)
	read_controls()
	var movement := Vector3(Input.get_axis("strafe_left", "strafe_right"), Input.get_axis("descend", "ascend"), Input.get_axis("forward", "reverse")).limit_length()
	var yaw := Input.get_axis("yaw_right", "yaw_left")
	var want_aim := Input.is_action_pressed("aim") or (Input.is_action_pressed("fire") and not Input.is_action_pressed("manual"))
	if want_aim and not inside() and absf(aim_offset.x) > 0.49:
		yaw = clampf(yaw + aim_offset.x * 1.35, -1.0, 1.0)
		aim_offset.x = move_toward(aim_offset.x, signf(aim_offset.x) * 0.43, delta * 0.54)
	ship.drive(delta, movement, yaw, Input.is_action_pressed("brake"))
	var aim := Vector3(-aim_offset.x, aim_offset.y, -1.0).normalized()
	if play_replay and replay.aim_at_target:
		var aim_origin := mech.muzzle.global_position if mech.muzzle else ship.global_position + Vector3(0, 3, -5)
		aim = (ship.global_basis.inverse() * (stage.target.global_position - aim_origin)).normalized()
	if want_aim and not was_aiming:
		sound.event("aim")
		record_event("aim_start")
	was_aiming = want_aim
	aim_weight = move_toward(aim_weight, float(want_aim), delta / (0.52 if want_aim else 0.73))
	recoil = move_toward(recoil, 0.0, delta * 3.6)
	cooldown = maxf(0.0, cooldown - delta)
	mech.step(delta, ship.local_accel, ship.turn_load, aim, aim_weight, ship.thrust, recoil)
	if want_aim and Input.is_action_pressed("fire") and aim_weight >= 0.96 and cooldown <= 0.0 and not Input.is_action_pressed("manual"):
		fire()
	cockpit.step(delta, movement, ship.turn_load, ship.measured_accel, ship.linear_velocity.length(), ship.coupled, ship.thrust.length(), ship.braking)
	sound.step(delta, ship.thrust, ship.braking, inside())
	move_cameras(delta)
	phase = phase_name(movement)
	if ticks % 3 == 0 and (play_replay or telemetry_path != ""):
		states.append(snapshot())
	if play_replay and elapsed >= float(Replay.RUN_TIME[prototype]):
		finish()

func fire() -> void:
	var muzzle: Node3D = mech.muzzle
	if not muzzle:
		return
	var start := muzzle.global_position
	var forward := -muzzle.global_basis.z.normalized()
	var end := start + forward * 420.0
	var query := PhysicsRayQueryParameters3D.create(start, end, 2, [ship.get_rid()])
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	var hit := not result.is_empty()
	if hit:
		end = result["position"]
		stage.impact()
		sound.event("impact")
		hit_count += 1
	effects.fire(start, end, hit)
	sound.event("fire")
	shot_count += 1
	cooldown = 0.64
	recoil = 1.0
	record_event("fire", {"hit": hit, "from": vector_list(start), "to": vector_list(end), "direction": vector_list(forward), "aim_weight": aim_weight, "target_offset_m": (stage.target.global_position - start).cross(forward).length()})

func cockpit_event(kind: String) -> void:
	sound.event("confirm" if kind == "screen" else kind)
	record_event("cockpit_" + kind)

func replay_screen_click() -> void:
	if cockpit.has_method("manual_target_position"):
		var point: Vector2 = cockpit.call("manual_target_position")
		click_screen(point)

func click_screen(point: Vector2) -> void:
	if inside() and Input.is_action_pressed("manual"):
		var accepted: bool = cockpit.try_click(point)
		record_event("manual_click", {"pixel": [point.x, point.y], "accepted": accepted})

func move_cameras(delta: float) -> void:
	var center := ship.global_position + ship.global_basis * Vector3(0, 0.8, -1.2)
	var yaw := 1.36 if detail else 0.60
	var rise := 4.1 if detail else 6.9
	var distance := 26.0 if detail else 28.0
	if play_replay and prototype == "B" and elapsed < 0.4:
		yaw = lerpf(0.83, yaw, elapsed / 0.4)
	var offset := Vector3(sin(yaw) * distance, rise, cos(yaw) * distance)
	var camera_blend := 1.0 - exp(-delta * 5.6)
	chase.global_position = chase.global_position.lerp(ship.global_position + ship.global_basis * offset, camera_blend)
	chase.look_at(center + ship.linear_velocity.limit_length(100.0) * 0.036, Vector3.UP)
	chase.fov = lerpf(chase.fov, (51.0 if detail else 56.0) + ship.linear_velocity.length() * 0.075 + recoil * 1.45, camera_blend)
	monitor_camera.global_transform = ship.global_transform.translated_local(Vector3(0, 6.9, -2.12))
	monitor_camera.fov = 76.0 + ship.linear_velocity.length() * 0.055

func phase_name(movement: Vector3) -> String:
	if recoil > 0.0:
		return "FIRING"
	if aim_weight > 0.01:
		return "AIM / RECOVER"
	if ship.braking:
		return "COUNTERTHRUST"
	if absf(ship.turn_load) > 0.11:
		return "YAW"
	if absf(movement.x) > 0.2:
		return "LATERAL THRUST"
	if absf(movement.z) > 0.2 or absf(movement.y) > 0.2:
		return "THRUST"
	if ship.linear_velocity.length() > 3.0:
		return "COAST"
	return "STATION HOLD" if ship.coupled else "FREE DRIFT"

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if frame_time > 0 and frame_intervals.size() < 12020 and not finished:
		frame_intervals.append((now - frame_time) / 1000.0)
	frame_time = now
	var screen_point := Vector2(-100.0, -100.0)
	if not inside() and mech.muzzle and aim_weight > 0.15:
		var gun: Node3D = mech.muzzle
		var bore := -gun.global_basis.z.normalized()
		var depth := (stage.target.global_position - gun.global_position).dot(bore)
		var point := gun.global_position + bore * maxf(28.0, depth)
		if not chase.is_position_behind(point):
			screen_point = chase.unproject_position(point)
	var target_point := Vector2(-100.0, -100.0)
	if not inside() and not chase.is_position_behind(stage.target.global_position):
		target_point = chase.unproject_position(stage.target.global_position)
	interface.update_state(prototype, detail, pedal_view, inside(), ship.linear_velocity.length(), ship.thrust, ship.coupled, phase, aim_weight, shot_count, hit_count, screen_point, target_point, show_help, Input.is_action_pressed("manual"), sound.diagnostics() if prototype == "C" else {})
	if play_replay and not is_headless and capture_dir != "" and captures < CAPTURES[prototype].size() and elapsed >= CAPTURES[prototype][captures] and not screenshot_pending:
		save_frame()

func save_frame() -> void:
	screenshot_pending = true
	var time := elapsed
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	var suffix := "%03d" % int(round(time * 10.0))
	picture.save_png(capture_dir.path_join("%s_%s.png" % [prototype, suffix]))
	captures += 1
	screenshot_pending = false

func record_event(kind: String, payload := {}) -> void:
	var data := payload.duplicate()
	data["time"] = elapsed
	data["kind"] = kind
	events.append(data)

func vector_list(vector: Vector3) -> Array[float]:
	return [vector.x, vector.y, vector.z]

func snapshot() -> Dictionary:
	var alignment := 1.0
	var thrust_world := ship.global_basis * ship.thrust.normalized()
	for nozzle: Dictionary in mech.active_nozzles():
		var direction: Vector3 = nozzle["force_direction"]
		alignment = minf(alignment, direction.dot(thrust_world))
	return {"time": elapsed, "phase": phase, "interior": inside(), "coupled": ship.coupled, "braking": ship.braking,
		"position": vector_list(ship.position), "velocity": vector_list(ship.linear_velocity), "yaw": ship.rotation.y,
		"thrust": vector_list(ship.thrust), "accel": vector_list(ship.measured_accel), "aim": aim_weight, "recoil": recoil,
		"nozzle_alignment_min_dot": alignment, "cockpit": cockpit.diagnostics(), "mech": mech.diagnostics(), "sound": sound.diagnostics()}

func finish() -> void:
	finished = true
	if audio_recorder:
		audio_recorder.set_recording_active(false)
		var wav := audio_recorder.get_recording()
		if wav:
			wav.save_to_wav(audio_record_path)
	if telemetry_path != "":
		var output := FileAccess.open(telemetry_path, FileAccess.WRITE)
		if output:
			var result := {"prototype": prototype, "events": events, "states": states, "capture_clock": capture_clock,
				"wall_seconds": (Time.get_ticks_usec() - real_start) / 1000000.0, "seconds": elapsed, "frames_ms": frame_intervals,
				"renderer": RenderingServer.get_current_rendering_method(), "gpu": RenderingServer.get_video_adapter_name(),
				"physics": ProjectSettings.get_setting("physics/3d/physics_engine"), "display": DisplayServer.get_name()}
			output.store_string(JSON.stringify(result))
			output.close()
	print("REPLAY END | ", prototype, " | ticks=", ticks, " | fires=", shot_count, " | hits=", hit_count, " | frames=", frame_intervals.size())
	get_tree().quit()
