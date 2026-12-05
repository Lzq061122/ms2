extends RefCounted
# FT-01's three translation axes each have opposed nozzle pairs on two separate arms.
# First balance longitudinal force and yaw; its off-centre backpack also imposes pitch.
# The transverse and vertical pairs then balance roll and the remaining pitch.
var groups := []
var center := Vector3.ZERO
var requested := {}
var remaining_moment := Vector3.ZERO

func configure(engines: Array, center_of_mass: Vector3) -> void:
	center = center_of_mass
	var by_id := {}
	for jet in engines:
		by_id[jet.id] = jet
	groups = [
		[[by_id["MAIN-P"], by_id["RETRO-P"]], [by_id["MAIN-S"], by_id["RETRO-S"]]],
		[[by_id["SIDE-PL"], by_id["SIDE-PR"]], [by_id["SIDE-SL"], by_id["SIDE-SR"]]],
		[[by_id["LIFT-PD"], by_id["LIFT-PU"]], [by_id["LIFT-SD"], by_id["LIFT-SU"]]],
	]

func balance(groups_on_axis: Array, axis: int, spin_axis: int, wanted: float) -> bool:
	for first: Dictionary in groups_on_axis[0]:
		for second: Dictionary in groups_on_axis[1]:
			var d1: float = first.force[axis]
			var d2: float = second.force[axis]
			var m1: float = first.unit_moment[spin_axis]
			var m2: float = second.unit_moment[spin_axis]
			var determinant := d1 * m2 - d2 * m1
			if absf(determinant) < 0.0001:
				continue
			var moment := remaining_moment[spin_axis]
			var a := (wanted * m2 - d2 * moment) / determinant
			var b := (d1 * moment - wanted * m1) / determinant
			if a < -0.03 or b < -0.03 or a > first.capacity + 0.03 or b > second.capacity + 0.03:
				continue
			a = clampf(a, 0.0, first.capacity)
			b = clampf(b, 0.0, second.capacity)
			requested[first.id] = a
			requested[second.id] = b
			remaining_moment -= Vector3(first.unit_moment) * a + Vector3(second.unit_moment) * b
			return true
	return false

func feasible(force: Vector3, moment: Vector3) -> bool:
	requested.clear()
	remaining_moment = moment
	return (balance(groups[0], Vector3.AXIS_Z, Vector3.AXIS_Y, force.z)
		and balance(groups[1], Vector3.AXIS_X, Vector3.AXIS_Z, force.x)
		and balance(groups[2], Vector3.AXIS_Y, Vector3.AXIS_X, force.y))

func permitted_fraction(force: Vector3, moment: Vector3, trim: Vector3) -> float:
	if feasible(force, trim + moment):
		return 1.0
	var low := 0.0
	var high := 1.0
	for i in 12:
		var mid := (low + high) * 0.5
		if feasible(force * mid, trim + moment * mid):
			low = mid
		else:
			high = mid
	return low

func allocate(engines: Array, force: Vector3, moment: Vector3) -> Vector2:
	for jet in engines:
		jet.unit_moment = (Vector3(jet.mount) - center).cross(Vector3(jet.force))
		jet.capacity = float(jet.rated) * float(jet.health)
	var angular_fraction := permitted_fraction(Vector3.ZERO, moment, Vector3.ZERO)
	var trim := moment * angular_fraction
	var linear_fraction := permitted_fraction(force, Vector3.ZERO, trim)
	feasible(force * linear_fraction, trim)
	for jet in engines:
		jet.power = float(requested.get(jet.id, 0.0)) / float(jet.rated)
	return Vector2(linear_fraction, angular_fraction)
