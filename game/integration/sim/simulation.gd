extends Node3D

signal sim_event(kind: String, data: Dictionary)

const Airframe = preload("res://integration/sim/airframe.gd")
const TrainingRange = preload("res://integration/sim/training_range.gd")
const Pulse = preload("res://beam.gd")
const DRIVE_ACCEL := Vector3(20.69, 21.38, 35.17)
const CRUISE := Vector3(34,32,64)
const TURN_RATE := Vector3(0.64,0.73,0.87)
const AREA_ANGLE := 0.115
const SCAN_INTERVAL := 0.10

var body := RigidBody3D.new()
var frame := Airframe.new()
var arena := TrainingRange.new()
var pulse := Pulse.new()
var command := Vector3.ZERO
var turn := Vector3.ZERO
var brake_button := false
var yaw := 0.0
var pitch := 0.0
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

func _ready() -> void:
	add_child(arena)
	body.name = "FT01"
	body.mass = 14500
	body.inertia = Vector3(180000,140000,170000)
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector3(0,1.65,0)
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
	capsule.height = 12.8
	capsule.radius = 2.1
	hull.shape = capsule
	body.add_child(hull)
	body.add_child(frame)
	add_child(pulse)
	for ray in pulse.rays:
		ray.visible = false
	pulse.flare.visible = false
	for id in arena.beacons:
		returns[id] = {"seen": false, "time": 0.0, "position": Vector3.ZERO, "velocity": Vector3.ZERO}
	refresh_contacts()

func set_controls(translation: Vector3, rotation_command: Vector3, brake: bool) -> void:
	command = translation.limit_length()
	turn = rotation_command.limit_length()
	brake_button = brake

func set_aim(new_yaw: float, new_pitch: float) -> void:
	yaw = clampf(new_yaw, -1.45, 1.45)
	pitch = clampf(new_pitch, -1.25, 1.25)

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
	if sim_time >= next_scan:
		observe()
		next_scan = sim_time + SCAN_INTERVAL
	refresh_contacts()
	var axes := body.global_basis.orthonormalized()
	var relative_aim := Vector3(-sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch))
	desired_world = axes * relative_aim
	var limit := aim_limit()
	var radial := Vector2(yaw,pitch)
	var overflow := radial - radial.limit_length(limit)
	follow_command = Vector3(overflow.y,overflow.x,0) * 3.4
	follow_command = follow_command.limit_length(1)
	update_flight(axes,delta)
	update_guidance(axes, relative_aim)
	var live_aim := relative_aim
	if lock_id != "" and assist_point is Vector3:
		live_aim = axes.inverse() * frame.muzzle.global_position.direction_to(assist_point)
	if live_aim.angle_to(Vector3.FORWARD) > limit:
		live_aim = Vector3.FORWARD.slerp(live_aim, limit/Vector3.FORWARD.angle_to(live_aim))
	raise_weight = move_toward(raise_weight, 1, delta * 3.6)
	frame.rotation_load = (axes.inverse() * body.angular_velocity / TURN_RATE).limit_length()
	frame.step(delta, axes.inverse()*acceleration, frame.rotation_load.y, live_aim, raise_weight, thrust, recoil_pulse)
	frame.update_mounts()
	recoil_pulse = 0
	if held_trigger:
		held_trigger = false
		if raise_weight >= 0.88:
			fire()

func aim_limit() -> float:
	return deg_to_rad(7) if arm_fault else deg_to_rad(24)

func update_flight(axes: Basis, delta: float) -> void:
	acceleration = (body.linear_velocity - last_velocity) / delta
	last_velocity = body.linear_velocity
	var local_v := axes.inverse() * body.linear_velocity
	auto_braking = coupled and command.is_zero_approx() and not brake_button and local_v.length() > 0.18
	braking = brake_button or auto_braking
	var wanted := command * DRIVE_ACCEL
	if coupled or brake_button:
		var demand := Vector3.ZERO if brake_button else command * CRUISE
		wanted = (demand - local_v) * 1.9
	elif local_v.length() > 120 and wanted.dot(local_v) > 0:
		wanted -= wanted.project(local_v)
	var desired_force := wanted.clamp(-DRIVE_ACCEL, DRIVE_ACCEL) * body.mass
	var target_spin := (turn + follow_command).limit_length() * TURN_RATE
	var torque := (target_spin - axes.inverse() * body.angular_velocity) * body.inertia * 3.2
	# Track the force and turning moment together as the backpack shifts with its skeleton.
	# Dividing moments by a typical lever length gives both residuals comparable units.
	var force_error := desired_force
	var moment_error := torque / 2.0
	for jet in frame.engines:
		jet.power = 0.0
		jet.lever = (Vector3(jet.mount) - body.center_of_mass).cross(Vector3(jet.force)) / 2.0
	for pass_index in 9:
		for i in frame.engines.size():
			var index := i if pass_index % 2 == 0 else frame.engines.size() - 1 - i
			var jet: Dictionary = frame.engines[index]
			var direction: Vector3 = jet.force
			var lever: Vector3 = jet.lever
			var rating: float = jet.rated
			var previous: float = jet.power * rating
			var request := (force_error.dot(direction) + moment_error.dot(lever)) / (1.0 + lever.length_squared())
			var amount := clampf(previous + request, 0, rating * float(jet.health))
			force_error -= direction * (amount - previous)
			moment_error -= lever * (amount - previous)
			jet.power = amount / rating
	var net := Vector3.ZERO
	for jet in frame.engines:
		var direction: Vector3 = jet.force
		var max_force := float(jet.rated)
		var local_force: Vector3 = direction * max_force * float(jet.power)
		net += local_force
		body.apply_force(axes * local_force, axes * Vector3(jet.mount))
	thrust = ((net / body.mass) / DRIVE_ACCEL).clamp(Vector3.ONE*-1.0,Vector3.ONE)

