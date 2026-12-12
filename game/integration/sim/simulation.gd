extends Node3D

signal sim_event(kind: String, data: Dictionary)

const Ft01 = preload("res://ft01_spec.gd")
const Airframe = preload("res://integration/sim/airframe.gd")
const Rx93 = preload("res://integration/sim/rx93_airframe.gd")
const RxAllocator = preload("res://integration/sim/rx93_allocation.gd")
const TrainingRange = preload("res://integration/sim/training_range.gd")
const Pulse = preload("res://beam.gd")
const DRIVE_ACCEL := Vector3(20.69, 21.38, 35.17)
const CRUISE := Vector3(34,32,64)
const TURN_RATE := Vector3(0.64,0.73,0.87)
const AREA_ANGLE := 0.115
const SCAN_INTERVAL := 0.10

var kit
var fleet
var body := RigidBody3D.new()
var frame: Airframe
var airframe_name := "FT-01"
var camera_scale := 1.0
var ms_ifcs := false
var brake_capacity := 0.0
var stop_estimate := false
var speed_limit := 60.0
var performance := 1.0
var max_speed := 120.0
var drive_accel := DRIVE_ACCEL
var cruise_speed := CRUISE
var turn_rate := TURN_RATE
var arena := TrainingRange.new()
var pulse := Pulse.new()
var command := Vector3.ZERO
var turn := Vector3.ZERO
var brake_button := false
var boost_button := false
var boost_active := false
var boost_limited := false
var normal_fraction := .8
var main_budget := 0.0
var independent_gun := false
var gun_local := Vector3.FORWARD
var normal_gun_trim := Vector3.FORWARD
var view_lead := Vector2.ZERO
var aim_limited := false
var pointer_overrun := 0.0
var pointer_request_world := Vector3.FORWARD
var muzzle_impact_point := Vector3.ZERO
var muzzle_impact := {}
var coupled := true
var braking := false
var auto_braking := false
var thruster_fault := false
var arm_fault := false
var feed_enabled := true
var weapon_mode := "AREA"
var reference_id := ""
var candidate_id := ""
var lock_id := ""
var assist_point: Variant = null
var follow_command := Vector3.ZERO
var acceleration := Vector3.ZERO
var thrust := Vector3.ZERO
var last_velocity := Vector3.ZERO
var desired_world := Vector3.FORWARD
var sim_time := 0.0
var next_scan := 0.0
var returns := {}
var tracks: Array[Dictionary] = []
var held_trigger := false
var next_shot := 0.0
var shots := 0
var hits := 0
var last_hit_id := ""
var last_shot_id := ""
var recoil_pulse := 0.0
var raise_weight := 0.0
var weapon_raised := true
var flight_reference := Basis.IDENTITY
var attitude_goal := Basis.IDENTITY
var speed_target_active := true
var requested_velocity_world := Vector3.ZERO
var requested_acceleration_world := Vector3.ZERO
var requested_force_world := Vector3.ZERO
var actual_force_world := Vector3.ZERO
var requested_moment_local := Vector3.ZERO
var actual_moment_local := Vector3.ZERO
var desired_spin_local := Vector3.ZERO
var authority := Vector2.ONE
var allocation := preload("res://integration/sim/thruster_allocation.gd").new()
var vectors := preload("res://integration/sim/flight_vectors.gd").new()

func toggle_debug() -> void:
	vectors.visible = not vectors.visible

