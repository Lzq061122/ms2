extends SceneTree

const BENCH := preload("res://main.tscn")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_packed(BENCH)
	await scene_changed
	await wait_ticks(4)
	var bench = current_scene
	if not require(bench.prototype == "A" and not bench.play_replay, "ordinary player entry starts A"):
		return
	key(KEY_F, true)
	await wait_ticks(3)
	print("PLAY SMOKE F state: ", Input.is_action_pressed("manual"), " cursor: ", Input.mouse_mode)
	if not require(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "holding F releases cursor"):
		return
	button(MOUSE_BUTTON_LEFT, true, bench.cockpit.manual_target_position())
	await wait_ticks(3)
	button(MOUSE_BUTTON_LEFT, false)
	await wait_ticks(82)
	key(KEY_F, false)
	await wait_ticks(3)
	if not require(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and bench.cockpit.diagnostics()["reach_complete"] == 1, "screen click finishes the hand action and releasing F recaptures"):
		return
	key(KEY_2, true)
	await wait_ticks(3)
	key(KEY_2, false)
	if not require(bench.prototype == "B", "normal key switches the bench"):
		return
	key(KEY_W, true)
	await wait_ticks(166)
	key(KEY_W, false)
	key(KEY_SHIFT, true)
	await wait_ticks(149)
	key(KEY_SHIFT, false)
	var wanted: Vector3 = bench.ship.global_basis.inverse() * (bench.stage.target.global_position - bench.mech.muzzle.global_position)
	move_mouse(slope(wanted))
	button(MOUSE_BUTTON_RIGHT, true)
	await wait_ticks(44)
	# Raising the rifle moves the muzzle. Correct using the new bore angle.
	wanted = bench.ship.global_basis.inverse() * (bench.stage.target.global_position - bench.mech.muzzle.global_position)
	var bore: Vector3 = bench.ship.global_basis.inverse() * -bench.mech.muzzle.global_basis.z
	move_mouse(slope(wanted) - slope(bore))
	await wait_ticks(18)
	button(MOUSE_BUTTON_LEFT, true)
	await wait_ticks(7)
	button(MOUSE_BUTTON_LEFT, false)
	button(MOUSE_BUTTON_RIGHT, false)
	if not require(bench.shot_count == 1 and bench.hit_count == 1, "mouse motion, raise and fire hit using the normal live input route"):
		print("PLAY SMOKE diagnostic: ", bench.events)
		return
	print("PASS interactive actions on Windows: page touch, cursor release/recapture, bench switch, thrust, brake, mouse aim and one physical hit.")
	quit()

func wait_ticks(count: int) -> void:
	for index in range(count):
		await physics_frame

func key(code: Key, down: bool) -> void:
	var action := InputEventKey.new()
	action.keycode = code
	action.physical_keycode = code
	action.pressed = down
	Input.parse_input_event(action)
	Input.flush_buffered_events()

func slope(direction: Vector3) -> Vector2:
	return Vector2(direction.x, -direction.y) / -direction.z

func move_mouse(delta: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.relative = delta / 0.00165
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func button(code: MouseButton, down: bool, point := Vector2.ZERO) -> void:
	var action := InputEventMouseButton.new()
	action.button_index = code
	action.pressed = down
	action.position = point
	Input.parse_input_event(action)

func require(condition: bool, detail: String) -> bool:
	if not condition:
		push_error("PLAY SMOKE failed: " + detail)
		quit(1)
	return condition
