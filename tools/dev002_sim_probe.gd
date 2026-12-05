extends SceneTree

const Sim = preload("res://integration/sim/simulation.gd")

var sim
var failures := 0
var camera := Camera3D.new()
var capture_dir := ""
var stage := Node3D.new()
var events: Array[String] = []

func _initialize() -> void:
	call_deferred("exercise")

func fresh() -> void:
	if is_instance_valid(sim):
		stage.remove_child(sim)
		sim.free()
	sim = Sim.new()
	stage.add_child(sim)
	sim.sim_event.connect(func(kind: String, _extra: Dictionary): events.append(kind))
	await ticks(8)

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func check(label: String, good: bool, reading: Variant) -> void:
	print("%s | %s | %s" % ["PASS" if good else "FAIL",label,reading])
	if not good:
		failures += 1

func capture(tag: String, offset: Vector3, anchor: Vector3) -> void:
	if capture_dir.is_empty():
		return
	camera.global_position = sim.body.to_global(offset)
	camera.look_at(sim.body.to_global(anchor))
	camera.fov = 44
	camera.cull_mask = 3
	camera.current = true
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(capture_dir.path_join(tag + ".png"))

func exercise() -> void:
	var record_maneuvers := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sim-capture="):
			capture_dir = arg.trim_prefix("--sim-capture=")
		elif arg == "--sim-maneuvers":
			record_maneuvers = true
	root.add_child(stage)
	stage.add_child(camera)
	await fresh()
	if record_maneuvers:
		await maneuvers()
		return
	await ticks(45)
	var data: Dictionary = sim.telemetry()
	check("rest", data.speed < 0.01 and data.thrust.length() < 0.01,data.speed)
	check("top optic on crown", sim.get_sensor_pose().origin.y > 6 and sim.get_sensor_pose().origin.z < 0,sim.get_sensor_pose())
	await capture("crown",Vector3(4,8.8,-11),Vector3(0,5,0))
	await capture("idle",Vector3(13,5,-26),Vector3.ZERO)
	sim.trigger()
	sim.cancel_trigger()
	await ticks(2)
	check("cancel before physics frame", sim.shots == 0, sim.shots)
	check("grip distances after raise",data.primary_grip_error_m < 0.1 and data.support_grip_error_m < 0.1,[data.primary_grip_error_m,data.support_grip_error_m])
	sim.trigger()
	await ticks(4)
	data = sim.telemetry()
	check("static muzzle hit",data.hits == 1 and data.last_hit_id == "SILT-2", [data.hits,data.last_hit_id])
	sim.set_reference("KITE-7")
	sim.toggle_pointer_mode()
	for i in 95:
		var p: Vector3 = sim.telemetry().contacts[1].position
		var d: Vector3 = sim.body.global_basis.inverse()*sim.frame.muzzle.global_position.direction_to(p)
		sim.apply_pointer(sim.direction_angles(d)-sim.pointer_angles())
		await ticks(1)
	sim.trigger()
	await ticks(3)
	data = sim.telemetry()
	check("moving muzzle hit",data.hits==2 and data.last_hit_id=="KITE-7", [data.hits,data.last_hit_id])
	sim.cycle_weapon()
	await ticks(2)
	data = sim.telemetry()
	check("precision marker; selection independent",data.lock_id=="" and data.reference_id=="KITE-7" and data.assist_point is Vector3,data.candidate_id)
	sim.set_feed(false)
	await ticks(22)
	check("stale moving return",sim.telemetry().contacts[1].state=="PRED",sim.telemetry().contacts[1].age)
	await ticks(46)
	data = sim.telemetry()
	check("stale positions withdrawn", data.contacts[0].state=="LIVE" and data.contacts[1].state=="LOST" and data.contacts[1].distance==null and data.contacts[1].position==null and data.reference_id=="KITE-7", data.contacts)
	sim.set_reference("SILT-2")
	sim.set_reference("KITE-7")
	check("lost reselect rejected",sim.reference_id=="SILT-2",sim.reference_id)
	sim.set_feed(true)
	await ticks(12)
	check("fresh signal",sim.telemetry().contacts[1].state=="LIVE",sim.telemetry().contacts[1].age)
	sim.cycle_weapon()
	sim.set_faults(true,true)
	sim.apply_pointer(Vector2(deg_to_rad(17),0)-sim.pointer_angles())
	await ticks(14)
	data = sim.telemetry()
	check("arm limit without hull turn", data.aim_limit < deg_to_rad(8) and data.aim_limited and data.angular_velocity.length()<.005, [data.aim_limit,data.follow_command])
	await capture("fault",Vector3(13,5,-26),Vector3.ZERO)
	sim.set_faults(false,false)
	await ticks(4)
	check("arm restored", sim.telemetry().aim_limit > deg_to_rad(20), sim.telemetry().aim_limit)
	await fresh()
	sim.set_controls(Vector3.FORWARD,Vector3.ZERO,false)
	await ticks(42)
	var normal: float = -sim.body.linear_velocity.z
	await capture("boost",Vector3(10,4,22),Vector3.ZERO)
	sim.toggle_coupled()
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
	await ticks(3)
	var coast: Vector3 = sim.body.linear_velocity
	await ticks(50)
	check("decoupled coast",coast.distance_to(sim.body.linear_velocity)<0.03,[coast,sim.body.linear_velocity])
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,true)
	await ticks(10)
	check("manual brake",sim.braking and not sim.auto_braking and sim.body.linear_velocity.length()<coast.length(),sim.body.linear_velocity)
	await capture("brake",Vector3(11,3,-24),Vector3.ZERO)
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
	sim.toggle_coupled()
	await ticks(250)
	check("coupled settle",sim.body.linear_velocity.length()<0.15,sim.body.linear_velocity)
	await fresh()
	sim.set_faults(true,false)
	sim.set_controls(Vector3.FORWARD,Vector3.ZERO,false)
	await ticks(42)
	var damaged: float = -sim.body.linear_velocity.z
	check("damaged acceleration",normal>10 and damaged>2 and damaged<normal*0.82,[normal,damaged,sim.telemetry().thrusters[0]])
	for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
		await fresh()
		sim.set_controls(Vector3.ZERO,axis,false)
		await ticks(45)
		var spin: Vector3 = sim.telemetry().angular_velocity
		check("attitude axis " + str(axis),spin.dot(axis)>0.32,[spin,sim.telemetry().attitude])
	await fresh()
	sim.set_controls(Vector3.UP + Vector3.RIGHT,Vector3.ZERO,false)
	await ticks(30)
	check("lateral and lift",sim.body.linear_velocity.x>4 and sim.body.linear_velocity.y>4,sim.body.linear_velocity)
	await fresh()
	var blocker := StaticBody3D.new()
	var shield := CollisionShape3D.new()
	var screen := BoxShape3D.new()
	screen.size = Vector3(20,20,2)
	shield.shape = screen
	blocker.add_child(shield)
	blocker.position = Vector3(0,2,-53)
	stage.add_child(blocker)
	await ticks(70)
	sim.trigger()
	await ticks(2)
	check("solid interrupts beam and track",sim.hits==0 and sim.shots==1 and sim.telemetry().contacts[0].state=="LOST",[sim.shots,sim.hits,sim.telemetry().contacts[0].state])
	print("SIM_PROBE_FAILURES ",failures)
	quit(0 if failures==0 else 1)