func _ready() -> void:
	add_child(arena)
	var use_rx93 := Rx93.available()
	frame = Rx93.new() if use_rx93 else Airframe.new()
	if use_rx93:
		ms_ifcs = true
		performance = 2.0 # head and pointer response from 002A only
		frame.configure_response(performance)
		body.continuous_cd = true
	body.name = "RX93" if use_rx93 else "FT01"
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.mass = Ft01.MASS
	body.inertia = Ft01.INERTIA
	body.center_of_mass = Ft01.CENTER_OF_MASS
	body.gravity_scale = 0
	body.can_sleep = false
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = 0
	body.angular_damp = 0
	body.collision_layer = 4
	body.collision_mask = 3
	add_child(body)
	var hull := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 21.0 if use_rx93 else Ft01.COLLISION_HEIGHT
	capsule.radius = 2.85 if use_rx93 else Ft01.COLLISION_RADIUS
	hull.shape = capsule
	body.add_child(hull)
	body.add_child(frame)
	if use_rx93:
		var data: Dictionary = frame.profile
		var rx_allocation := RxAllocator.new()
		rx_allocation.load_profile(data)
		main_budget = data.main_budget_N
		normal_fraction = data.flight.normal_fraction
		speed_limit = data.flight.limit_default_mps
		max_speed = data.flight.limit_max_mps
		arena.make_speed_lane()
		allocation = rx_allocation
		body.mass = data.mass
		body.inertia = RxAllocator.vector(data.inertia)
		body.center_of_mass = RxAllocator.vector(data.center)
		airframe_name = "RX-93"
		camera_scale = 1.65
		drive_accel = Vector3.ONE * (main_budget / body.mass)
		cruise_speed = Vector3(18, 12, 42)
		turn_rate = Vector3(.32, .43, .42) * performance
	flight_reference = body.global_basis.orthonormalized()
	allocation.configure(frame.engines, body.center_of_mass)
	add_child(vectors)
	add_child(pulse)
	for ray in pulse.rays:
		ray.visible = false
	pulse.flare.visible = false
	for id in arena.beacons:
		returns[id] = {"seen": false, "time": 0.0, "position": Vector3.ZERO, "velocity": Vector3.ZERO}
	refresh_contacts()

func set_controls(translation: Vector3, rotation_command: Vector3, brake: bool, boost := false) -> void:
	command = translation.limit_length()
	turn = rotation_command.limit_length()
	brake_button = brake
	boost_button = ms_ifcs and boost

func direction_angles(direction: Vector3) -> Vector2:
	return Vector2(atan2(-direction.x,-direction.z), asin(clampf(direction.y,-1.0,1.0)))

func pointer_angles() -> Vector2:
	var local := gun_local if independent_gun else body.global_basis.transposed() * (flight_reference * normal_gun_trim)
	return direction_angles(local.normalized())

func pointing(angles: Vector2) -> Vector3:
	return Vector3(-sin(angles.x)*cos(angles.y),sin(angles.y),-cos(angles.x)*cos(angles.y))

func in_cone(direction: Vector3, limit: float) -> Vector3:
	var angle := Vector3.FORWARD.angle_to(direction)
	if angle <= limit:
		return direction
	var side := Vector3(direction.x,direction.y,0)
	if side.length_squared() < 0.00000001:
		side = Vector3.RIGHT
	return Vector3.FORWARD * cos(limit) + side.normalized() * sin(limit)

func toggle_pointer_mode() -> void:
	var muzzle := -frame.muzzle.global_basis.z.normalized()
	independent_gun = not independent_gun
	if independent_gun:
		gun_local = in_cone(body.global_basis.transposed() * muzzle, aim_limit())
	else:
		normal_gun_trim = (flight_reference.transposed() * muzzle).normalized()
	aim_limited = false
	pointer_overrun = 0.0
	desired_world = muzzle
	pointer_request_world = muzzle
	cancel_trigger()
	sim_event.emit("mode", {"independent_aim":independent_gun})

func apply_pointer(delta_angles: Vector2) -> void:
	if delta_angles.is_zero_approx():
		return
	if independent_gun:
		var angles := (direction_angles(gun_local) + delta_angles).clamp(Vector2(-1.55,-1.55),Vector2(1.55,1.55))
		var request := pointing(angles)
		var excess := Vector3.FORWARD.angle_to(request) - aim_limit()
		pointer_overrun = minf(deg_to_rad(4.0),pointer_overrun + excess) if excess > 0.0 else 0.0
		gun_local = in_cone(request,aim_limit())
		return
	var change := (Basis(Vector3.UP,delta_angles.x) * Basis(Vector3.RIGHT,delta_angles.y)).get_rotation_quaternion()
	var forward := -body.global_basis.z.normalized()
	var target := flight_reference * Basis(change)
	# Discard input beyond the available lead instead of saving a queue of future turns.
	var bound := maxf(deg_to_rad(38.0), forward.angle_to(-flight_reference.z))
	if forward.angle_to(-target.z) > bound:
		var low := 0.0
		var high := 1.0
		for i in 10:
			var mid := (low+high)*0.5
			var intermediate := flight_reference * Basis(Quaternion.IDENTITY.slerp(change,mid))
			if forward.angle_to(-intermediate.z) <= bound:
				low = mid
			else:
				high = mid
		target = flight_reference * Basis(Quaternion.IDENTITY.slerp(change,low))
	flight_reference = target.orthonormalized()
	# The off-centre gun captured on exit recentres only through subsequent pointer travel.
	var offset := Vector3.FORWARD.angle_to(normal_gun_trim)
	if offset > 0.00001:
		normal_gun_trim = in_cone(normal_gun_trim,maxf(0.0,offset - delta_angles.length() * 0.72))