func cast_line(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,3)
	return get_world_3d().direct_space_state.intersect_ray(query)

func observe() -> void:
	var origin := get_sensor_pose().origin
	for id in returns:
		if id == "KITE-7" and not feed_enabled:
			continue
		var beacon: Node3D = arena.beacons[id]
		var point := beacon.global_position
		var dist := origin.distance_to(point)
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
		var line := axes.inverse() * frame.muzzle.global_position.direction_to(row.position)
		var angle := pointing.angle_to(line)
		if angle > AREA_ANGLE or Vector3.FORWARD.angle_to(line) > aim_limit():
			continue
		var rank := angle - (AREA_ANGLE if row.id == reference_id else 0.0)
		if rank < best:
			best = rank
			candidate_id = row.id
			assist_point = row.position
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
	next_shot = sim_time + 0.32
	shots += 1
	recoil_pulse = 1
	var start := frame.muzzle.global_position
	var axis := -frame.muzzle.global_basis.z.normalized()
	var endpoint := start + axis * 800
	var impact := cast_line(start,endpoint)
	last_shot_id = ""
	if not impact.is_empty():
		endpoint = impact.position
		last_shot_id = impact.collider.get_meta("track_id","")
	pulse.fire(start,endpoint,last_shot_id != "")
	sim_event.emit("shot", {"start":start,"end":endpoint,"axis":axis,"index":shots})
	if last_shot_id != "":
		hits += 1
		last_hit_id = last_shot_id
		arena.flash(last_hit_id)
		sim_event.emit("hit", {"id":last_hit_id,"position":endpoint,"index":hits})
	else:
		sim_event.emit("miss", {"position":endpoint, "obstructed":not impact.is_empty()})

func telemetry() -> Dictionary:
	var axes := body.global_basis.orthonormalized()
	var jets: Array[Dictionary] = []
	for j in frame.engines:
		jets.append({"id":j.id,"position":j.mount,"direction":j.force,"rated_force":j.rated,"actual_force":float(j.rated)*float(j.power),"health":j.health})
	var parts := [
		{"id":"hull","name":"FT-01 hull","state":"OK","value":body.linear_velocity.length(),"unit":"m/s"},
		{"id":"thruster","name":"Port main jet","state":"LIMIT" if thruster_fault else "OK","value":18 if thruster_fault else 100,"unit":"%"},
		{"id":"arm","name":"Right arm drive","state":"LIMIT" if arm_fault else "OK","value":rad_to_deg(aim_limit()),"unit":"deg"},
		{"id":"weapon","name":"Hand beam","state":"OK","value":shots,"unit":"shots"},
		{"id":"sensor","name":"Range receiver","state":"OK" if feed_enabled else "OFFLINE","value":1 if feed_enabled else 0,"unit":"link"}]
	return {"sim_time":sim_time,"position":body.global_position,"velocity":body.linear_velocity,"acceleration":acceleration,
		"speed":body.linear_velocity.length(),"attitude":axes.get_euler(),"angular_velocity":axes.inverse()*body.angular_velocity,
		"local_velocity":axes.inverse()*body.linear_velocity,"local_acceleration":axes.inverse()*acceleration,
		"thrust":thrust,"coupled":coupled,"braking":braking,"auto_braking":auto_braking,"thruster_fault":thruster_fault,"arm_fault":arm_fault,
		"feed_enabled":feed_enabled,"thrusters":jets,"components":parts,"contacts":tracks.duplicate(true),
		"reference_id":reference_id,"candidate_id":candidate_id,"lock_id":lock_id,"weapon_mode":weapon_mode,
		"muzzle_position":frame.muzzle.global_position,"muzzle_direction":-frame.muzzle.global_basis.z.normalized(),"aim_direction":desired_world,
		"assist_point":assist_point,"aim_limit":aim_limit(),"area_angle":AREA_ANGLE,"follow_command":follow_command,
		"shots":shots,"hits":hits,"last_hit_id":last_hit_id,"last_shot_id":last_shot_id,"remote_units":[],
		"pose":frame.sample_pose,"primary_grip_error_m":frame.primary_error,"support_grip_error_m":frame.support_error,
		"support_grip_weight":frame.support_weight}