func maneuvers() -> void:
	var sound = preload("res://sound.gd").new()
	stage.add_child(sound)
	sim.sim_event.connect(func(kind: String, _extra: Dictionary):
		if kind == "shot": sound.event("fire")
		if kind == "hit": sound.event("impact")
	)
	camera.fov = 45
	camera.cull_mask = 3
	camera.current = true
	for step in 900:
		var t := step / 60.0
		match step:
			60: sim.trigger()
			100: sim.set_controls(Vector3.FORWARD,Vector3.ZERO,false)
			180:
				sim.toggle_coupled()
				sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
			245: sim.set_controls(Vector3.ZERO,Vector3.ZERO,true)
			325:
				sim.toggle_coupled()
				sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
			380: sim.set_controls(Vector3.LEFT,Vector3(0.15,0.28,-0.32),false)
			470: sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
			545:
				sim.set_faults(true,true)
				sim.toggle_pointer_mode()
				sim.apply_pointer(Vector2(-0.29,0.10))
			660:
				sim.set_faults(false,false)
				sim.apply_pointer(-sim.pointer_angles())
			710: sim.set_controls(Vector3.UP,Vector3(0.25,-0.58,0.36),false)
			800: sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
		var azimuth := 2.30 - 2.12 * smoothstep(1.1,8.6,t) + 0.92 * smoothstep(8.8,14.0,t)
		var offset := Vector3(sin(azimuth)*27.5,4.6,cos(azimuth)*27.5)
		camera.global_position = sim.body.to_global(offset)
		camera.look_at(sim.body.to_global(Vector3(0,0.1,0)),sim.body.global_basis.y)
		sound.step(1.0/60.0,sim.thrust,sim.braking,false)
		await physics_frame
	print("EXTERIOR_MANEUVERS ",sim.shots," shots, ",sim.hits," hits")
	quit(0 if sim.hits==1 else 1)