func get_sensor_pose() -> Transform3D:
	return frame.lens.global_transform if frame.lens.is_inside_tree() else body.global_transform

func toggle_coupled() -> void:
	coupled = not coupled
	sim_event.emit("mode", {"coupled":coupled})

func cycle_weapon() -> void:
	weapon_mode = "PRECISION" if weapon_mode == "AREA" else "AREA"
	candidate_id = ""
	change_lock("")
	assist_point = null
	sim_event.emit("mode", {"weapon_mode":weapon_mode})

func trigger() -> void:
	if sim_time >= next_shot:
		held_trigger = true

func cancel_trigger() -> void:
	held_trigger = false

func request_remote_task(_unit_id: String, _target_id: String) -> bool:
	# This airframe carries no live remote training units.
	return false

func set_faults(thruster: bool, arm: bool) -> void:
	if thruster != thruster_fault:
		thruster_fault = thruster
		frame.engines[0].health = 0.18 if thruster else 1.0
		frame.port_alarm.visible = thruster
		sim_event.emit("fault" if thruster else "recovery", {"id":"thruster"})
	if arm != arm_fault:
		arm_fault = arm
		frame.wrist_alarm.visible = arm
		sim_event.emit("fault" if arm else "recovery", {"id":"arm"})

func set_feed(enabled: bool) -> void:
	if feed_enabled != enabled:
		feed_enabled = enabled
		next_scan = sim_time
		sim_event.emit("recovery" if enabled else "fault", {"id":"sensor"})

func set_reference(id: String) -> void:
	if id == "":
		reference_id = ""
	else:
		for contact in tracks:
			if contact.id == id and contact.state == "LIVE":
				reference_id = id
				break

