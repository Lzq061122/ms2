extends "flight002a_trials.gd"

func run() -> void:
	await setup()
	sim.body.position = Vector3.ZERO
	sim.apply_pointer(Vector2(0,-.0102))
	await ticks(60)
	sim.set_controls(Vector3.FORWARD, Vector3.ZERO, false, true)
	await ticks(630)
	results["departure"] = {"speed":sim.body.linear_velocity.length(),"forward_m":-sim.body.position.z,"spin":sim.body.angular_velocity.length()}
	if sim.body.position.z > -680 or sim.body.angular_velocity.length()>.01: failures.append("departure")
	for dual in [false,true]:
		await setup()
		sim.frame.two_handed = dual
		sim.cycle_weapon()
		sim.toggle_pointer_mode()
		sim.apply_pointer(Vector2(.65,0))
		await ticks(90)
		var before: float = rad_to_deg(Vector3.FORWARD.angle_to(-sim.frame.weapon_transform.basis.z))
		sim.set_faults(false,true)
		sim.trigger()
		await ticks(2)
		if sim.shots!=0 or sim.ready_to_fire(): failures.append("fault retraction")
		await ticks(19)
		sim.trigger()
		await ticks(2)
		if sim.shots!=1: failures.append("recovered input")
		results["arm_fault_" + ("dual" if dual else "single")] = {"before_deg":before, "after_deg":rad_to_deg(Vector3.FORWARD.angle_to(-sim.frame.weapon_transform.basis.z)), "accepted":sim.shots}
	for damage in [false,true]:
		for boost in [false,true]:
			for direction in [Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3(1,1,-1).normalized()]:
				await setup()
				sim.set_faults(damage, false)
				sim.set_controls(direction, Vector3.ZERO, false, boost)
				await ticks(60)
				var key := ("damaged " if damage else "healthy ")+("boost " if boost else "normal ")+str(direction)
				results[key] = sim.actual_force_world.length()/sim.body.mass
				if Vector3(sim.actual_force_world).normalized().dot(direction)<.999: failures.append(key)
	for boost in [false,true]:
		await setup()
		sim.speed_limit = 1200
		var start: Vector3 = sim.body.position
		sim.set_controls(Vector3.FORWARD, Vector3.ZERO, false, boost)
		var n := 0
		var peak_drift := 0.0
		var step_error := 0.0
		while sim.body.linear_velocity.length()<1199.99 and n<9000:
			var before: Vector3 = sim.body.position
			await ticks(1)
			n+=1
			peak_drift=maxf(peak_drift,Vector2(sim.body.position.x-start.x,sim.body.position.y-start.y).length())
			step_error=maxf(step_error,(sim.body.position-before-sim.body.linear_velocity/60).length())
		var name_ := "boost" if boost else "normal"
		if n>=9000: failures.append(name_)
		results[name_] = {"s":n/60.0,"m":sim.body.position.distance_to(start),"mps":sim.body.linear_velocity.length(),"drift_m":peak_drift,"step_error_m":step_error}
		print(name_,results[name_])
		start=sim.body.position
		sim.set_controls(Vector3.FORWARD, Vector3.ZERO, true, true)
		n=0
		while sim.body.linear_velocity.length()>.18 and n<30000:
			await ticks(1)
			n+=1
		results[name_+"_stop"] = {"s":n/60.0,"m":sim.body.position.distance_to(start),"end_mps":sim.body.linear_velocity.length()}
		if n>=30000: failures.append("stop")
	for manual in [true,false]:
		await straight("X" if manual else "auto", Vector3.FORWARD,16.34,manual)
	for angle in [16,90,180]: await turn_trial(angle)
	await impact_trial()
	await setup()
	sim.coupled=false
	sim.body.linear_velocity=Vector3.FORWARD*35
	sim.speed_limit=5
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,false,true)
	await ticks(100)
	if absf(sim.body.linear_velocity.length()-35)>.005: failures.append("coast")
	sim.set_controls(Vector3.RIGHT,Vector3.ZERO,false,true)
	await ticks(70)
	if sim.body.linear_velocity.length()>35.01 or sim.body.linear_velocity.x<1: failures.append("over limit")
	for damage in [false,true]:
		sim.set_faults(damage,damage)
		sim.set_controls(Vector3(1,1,-1), Vector3(.7,1,.6),false,true)
		await ticks(130)
		sim.set_controls(Vector3(-1,-1,1), Vector3(-.7,-1,-.6),true,true)
		await ticks(120)
	results["outlets"] = {"cone_excess_deg":worst_cone_excess,"health_excess":worst_capacity_excess,"force_error_N":worst_force_residual,"torque_error_Nm":torque_residual,"min_linear_fraction":minimum_mix.x,"min_angular_fraction":minimum_mix.y,"max_power":max_jet}
	if worst_cone_excess>.02 or worst_capacity_excess>.0001 or torque_residual>5.0 or worst_force_residual>3.0: failures.append("balance")
	results["failures"] = failures
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(results,"  "))
	quit(0 if failures.is_empty() else 1)
