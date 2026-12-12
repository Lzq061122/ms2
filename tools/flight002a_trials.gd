extends "flight002_trials.gd"

var torque_residual := 0.0
var minimum_mix := Vector2.ONE
var max_jet := 0.0

func ticks(n: int) -> void:
	for i in n:
		await super(1)
		var actual: Vector3 = sim.actual_moment_local
		var expected: Vector3 = sim.requested_moment_local * sim.authority.y
		torque_residual = maxf(torque_residual, actual.distance_to(expected))
		minimum_mix = minimum_mix.min(sim.authority)
		for jet in sim.frame.engines:
			max_jet = maxf(max_jet,jet.power)

func straight(name_: String, direction: Vector3, speed: float, manual: bool, damage := false) -> void:
	await setup()
	sim.set_faults(damage, false)
	sim.body.linear_velocity = direction * speed
	sim.set_controls(Vector3.ZERO, Vector3.ZERO, manual)
	var start: Vector3 = sim.body.position
	var n := 0
	while sim.body.linear_velocity.length() >= .18 and n < 1100:
		await ticks(1)
		n += 1
	results[name_] = {"s":n/60.0,"m":sim.body.position.distance_to(start),"end_mps":sim.body.linear_velocity.length()}
	if n >= 1100: failures.append(name_)

func acceleration_trial(limit: int) -> void:
	await setup()
	sim.speed_limit = limit
	sim.set_controls(Vector3.FORWARD, Vector3.ZERO, false)
	var start: Vector3 = sim.body.position
	var n := 0
	while sim.body.linear_velocity.length() < limit-.01 and n < 1700:
		await ticks(1)
		n += 1
	var name_ := "accelerate_%d" % limit
	results[name_] = {"s":n/60.0,"m":sim.body.position.distance_to(start),"end_mps":sim.body.linear_velocity.length()}
	if n>=1700: failures.append(name_)

func turn_trial(degrees: int) -> void:
	await setup()
	var key_turn := degrees > 16
	if key_turn: sim.set_controls(Vector3.ZERO, Vector3.UP, false)
	else: sim.apply_pointer(Vector2(deg_to_rad(degrees),0))
	var frames := roundi(deg_to_rad(degrees) / sim.turn_rate.y * 60.0) if key_turn else 0
	var target: float = frames * sim.turn_rate.y / 60.0 if key_turn else deg_to_rad(degrees)
	var peak := 0.0
	var rate := 0.0
	var enter := -1.0
	for i in frames + 130:
		if i == frames: sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
		await ticks(1)
		var nose: Vector3 = -sim.body.global_basis.z
		var actual := atan2(-nose.x,-nose.z)
		if actual < -1.0: actual += TAU
		peak = maxf(peak, actual)
		rate = maxf(rate,sim.body.angular_velocity.length())
		if absf(target-actual)<deg_to_rad(1):
			if enter<0: enter=(i+1)/60.0
		else: enter=-1.0
	results["turn_%d"%degrees] = {"target_deg":rad_to_deg(target),"settle_s":enter,"peak_deg_s":rad_to_deg(rate),"overshoot_deg":rad_to_deg(maxf(0,peak-target))}
	if enter<0: failures.append("turn %d"%degrees)

func impact_trial() -> void:
	await setup()
	sim.coupled = false
	sim.body.position = sim.arena.target.global_position + Vector3.BACK * 38.0
	sim.body.linear_velocity = Vector3.FORWARD * sim.max_speed
	var closest := INF
	for i in 36:
		await ticks(1)
		closest = minf(closest, sim.body.position.z - sim.arena.target.global_position.z)
	results["target_contact"] = {"ccd":sim.body.continuous_cd, "initial_mps":sim.max_speed,
		"minimum_center_separation_z_m":closest, "final_forward_mps":-sim.body.linear_velocity.z}
	if closest <= 0 or closest > 6.0 or -sim.body.linear_velocity.z > 5.0:
		failures.append("target pass-through")

func run() -> void:
	await setup()
	results["scale"] = sim.performance
	results["mass"] = sim.body.mass
	results["rated_N"] = sim.frame.engines.map(func(j):return j.rated)
	for speed in [16.34,32.68]:
		for manual in [true,false]:
			await straight(("shift_" if manual else "auto_")+str(speed),Vector3.FORWARD,speed,manual)
	await straight("damaged_shift",Vector3.FORWARD,16.34,true,true)
	await straight("side_shift",Vector3.RIGHT,16.34,true)
	await straight("reverse_shift",Vector3.BACK,16.34,true)
	await straight("combined_shift",Vector3(1,1,-1).normalized(),16.34,true)
	for cap in [60,120,240]:
		if cap<=sim.max_speed: await acceleration_trial(cap)
	for degrees in [16,90,180]: await turn_trial(degrees)
	for coupled in [true,false]:
		for axis in [Vector3.RIGHT,Vector3.UP,Vector3.FORWARD]:
			await setup()
			sim.coupled = coupled
			sim.set_controls(axis, Vector3.ZERO, false)
			await ticks(60)
			var key := ("coupled_" if coupled else "free_") + str(axis.max_axis_index() if axis.z==0 else 2)
			results[key] = sim.actual_force_world.length()/sim.body.mass
	await setup()
	sim.coupled = false
	sim.speed_limit = 5
	sim.body.linear_velocity = Vector3.FORWARD*10
	await ticks(60)
	var coast: float = sim.body.linear_velocity.length()
	sim.set_controls(Vector3.RIGHT, Vector3.ZERO, false)
	await ticks(90)
	var side: Vector3 = sim.body.linear_velocity
	sim.set_controls(Vector3.FORWARD,Vector3.ZERO,true)
	await ticks(115)
	results["drift"] = {"coast":coast,"tangent":side.length(),"lateral":side.x,"brake_over_input":sim.body.linear_velocity.length()}
	if absf(coast-10)>.002 or side.length()>10.01 or side.x<.5: failures.append("coast")
	for damage in [false,true]:
		await setup()
		sim.set_faults(damage,damage)
		sim.set_controls(Vector3(1,1,-1), Vector3(.7,1,.6),false)
		await ticks(130)
		sim.set_controls(Vector3(-1,-1,1), Vector3(-.7,-1,-.6),true)
		await ticks(120)
	results["outlets"] = {"cone_excess_deg":worst_cone_excess,"health_excess":worst_capacity_excess,"force_error_N":worst_force_residual,"torque_error_Nm":torque_residual,"min_linear_fraction":minimum_mix.x,"min_angular_fraction":minimum_mix.y,"max_power":max_jet}
	if worst_cone_excess>.02 or worst_capacity_excess>.0001 or torque_residual>5.0: failures.append("balance")
	await impact_trial()
	results["failures"] = failures
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(results,"  "))
	quit(0 if failures.is_empty() else 1)
