extends SceneTree
# Run the same isolated FT-01 input schedule against the original or current game project.
# --baseline enables DEV-002's old wrist unwinding, just as its normal training scene did.
const Sim = preload("res://integration/sim/simulation.gd")
var sim
var file: FileAccess
var baseline := false
var rate := 60
var failures := 0
var summaries := []
var evidence_dir := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--baseline": baseline = true
		if arg.begins_with("--rate="): rate = arg.trim_prefix("--rate=").to_int()
		if arg.begins_with("--out="): evidence_dir = arg.trim_prefix("--out=")
	Engine.physics_ticks_per_second = rate
	call_deferred("run")

func xyz(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

func check(label: String, test: bool) -> void:
	if not test:
		failures += 1
		printerr("FAIL ", label)

func run() -> void:
	var name := ("before" if baseline else "after") + "-" + str(rate)
	if not evidence_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(evidence_dir)
		file = FileAccess.open(evidence_dir.path_join(name + "-trajectory.jsonl"), FileAccess.WRITE)
	for test in ["spawn_W", "open_W", "static_mount_W", "idle", "damage", "side_aim_W", "within_wrist_W",
			"heading_W", "coast_brake", "stow", "mixed", "rotate_start", "inertia_W"]:
		await exercise(test)
	if file:
		file.close()
		var results := FileAccess.open(evidence_dir.path_join(name + "-summary.json"), FileAccess.WRITE)
		results.store_string(JSON.stringify({"physics_hz":rate,"failures":failures,"cases":summaries},"  ")+"\n")
	print("FLIGHT_REGRESSIONS ", failures, " at ", rate, " Hz, ", summaries.size()," cases")
	quit(0 if failures == 0 else 1)

func exercise(test: String) -> void:
	sim = Sim.new()
	root.add_child(sim)
	if test != "spawn_W":
		# Outside the gate gantries; attitude failures here do not come from an obstacle.
		sim.body.position = Vector3(320, 90, 100)
	if test == "damage": sim.set_faults(true,false)
	if test == "coast_brake": sim.toggle_coupled()
	if test == "inertia_W": sim.body.linear_velocity = Vector3(14,-11,29)
	if test == "rotate_start":
		# Whole spawn rig oriented in local 3-D, with a non-world up direction.
		var start := Basis.from_euler(Vector3(.48,1.22,-2.21))
		sim.body.basis = start
		if not baseline: sim.flight_reference = start
	if test == "stow" and not baseline: sim.weapon_raised = false
	var aim := Vector2(.91,-.29) if test == "side_aim_W" else Vector2.ZERO
	if test == "within_wrist_W": aim = Vector2(.38,.08)
	var accumulated := 0.0
	var peak_spin := 0.0
	var coast_first := Vector3.ZERO
	var coast_drift := 0.0
	var min_translation := 1.0
	var last_forward := Vector3.FORWARD
	var last_velocity := Vector3.ZERO
	var max_reference_shift := 0.0
	var stabilized_forward := Vector3.FORWARD
	var start_position: Vector3 = sim.body.position
	var direction: Vector3 = -sim.body.basis.z
	var max_cap_violation := 0.0
	var max_torque_error := 0.0
	var max_force_error := 0.0
	var previous_mounts := {}
	for i in 8 * rate + 1:
		await physics_frame
		var t := i / float(rate)
		var turn := Vector3.ZERO
		var move := Vector3.FORWARD
		var brake := false
		match test:
			"idle","stow": move = Vector3.ZERO
			"heading_W":
				turn = Vector3(.3,.55,.75) if t < 2.0 else Vector3.ZERO
				move = Vector3.ZERO if t < 2.0 else Vector3.FORWARD
			"coast_brake":
				move = Vector3.FORWARD if t < 1.0 else Vector3.ZERO
				brake = t >= 4 and t < 5.5
			"mixed":
				move = Vector3(1,-.6,-1).normalized()
				turn = Vector3(.32,-.25,.15) if t < 1.0 else Vector3.ZERO
		if test == "stow" and i % rate == 0:
			sim.trigger()
		if test == "static_mount_W":
			for j in sim.frame.engines:
				j.backpack = false
				j.mount = j.point
		if baseline and aim.length() > sim.aim_limit():
			var spin: Vector3 = sim.body.basis.inverse() * sim.body.angular_velocity
			aim -= Vector2(spin.y,spin.x) / rate
		if baseline:
			sim.set_aim(aim.x,aim.y)
		elif i == rate/2 and test in ["side_aim_W","within_wrist_W"]:
			sim.toggle_pointer_mode()
			sim.apply_pointer(aim-sim.pointer_angles())
		sim.set_controls(move,turn,brake)
		var axes: Basis = sim.body.global_basis.orthonormalized()
		var forward: Vector3 = -axes.z if baseline else -sim.flight_reference.z
		var up: Vector3 = axes.y if baseline else sim.flight_reference.y
		var velocity: Vector3 = sim.body.linear_velocity
		var angular: Vector3 = axes.transposed() * sim.body.angular_velocity
		accumulated += angular.length() / rate
		peak_spin = maxf(peak_spin,angular.length())
		if test == "coast_brake" and i == 2 * rate: coast_first = velocity
		if test == "coast_brake" and t > 2 and t < 3.9: coast_drift = maxf(coast_drift,velocity.distance_to(coast_first))
		if i == 3*rate: stabilized_forward = forward
		if t > 3.0: max_reference_shift = maxf(max_reference_shift,stabilized_forward.angle_to(forward))
		if not baseline:
			if i > 0:
				min_translation = minf(min_translation,float(sim.authority.x))
				max_torque_error = maxf(max_torque_error,(sim.actual_moment_local - sim.authority.y*sim.requested_moment_local).length())
				max_force_error = maxf(max_force_error,(sim.actual_force_world - sim.authority.x*sim.requested_force_world).length())
			for j in sim.frame.engines:
				max_cap_violation = maxf(max_cap_violation,(float(j.power)-float(j.health))*float(j.rated))
		if file and (i % maxi(1,rate/4) == 0):
			var jets := []
			var force := Vector3.ZERO
			var moment := Vector3.ZERO
			for jet in sim.frame.engines:
				var actual: Vector3 = jet.force * (float(jet.rated) * float(jet.power))
				var mount: Vector3 = jet.get("applied_mount", previous_mounts.get(jet.id, jet.mount))
				var torque: Vector3 = (mount-sim.body.center_of_mass).cross(actual)
				force += actual
				moment += torque
				jets.append([jet.id,xyz(mount),xyz(actual),xyz(torque)])
			file.store_line(JSON.stringify({"case":test,"t":t,"move":xyz(move),"turn":xyz(turn),"coupled":sim.coupled,"brake":brake,
				"aim":[aim.x,aim.y],"follow":xyz(sim.follow_command),"reference_forward":xyz(forward),"reference_up":xyz(up),
				"hull_forward":xyz(-axes.z),"position":xyz(sim.body.position),"velocity":xyz(velocity),"angular_local":xyz(angular),
				"force_local":xyz(force),"moment_local":xyz(moment),"jets_id_mount_force_moment":jets}))
		for jet in sim.frame.engines:
			previous_mounts[jet.id] = jet.mount
		last_forward = forward
		last_velocity = velocity
	var travel: Vector3 = sim.body.position-start_position
	var direction_error := last_velocity.angle_to(last_forward) if last_velocity.length() > 1.0 else 0.0
	var result := {"case":test,"p_delta_m":xyz(travel),"v_final_mps":xyz(last_velocity),
		"angular_total_deg":rad_to_deg(accumulated),"peak_rad_s":peak_spin,"end_rad_s":sim.body.angular_velocity.length(),
		"degrees_velocity_to_reference_forward":rad_to_deg(direction_error),"end_forward":xyz(last_forward),
		"reference_shift_after_3s_deg":rad_to_deg(max_reference_shift),"coast_delta_mps":coast_drift,
		"min_translation_fraction":min_translation if not baseline else null,"worst_cap_excess_N":max_cap_violation if not baseline else null,
		"worst_trim_error_Nm":max_torque_error if not baseline else null,"worst_force_error_N":max_force_error if not baseline else null}
	summaries.append(result)
	if not baseline:
		check(test+" thrust and torque from available nozzles", max_cap_violation < 0.1 and max_torque_error < 1.0 and max_force_error < 1.0)
		check(test+" stable final reference",max_reference_shift < 0.0005)
		if test in ["spawn_W","open_W","rotate_start","static_mount_W","inertia_W","damage","within_wrist_W"]:
			check(test+" forward",last_velocity.dot(direction) > 35 and direction_error < deg_to_rad(0.4))
			check(test+" uncommanded spin",rad_to_deg(accumulated) < 0.6)
		if test == "side_aim_W":
			check("bounded gun only",accumulated < deg_to_rad(.6) and sim.aim_limited and sim.body.angular_velocity.length() < .003 and direction_error < .01)
		if test == "heading_W":
			check("intentional new 3-D course",last_forward.angle_to(direction) > .4 and direction_error < .01 and sim.body.angular_velocity.length() < .003)
		if test == "coast_brake": check("drift then brake",coast_first.length() > 10 and coast_drift < .04 and last_velocity.length() < 3)
		if test == "stow": check("stowed gun interlock",sim.shots == 0)
		if test == "idle": check("rest",travel.length() < .01 and accumulated < .001)
		if test == "mixed": check("multi-axis target",last_velocity.distance_to(sim.requested_velocity_world) < .4 and sim.body.angular_velocity.length() < .003)
	root.remove_child(sim)
	sim.free()