func _physics_process(delta: float) -> void:
	sim_time += delta
	arena.advance(sim_time, delta)
	if fleet and fleet.active:fleet.tick(delta)
	if sim_time >= next_scan:
		observe()
		next_scan = sim_time + SCAN_INTERVAL
	refresh_contacts()
	if fleet and fleet.active:fleet.guide(delta)
	var axes := body.global_basis.orthonormalized()
	var pilot_spin := turn * turn_rate
	if not pilot_spin.is_zero_approx():
		flight_reference = (flight_reference * Basis(pilot_spin.normalized(), pilot_spin.length() * delta)).orthonormalized()
	var limit := aim_limit()
	if independent_gun:
		var remaining := Vector3.FORWARD.angle_to(gun_local) - limit
		if remaining > 0.0001:
			pointer_overrun = minf(deg_to_rad(4.0),maxf(pointer_overrun,remaining))
		gun_local = in_cone(gun_local,limit)
		if Vector3.FORWARD.angle_to(gun_local) < limit-0.0002:
			pointer_overrun = 0.0
	var requested := axes * gun_local if independent_gun else flight_reference * normal_gun_trim
	pointer_request_world = requested.normalized()
	if independent_gun and pointer_overrun > 0.0:
		# The reticle may show a short unreachable request; it never feeds a servo or a flight control.
		var radial := Vector3(gun_local.x,gun_local.y,0).normalized()
		var shown_angle := limit + pointer_overrun
		pointer_request_world = axes * (Vector3.FORWARD*cos(shown_angle) + radial*sin(shown_angle))
	var before_limit := (axes.transposed() * requested).normalized()
	aim_limited = Vector3.FORWARD.angle_to(before_limit) >= limit - 0.0002
	var relative_aim := in_cone(before_limit,limit)
	desired_world = (axes * relative_aim).normalized()
	attitude_goal = flight_reference
	view_lead = direction_angles(in_cone(axes.transposed() * -flight_reference.z,deg_to_rad(27.0)))
	# Absolute orientation error in hull coordinates. A stationary wrist demand has a finite end pose.
	var error := (axes.transposed() * attitude_goal).get_rotation_quaternion().normalized()
	if error.w < 0.0:
		error = -error
	var correction := Vector3.ZERO
	var angle := error.get_angle()
	if angle > 0.0001:
		var spin_rate := angle * 2.6
		if ms_ifcs:
			var stopping_alpha: float = allocation.braking_alpha(frame.engines,error.get_axis(),body.inertia)
			# Leave braking headroom when the nozzle mix is shared with translation.
			spin_rate = minf(1.3 * performance, minf(sqrt(1.65 * stopping_alpha * angle), angle * 6.5 * performance))
		correction = error.get_axis() * spin_rate
	# Track a moving keyboard target with the same stopping envelope as mouse
	# input. Extra feed-forward would leave no distance to brake on release.
	if performance > 1.0:
		pilot_spin = Vector3.ZERO
	follow_command = correction
	desired_spin_local = (axes.transposed() * (flight_reference * pilot_spin) + correction).limit_length(1.45 * performance)
	update_flight(axes,delta)
	update_guidance(axes, relative_aim)
	var live_aim := relative_aim
	if lock_id != "" and assist_point is Vector3:
		live_aim = axes.inverse() * frame.muzzle.global_position.direction_to(assist_point)
	if live_aim.angle_to(Vector3.FORWARD) > limit:
		live_aim = Vector3.FORWARD.slerp(live_aim, limit/Vector3.FORWARD.angle_to(live_aim))
	if ms_ifcs:
		frame.advance_support(raise_weight,weapon_raised and not (kit and kit.requested==3),delta)
	if not ms_ifcs or frame.support_blend <= .001:
		raise_weight = move_toward(raise_weight, 1.0 if weapon_raised else 0.0, delta * (2.8 if weapon_raised else 2.0))
	frame.rotation_load = (axes.inverse() * body.angular_velocity / turn_rate).limit_length()
	frame.steer_request = view_lead
	frame.step(delta, axes.inverse()*acceleration, frame.rotation_load.y, live_aim, raise_weight, thrust, recoil_pulse)
	frame.update_mounts()
	if kit: kit.tick(delta)
	var origin := frame.muzzle.global_position
	muzzle_impact_point = origin - frame.muzzle.global_basis.z.normalized() * (fleet.BEAM if fleet and fleet.active else 800.0)
	muzzle_impact = cast_line(origin,muzzle_impact_point)
	if not muzzle_impact.is_empty():
		muzzle_impact_point = muzzle_impact.position
	vectors.update_vectors(self)
	recoil_pulse = 0
	if held_trigger:
		held_trigger = false
		if ready_to_fire():
			fire()

func ready_to_fire() -> bool:
	if kit and not kit.can_shoot(): return false
	if not weapon_raised or raise_weight < (.94 if ms_ifcs else .88):
		return false
	if not ms_ifcs or (kit and kit.active==3): return true
	# A damaged arm may still be returning from outside its newly reduced arc.
	return frame.braced() and Vector3.FORWARD.angle_to(-frame.weapon_transform.basis.z) <= aim_limit() + .0001

func aim_limit() -> float:
	if arm_fault: return deg_to_rad(7)
	return deg_to_rad(9 if ms_ifcs and (frame.two_handed or frame.support_blend>0.0) else 24)

func balanced_accel(axes: Basis, direction: Vector3) -> float:
	return allocation.balanced_limit(frame.engines, axes.transposed() * direction, main_budget) / body.mass

