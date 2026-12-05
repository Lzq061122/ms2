extends SceneTree
# Exercise the same relative angle entry point as Windows input, with a freely moving FT-01.
const Sim = preload("res://integration/sim/simulation.gd")
var sim
var rate := 60
var failures := []
var marks := {}
var out := ""
var shot := {}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rate="): rate = arg.trim_prefix("--rate=").to_int()
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	Engine.physics_ticks_per_second = rate
	call_deferred("run")

func ticks(seconds: float) -> void:
	for i in maxi(1,roundi(seconds*rate)):
		await physics_frame

func vector(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func check(name: String, condition: bool, measurement: Variant) -> void:
	marks[name] = measurement
	if not condition:
		failures.append(name)
		printerr("FAIL ",name," ",measurement)

func on_event(kind: String, detail: Dictionary) -> void:
	if kind == "shot": shot=detail.duplicate()

func run() -> void:
	sim = Sim.new()
	root.add_child(sim)
	sim.body.position = Vector3(400,36,100)
	sim.sim_event.connect(on_event)
	sim.cycle_weapon() # Only the operator's requested direction in this test.
	await ticks(0.8)
	var start: Basis=sim.body.global_basis
	sim.set_controls(Vector3.FORWARD,Vector3.ZERO,false)
	sim.apply_pointer(Vector2(.32,.12))
	var rigid_jump: float = start.get_rotation_quaternion().angle_to(sim.body.global_basis.get_rotation_quaternion())
	var initial_gap: float = (-start.z).angle_to(-sim.flight_reference.z)
	await ticks(.1)
	var early_head: Transform3D = sim.get_sensor_pose()
	check("normal_reference_and_physical_lag", initial_gap>.25 and rigid_jump<.0001 and sim.view_lead.length()>.10 and sim.body.angular_velocity.length()>.03,
		{"target_deg":rad_to_deg(initial_gap),"rigid_jump_deg":rad_to_deg(rigid_jump),"head_request_deg":rad_to_deg(sim.view_lead.length()),"actual_head_axis":vector(-early_head.basis.z),"spin_rad_s":sim.body.angular_velocity.length()})
	# Switch with real rotation already underway. G must preserve the destination, momentum and current head pose.
	var reference: Basis = sim.flight_reference
	var spin: Vector3 = sim.body.angular_velocity
	var velocity: Vector3 = sim.body.linear_velocity
	var head: Transform3D = sim.get_sensor_pose()
	var muzzle: Vector3 = -sim.frame.muzzle.global_basis.z.normalized()
	sim.trigger()
	sim.toggle_pointer_mode()
	check("enter_during_turn",sim.independent_gun and reference.is_equal_approx(sim.flight_reference) and spin.is_equal_approx(sim.body.angular_velocity) and velocity.is_equal_approx(sim.body.linear_velocity)
		and head.is_equal_approx(sim.get_sensor_pose()) and not sim.held_trigger,
		{"spin_preserved":vector(spin),"gun_init_error_deg":rad_to_deg(muzzle.angle_to(sim.body.global_basis*sim.gun_local))})
	await ticks(4.0)
	var heading_error: float = (-reference.z).angle_to(sim.body.linear_velocity)
	check("normal_mouse_heading_and_W", heading_error < .012 and sim.shots==0, {"speed_mps":sim.body.linear_velocity.length(),"heading_error_deg":rad_to_deg(heading_error)})
	sim.toggle_coupled()
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
	await ticks(1.0)
	var coast: Vector3 = sim.body.linear_velocity
	var yaw0: Basis = sim.body.global_basis
	var gaze0: Vector3 = -sim.get_sensor_pose().basis.z.normalized()
	var request0: Vector3 = sim.desired_world
	for i in 90:
		sim.apply_pointer(Vector2(.18,0))
	await ticks(1.0)
	var within: float = Vector3.FORWARD.angle_to(sim.gun_local)
	var aim_travel: float = request0.angle_to(sim.desired_world)
	var head_drift: float = gaze0.angle_to(-sim.get_sensor_pose().basis.z.normalized())
	var hull_drift: float = (-yaw0.z).angle_to(-sim.body.global_basis.z)
	check("independent_boundary_and_coast",sim.aim_limited and absf(within-sim.aim_limit())<.0001 and aim_travel>.1 and coast.distance_to(sim.body.linear_velocity)<.02
		and hull_drift<.002 and head_drift<.012 and reference.is_equal_approx(sim.flight_reference),
		{"limit_deg":rad_to_deg(within),"gun_travel_deg":rad_to_deg(aim_travel),"hull_change_deg":rad_to_deg(hull_drift),"lens_change_deg":rad_to_deg(head_drift),"velocity_change_mps":coast.distance_to(sim.body.linear_velocity)})
	var marker_delta: float = sim.pointer_request_world.angle_to(sim.desired_world)
	check("horizontal_display_overrun_only", absf(rad_to_deg(marker_delta)-4.0)<.02 and sim.gun_local.angle_to(Vector3.FORWARD)<=sim.aim_limit()+.0001,rad_to_deg(marker_delta))
	var edge: Vector3 = sim.gun_local
	sim.apply_pointer(Vector2(-.008,0))
	await ticks(.10)
	check("immediate_reverse_at_limit",not sim.aim_limited and edge.angle_to(sim.gun_local)>.007 and sim.pointer_request_world.angle_to(sim.desired_world)<.0001,rad_to_deg(edge.angle_to(sim.gun_local)))
	sim.apply_pointer(-sim.pointer_angles())
	for i in 40: sim.apply_pointer(Vector2(-.05,.055))
	await ticks(.65)
	var angles_cmd: Vector2 = sim.pointer_angles()
	var angles_shown: Vector2 = sim.direction_angles(sim.body.global_basis.transposed()*sim.pointer_request_world)
	var offset := angles_shown-angles_cmd
	check("two_axis_display_overrun",offset.x<-.02 and offset.y>.02 and absf(rad_to_deg(sim.pointer_request_world.angle_to(sim.desired_world))-4.0)<.02,
		{"yaw_deg":rad_to_deg(offset.x),"pitch_deg":rad_to_deg(offset.y),"gun_limit_deg":rad_to_deg(sim.gun_local.angle_to(Vector3.FORWARD))})
	sim.apply_pointer(Vector2(.005,-.005))
	await ticks(.12)
	check("two_axis_reverse",not sim.aim_limited and sim.pointer_request_world.angle_to(sim.desired_world)<.0001 and sim.pointer_angles().x>angles_cmd.x and sim.pointer_angles().y<angles_cmd.y,vector(sim.gun_local))
	sim.trigger()
	await ticks(.08)
	check("actual_muzzle_shot", not shot.is_empty() and Vector3(shot.axis).angle_to(Vector3(shot.end)-Vector3(shot.start))<.0002 and (Vector3(shot.end)-Vector3(shot.start)).length()<=800.01,
		{"axis":vector(shot.axis),"start":vector(shot.start),"end":vector(shot.end)})
	sim.set_faults(false,true)
	await ticks(.4)
	check("damaged_7_degree_boundary",sim.aim_limited and absf(sim.gun_local.angle_to(Vector3.FORWARD)-deg_to_rad(7))<.0002,rad_to_deg(sim.gun_local.angle_to(Vector3.FORWARD)))
	sim.set_faults(false,false)
	sim.apply_pointer(Vector2(-.39,.10))
	await ticks(1.3)
	var reset_reference: Basis = sim.flight_reference
	var rest_hull: Basis = sim.body.global_basis
	var rest_gun: Vector3 = -sim.frame.muzzle.global_basis.z.normalized()
	sim.toggle_pointer_mode()
	await ticks(.8)
	var no_input_gun: Vector3 = -sim.frame.muzzle.global_basis.z.normalized()
	var no_input_rotation: float = (-rest_hull.z).angle_to(-sim.body.global_basis.z)
	check("exit_no_input_keeps_reference_and_gun",not sim.independent_gun and reset_reference.is_equal_approx(sim.flight_reference) and no_input_rotation<.001 and rest_gun.angle_to(no_input_gun)<.005,
		{"hull_deg":rad_to_deg(no_input_rotation),"gun_deg":rad_to_deg(rest_gun.angle_to(no_input_gun))})
	var old_aim: Vector3 = sim.desired_world
	sim.apply_pointer(Vector2(.0015,-.0005))
	await ticks(1.0/rate)
	var first_step: float = old_aim.angle_to(sim.desired_world)
	check("first_input_continuous",first_step<.005 and first_step>.00001,rad_to_deg(first_step))
	var turn_reference: Basis = sim.flight_reference
	for i in 20: sim.toggle_pointer_mode()
	check("twenty_switches_keep_reference",turn_reference.is_equal_approx(sim.flight_reference) and sim.shots==1,sim.shots)
	sim.toggle_pointer_mode()
	sim.set_controls(Vector3.FORWARD,Vector3(.22,.53,.40),false)
	await ticks(1.8)
	var keyboard_arc: float = (-turn_reference.z).angle_to(-sim.flight_reference.z)
	check("G_permits_active_keyboard_attitude",sim.independent_gun and keyboard_arc>.35 and sim.body.angular_velocity.length()>.2,
		{"heading_deg":rad_to_deg(keyboard_arc),"spin_rad_s":sim.body.angular_velocity.length()})
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
	await ticks(3.0)
	sim.toggle_pointer_mode()
	for i in 150: sim.apply_pointer(Vector2(-.12,0))
	var backlog: float = (-sim.body.global_basis.z).angle_to(-sim.flight_reference.z)
	check("bounded_normal_lead",backlog<=deg_to_rad(38.02) and backlog>deg_to_rad(36),rad_to_deg(backlog))
	var end_target: Basis = sim.flight_reference
	await ticks(4.0)
	check("no_deferred_mouse_turn",end_target.is_equal_approx(sim.flight_reference) and sim.body.angular_velocity.length()<.01,sim.body.angular_velocity.length())
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
		var file:=FileAccess.open(out.path_join("pointer-%d.json"%rate),FileAccess.WRITE)
		file.store_string(JSON.stringify({"physics_hz":rate,"measurements":marks,"failures":failures},"  ")+"\n")
	print("POINTER_TRIALS ",failures.size()," failures / ",marks.size()," at ",rate," Hz")
	quit(0 if failures.is_empty() else 1)
