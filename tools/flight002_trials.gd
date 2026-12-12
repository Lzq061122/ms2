extends SceneTree
## Isolated vacuum trials. Only initial conditions are assigned directly.
const Flight = preload("res://integration/sim/simulation.gd")
var sim
var results := {}
var failures := []
var output := ""
var worst_cone_excess := 0.0
var worst_capacity_excess := 0.0
var worst_force_residual := 0.0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.trim_prefix("--out=")
	call_deferred("run")

func ticks(n: int) -> void:
	for i in n:
		await physics_frame
		var jets: Array = sim.frame.engines
		for j in jets:
			if j.power > .0001:
				var index := jets.find(j)
				var bound: float = sim.frame.profile.outlets[index].gimbal_degrees
				worst_cone_excess = maxf(worst_cone_excess,rad_to_deg(Vector3(j.force).angle_to(j.rest_force))-bound)
				worst_capacity_excess = maxf(worst_capacity_excess,j.power-j.health)
		worst_force_residual = maxf(worst_force_residual,(Vector3(sim.actual_force_world)-Vector3(sim.requested_force_world)*sim.authority.x).length())

func setup() -> void:
	if sim:
		sim.queue_free()
		await process_frame
	sim = Flight.new()
	root.add_child(sim)
	sim.body.position = Vector3(1200,80,500)
	await ticks(4)
	assert(sim.airframe_name=="RX-93")

func braking_trial(manual: bool, damaged: bool) -> void:
	await setup()
	sim.set_faults(damaged,false)
	sim.body.linear_velocity = Vector3.FORWARD*16.34
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,manual)
	var start: Vector3 = sim.body.position
	var n := 0
	while sim.body.linear_velocity.length()>=.18 and n<420:
		await ticks(1)
		n+=1
	var name_ := ("manual" if manual else "auto")+("_damaged" if damaged else "_healthy")
	results[name_]={"seconds":n/60.0,"meters":sim.body.position.distance_to(start),"final_mps":sim.body.linear_velocity.length()}
	if n==420: failures.append(name_)

func run() -> void:
	for damaged in [false,true]:
		for manual in [false,true]:
			await braking_trial(manual,damaged)
	await setup()
	var candidate: bool = sim.ms_ifcs
	sim.apply_pointer(Vector2(deg_to_rad(16.0),0))
	var max_yaw := 0.0
	var enter := -1.0
	for n in 150:
		await ticks(1)
		var yaw := rad_to_deg(Vector3.FORWARD.angle_to(-sim.body.global_basis.z))
		max_yaw=maxf(max_yaw,yaw)
		if absf(16-yaw)<1:
			if enter<0: enter=(n+1)/60.0
		else: enter=-1.0
	results["mouse_16deg"]={"within_1deg_s":enter,"overshoot_deg":maxf(0,max_yaw-16)}
	if enter<0: failures.append("angle did not settle")
	await setup()
	sim.toggle_coupled()
	sim.speed_limit=5
	sim.body.linear_velocity=Vector3.FORWARD*10
	await ticks(60)
	var coast: Vector3=sim.body.linear_velocity
	sim.set_controls(Vector3.RIGHT,Vector3.ZERO,false)
	await ticks(90)
	var sideways: Vector3=sim.body.linear_velocity
	sim.set_controls(Vector3.BACK,Vector3.ZERO,false)
	await ticks(45)
	results["decoupled_over_limit"]={"coast_mps":coast.length(),"tangent_mps":sideways.length(),"lateral_gain_mps":sideways.x,"reversed_input_mps":sim.body.linear_velocity.length()}
	if candidate and (absf(coast.length()-10)>.002 or sideways.length()>10.01 or sideways.x<.5 or sim.body.linear_velocity.length()>9):
		failures.append("decoupled cap")
	results["allocator"]={"max_cone_excess_deg":worst_cone_excess,"max_over_health":worst_capacity_excess,"max_force_residual_N":worst_force_residual}
	if worst_cone_excess>.02 or worst_capacity_excess>.0001: failures.append("outlet bounds")
	results["candidate"]=candidate
	results["failures"]=failures
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(results,"  "))
	print("FLIGHT002 ",results)
	quit(0 if failures.is_empty() else 1)