func update_flight(axes: Basis, delta: float) -> void:
	acceleration = (body.linear_velocity - last_velocity) / delta
	last_velocity = body.linear_velocity
	var velocity_in_reference := flight_reference.transposed() * body.linear_velocity
	auto_braking = coupled and command.is_zero_approx() and not brake_button and body.linear_velocity.length() > 0.18
	braking = brake_button or auto_braking
	speed_target_active = coupled or brake_button
	requested_velocity_world = flight_reference * (command * cruise_speed) if coupled and not brake_button else Vector3.ZERO
	var wanted := command * drive_accel
	if ms_ifcs:
		requested_velocity_world = flight_reference * command * speed_limit if coupled and not brake_button else Vector3.ZERO
		var input_world := flight_reference * command
		var demand := requested_velocity_world - body.linear_velocity if speed_target_active else input_world
		var direction := demand.normalized()
		var available := balanced_accel(axes,direction)
		var boost := boost_button and not brake_button and input_world.dot(direction) > .001
		var cap := available * (1.0 if brake_button or boost else normal_fraction)
		if speed_target_active:
			requested_acceleration_world = (demand / delta).limit_length(cap)
		else:
			requested_acceleration_world = input_world * cap
			if not command.is_zero_approx():
				var ceiling := maxf(body.linear_velocity.length(), speed_limit)
				var next := body.linear_velocity + requested_acceleration_world * delta
				if next.length() > ceiling:
					var tangent := (next.limit_length(ceiling) - body.linear_velocity) / delta
					var tangent_cap := balanced_accel(axes,tangent.normalized())
					requested_acceleration_world = tangent.limit_length(tangent_cap * (1.0 if boost else normal_fraction))
		boost_active = boost and requested_acceleration_world.dot(input_world) > .001
	else:
		if coupled or brake_button:
			wanted = flight_reference.transposed() * (requested_velocity_world - body.linear_velocity) * 1.9
		elif velocity_in_reference.length() >= 120.0 and wanted.dot(velocity_in_reference) > 0.0:
			wanted -= wanted.project(velocity_in_reference)
		requested_acceleration_world = flight_reference * wanted.clamp(-drive_accel, drive_accel)
	requested_force_world = requested_acceleration_world * body.mass
	var local_spin := axes.transposed() * body.angular_velocity
	requested_moment_local = (desired_spin_local - local_spin) * body.inertia * 6.0
	if ms_ifcs:
		var angular_accel := ((desired_spin_local - local_spin) * (24.0 * sqrt(performance))).limit_length(3.4 * performance)
		requested_moment_local = angular_accel * body.inertia
	authority = allocation.allocate(frame.engines, axes.transposed() * requested_force_world, requested_moment_local)
	if ms_ifcs:
		brake_capacity = 0.0
		stop_estimate = false
		if body.linear_velocity.length_squared() > .04:
			var brake_dir := -body.linear_velocity.normalized()
			brake_capacity = minf(main_budget, allocation.remaining_force(frame.engines,axes.transposed()*brake_dir))/body.mass
			stop_estimate = brake_capacity > .1 and body.angular_velocity.length() < .035 and desired_spin_local.length() < .035
	var net := Vector3.ZERO
	actual_moment_local = Vector3.ZERO
	for jet in frame.engines:
		var amount := float(jet.rated) * float(jet.power)
		var local_force := Vector3(jet.force) * amount
		jet.applied_mount = jet.mount
		jet.applied_moment = Vector3(jet.unit_moment) * amount
		actual_moment_local += Vector3(jet.applied_moment)
		net += local_force
		body.apply_force(axes * local_force, axes * Vector3(jet.mount))
	actual_force_world = axes * net
	boost_active = boost_active and authority.x > .001
	boost_limited = boost_button and not brake_button and not command.is_zero_approx() and (thruster_fault or not boost_active or authority.x < .98)
	thrust = ((net / body.mass) / drive_accel).clamp(-Vector3.ONE,Vector3.ONE)

func cast_line(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,3)
	return get_world_3d().direct_space_state.intersect_ray(query)

