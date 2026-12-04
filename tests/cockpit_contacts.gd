extends SceneTree

const CONTACT_TOLERANCE_METERS := .003
const DRIVE_LIMIT := preload("res://flight.gd").DRIVE_LIMIT
const DELTA := 1.0 / 60.0


func _initialize() -> void:
	probe.call_deferred()


func probe() -> void:
	var station = preload("res://cockpit.gd").new()
	root.add_child(station)
	var max_grip := 0.0
	var max_press := 0.0
	var max_pedal := 0.0
	var min_stem_clearance := INF
	var tests := 0
	for x in [-1.0, 0.0, 1.0]:
		for y in [-1.0, 0.0, 1.0]:
			for z in [-1.0, 0.0, 1.0]:
				var movement := Vector3(x, y, z).limit_length()
				for load_direction in [-1.0, 1.0]:
					for turn in [-1.0, 1.0]:
						var acceleration: Vector3 = movement * DRIVE_LIMIT * load_direction
						var braking: bool = load_direction < 0.0
						for tick in 120:
							if tick == 34:
								station.request_reach()
							station.step(DELTA, movement, turn, acceleration, 6.0, true, .6, braking)
							var sample: Dictionary = station.diagnostics()
							max_grip = maxf(max_grip, sample.grip_error_m)
							max_press = maxf(max_press, sample.press_error_m)
							max_pedal = maxf(max_pedal, sample.pedal_error_m)
							min_stem_clearance = minf(min_stem_clearance, right_stick_clearance(station))
						tests += 1
	var final: Dictionary = station.diagnostics()
	var complete: bool = final.confirm_count == tests and final.reach_complete == tests
	var pass_geometry := maxf(max_grip, maxf(max_press, max_pedal)) <= CONTACT_TOLERANCE_METERS
	print("A contact sweep: %d input combinations, %d taps, %d returns" % [tests, final.confirm_count, final.reach_complete])
	print("Maximum distance in meters: grip %.9f, index %.9f, ankle %.9f" % [max_grip, max_press, max_pedal])
	print("Minimum estimated sleeve-to-stick-shaft separation: %.3f m" % min_stem_clearance)
	quit(0 if complete and pass_geometry and min_stem_clearance > 0.0 else 1)


func right_stick_clearance(station: Node3D) -> float:
	var arm: Array = station.get("_arms")[1]
	var stick: Node3D = station.get("_sticks")[1]
	var stem_base := stick.transform * Vector3(0, .015, 0)
	var stem_end := stick.transform * Vector3(0, .181, 0)
	var shoulder: Vector3 = arm[0].position
	var elbow: Vector3 = arm[1].position
	var wrist: Vector3 = arm[2].position
	var upper := Geometry3D.get_closest_points_between_segments(stem_base, stem_end, shoulder, elbow)
	var lower := Geometry3D.get_closest_points_between_segments(stem_base, stem_end, elbow, wrist)
	# These radii approximate the solid Blender shaft and the tapered sleeve.
	var shaft_radius := .026
	var upper_sleeve_radius := .075
	var forearm_ratio := elbow.distance_to(lower[1]) / elbow.distance_to(wrist)
	var lower_sleeve_radius := lerpf(.063, .044, smoothstep(.66, 1.0, forearm_ratio))
	var upper_gap := upper[0].distance_to(upper[1]) - shaft_radius - upper_sleeve_radius
	var lower_gap := lower[0].distance_to(lower[1]) - shaft_radius - lower_sleeve_radius
	return minf(upper_gap, lower_gap)
