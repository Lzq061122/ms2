extends RefCounted
## Original FT-01 geometry and engineering values for the orbital trainer.

const MODEL = preload("res://content/mech.glb")
const MUZZLE = Vector3(0, 0.07, -3.835)
const PRIMARY_GRIP = Vector3(0.60, 0.93, 0.035)
const SUPPORT_GRIP = Vector3(-0.84, -0.68, -0.24)
const PRIMARY_PALM = Vector3(-0.39, 0.60, -0.56)
const SUPPORT_PALM = Vector3(0.39, 0.60, -0.56)
const CROWN_OFFSET = Vector3(0, 6.65, -1.08)
const CROWN_PITCH = -12.0
const MASS = 14500.0
const INERTIA = Vector3(180000, 140000, 170000)
const CENTER_OF_MASS = Vector3(0, 1.65, 0)
const COLLISION_HEIGHT = 12.8
const COLLISION_RADIUS = 2.1

# Order is significant: the first outlet is the port engine monitored by the fault display.
static func flight_jets() -> Array[Dictionary]:
	var jets: Array[Dictionary] = []
	for side: float in [-1.0, 1.0]:
		var suffix := "P" if side < 0.0 else "S"
		jets.append(jet("MAIN-" + suffix, Vector3(side * 1.73, 1.95, 3.25), Vector3.FORWARD, 255000, 0.61, 8.0, true))
		jets.append(jet("RETRO-" + suffix, Vector3(side * 1.91, 1.46, -1.58), Vector3.BACK, 220000, 0.34, 5.4, true))
		for sign_axis: float in [-1.0, 1.0]:
			var side_id := "L" if sign_axis < 0.0 else "R"
			jets.append(jet("SIDE-" + suffix + side_id, Vector3(-sign_axis * 2.27, 1.65 + side * 2.05, 0), Vector3.RIGHT * sign_axis, 150000, 0.31, 4.5, false))
			var lift_id := "D" if sign_axis < 0.0 else "U"
			jets.append(jet("LIFT-" + suffix + lift_id, Vector3(0, 1.65 - sign_axis * 1.48, side * 1.85), Vector3.UP * sign_axis, 155000, 0.31, 4.8, false))
	return jets

static func jet(id: String, point: Vector3, axis: Vector3, rated: float, opening: float, length: float, backpack: bool) -> Dictionary:
	return {
		"id": id, "point": point, "axis": axis, "rated": rated,
		"opening": opening, "length": length, "backpack": backpack,
	}