func observe() -> void:
	var origin := get_sensor_pose().origin
	if fleet and fleet.active:
		fleet.observe(origin)
		return
	for id in returns:
		if id == "KITE-7" and not feed_enabled:
			continue
		var beacon: Node3D = arena.beacons[id]
		var point := beacon.global_position
		var dist := origin.distance_to(point)
		# A destroyed powered relay leaves only the short-range optical return.
		if kit and id=="SILT-2" and not kit.intact and dist>160:continue
		if dist > 720:
			continue
		var crossing := cast_line(origin, point)
		if not crossing.is_empty() and crossing.collider != beacon:
			continue
		var sample: Dictionary = returns[id]
		var gap: float = sim_time - sample.time
		sample.velocity = (point - Vector3(sample.position)) / gap if sample.seen and gap > 0.001 and gap < 0.35 else Vector3.ZERO
		sample.position = point
		sample.time = sim_time
		sample.seen = true

func refresh_contacts() -> void:
	tracks.clear()
	for id in returns:
		var sample: Dictionary = returns[id]
		var age: float = sim_time - sample.time
		var state := "LOST"
		if sample.seen:
			if age <= 0.17:
				state = "LIVE"
			elif age <= 0.85:
				state = "PRED"
		var data := {"id": id, "state":state, "age":age, "position":null, "velocity":null, "distance":null, "height":null}
		if state != "LOST":
			var p: Vector3 = sample.position
			if state == "PRED":
				p += Vector3(sample.velocity) * age
			data.position = p
			data.velocity = sample.velocity
			data.distance = body.global_position.distance_to(p)
			data.height = (body.global_basis.inverse() * (p - body.global_position)).y
		tracks.append(data)

func update_guidance(axes: Basis, pointing: Vector3) -> void:
	var best := INF
	candidate_id = ""
	assist_point = null
	for row in tracks:
		if row.state != "LIVE":
			continue
		var point:Vector3=row.position
		if fleet and fleet.active:
			if row.distance>fleet.LOCK:continue
			point=fleet.aim(row)
		var line := axes.inverse() * frame.muzzle.global_position.direction_to(point)
		var angle := pointing.angle_to(line)
		if angle > AREA_ANGLE or Vector3.FORWARD.angle_to(line) > aim_limit():
			continue
		var rank := angle - (AREA_ANGLE if row.id == reference_id else 0.0)
		if rank < best:
			best = rank
			candidate_id = row.id
			assist_point = point
	change_lock(candidate_id if weapon_mode == "AREA" else "")

func change_lock(id: String) -> void:
	if lock_id == id:
		return
	var old := lock_id
	lock_id = id
	if old != "":
		sim_event.emit("cancel", {"id":old})
	if id != "":
		sim_event.emit("lock", {"id":id})

func fire() -> void:
	if not weapon_raised or raise_weight < 0.88:
		return
	if kit and kit.active==3:
		kit.blade.begin()
		return
	next_shot = sim_time + (1.45 if kit and kit.active == 1 else 0.32)
	shots += 1
	recoil_pulse = 1
	var start := frame.muzzle.global_position
	var axis := -frame.muzzle.global_basis.z.normalized()
	var endpoint := muzzle_impact_point
	var impact := muzzle_impact
	last_shot_id = ""
	if not impact.is_empty():
		last_shot_id = impact.collider.get_meta("track_id","")
	if kit and kit.active == 1:
		sim_event.emit("shot", {"start":start,"axis":axis,"index":shots,"launcher":true})
		kit.launch(start,axis)
		return
	pulse.fire(start,endpoint,last_shot_id != "")
	sim_event.emit("shot", {"start":start,"end":endpoint,"axis":axis,"index":shots})
	if last_shot_id != "":
		hits += 1
		last_hit_id = last_shot_id
		arena.flash(last_hit_id)
		sim_event.emit("hit", {"id":last_hit_id,"position":endpoint,"index":hits,"part":impact.collider.get_meta("part","")})
	else:
		sim_event.emit("miss", {"position":endpoint, "obstructed":not impact.is_empty()})

func telemetry() -> Dictionary:
	var axes := body.global_basis.orthonormalized()
	var jets: Array[Dictionary] = []
	for j in frame.engines:
		jets.append({"id":j.id,"position":j.mount,"applied_mount":j.get("applied_mount",j.mount),"moment_local":j.get("applied_moment",Vector3.ZERO),"direction":j.force,"rated_force":j.rated,"actual_force":float(j.rated)*float(j.power),"health":j.health})
	var parts := [
		{"id":"hull","name":airframe_name + " hull","state":"OK","value":body.linear_velocity.length(),"unit":"m/s"},
		{"id":"thruster","name":"Port main jet","state":"LIMIT" if thruster_fault else "OK","value":18 if thruster_fault else 100,"unit":"%"},
		{"id":"arm","name":"Right arm drive","state":"LIMIT" if arm_fault else "OK","value":rad_to_deg(aim_limit()),"unit":"deg"},
		{"id":"weapon","name":kit.title() if kit else ("Beam rifle" if airframe_name == "RX-93" else "Hand beam"),"state":"OK","value":shots,"unit":"shots"},
		{"id":"sensor","name":"Range receiver","state":"OK" if feed_enabled else "OFFLINE","value":1 if feed_enabled else 0,"unit":"link"}]
	if fleet and fleet.active:
		parts[0].value=roundi(fleet.pilot.capacity("core")*100)
		parts[0].unit="%"
		parts[0].name="RX-93 core"
		parts[0].state="LIMIT" if parts[0].value<100 else "OK"
		parts[4].name="Physical shield"
		parts[4].value=roundi(fleet.pilot.capacity("shield")*100.) if fleet.pilot.parts.has("shield") else 0
		parts[4].unit="%"
		parts[4].state="LIMIT" if parts[4].value==0 else "OK"
	return {"airframe":airframe_name,"sim_time":sim_time,"position":body.global_position,"velocity":body.linear_velocity,"acceleration":acceleration,
		"boost_input":boost_button,"boost_active":boost_active,"boost_limited":boost_limited,"performance":performance,"max_speed":max_speed,
		"ms_ifcs":ms_ifcs,"speed_limit":speed_limit if ms_ifcs else cruise_speed.z,"brake_capacity":brake_capacity,"stop_estimate":stop_estimate,"move_command":command,"flight_debug":vectors.visible,"reference_forward":-flight_reference.z,"reference_up":flight_reference.y,"reference_right":flight_reference.x,
		"attitude_goal_forward":-attitude_goal.z,"attitude_goal_up":attitude_goal.y,"hull_forward":-axes.z,"hull_up":axes.y,
		"speed_target_active":speed_target_active,"requested_velocity_world":requested_velocity_world,"requested_acceleration_world":requested_acceleration_world,
		"requested_force_world":requested_force_world,"actual_force_world":actual_force_world,
		"requested_moment_local":requested_moment_local,"actual_moment_local":actual_moment_local,"desired_spin_local":desired_spin_local,
		"rotation_authority":authority.y,"translation_authority":authority.x,"weapon_raised":weapon_raised,"raise_weight":raise_weight,
		"speed":body.linear_velocity.length(),"attitude":axes.get_euler(),"angular_velocity":axes.inverse()*body.angular_velocity,
		"local_velocity":axes.inverse()*body.linear_velocity,"local_acceleration":axes.inverse()*acceleration,
		"thrust":thrust,"coupled":coupled,"braking":braking,"auto_braking":auto_braking,"thruster_fault":thruster_fault,"arm_fault":arm_fault,
		"feed_enabled":feed_enabled,"thrusters":jets,"components":parts,"contacts":tracks.duplicate(true),
		"reference_id":reference_id,"candidate_id":candidate_id,"lock_id":lock_id,"weapon_mode":weapon_mode,
		"muzzle_position":frame.muzzle.global_position,"muzzle_direction":-frame.muzzle.global_basis.z.normalized(),"aim_direction":desired_world,
		"independent_aim":independent_gun,"aim_limited":aim_limited,"view_lead":view_lead,"pointer_request_world":pointer_request_world,"muzzle_impact_point":muzzle_impact_point,
		"assist_point":assist_point,"aim_limit":aim_limit(),"area_angle":AREA_ANGLE,"follow_command":follow_command,
		"shots":shots,"hits":hits,"last_hit_id":last_hit_id,"last_shot_id":last_shot_id,"remote_units":kit.status() if kit else [],"hand":kit.title() if kit else "",
		"two_handed":frame.two_handed,"ready":ready_to_fire(),
		"pose":frame.sample_pose,"primary_grip_error_m":frame.primary_error,"support_grip_error_m":frame.support_error,
		"support_grip_weight":frame.support_weight}
