extends "res://integration/sim/thruster_allocation.gd"
## Combine measured, balanced force mixtures. Each entry is the force of one real outlet.
var healthy: Array = []
var damaged: Array = []

func load_profile(data: Dictionary) -> void:
	center = vector(data.center)
	healthy = read_mixtures(data.healthy)
	damaged = read_mixtures(data.damaged)

func read_mixtures(rows: Array) -> Array:
	var result := []
	for row in rows:
		var pair := []
		for entry in row:
			var vectors: Array[Vector3] = []
			for value in entry.mix:
				vectors.append(vector(value))
			pair.append({"max": float(entry.max), "mix": vectors})
		result.append(pair)
	return result

func configure(_engines: Array, _center: Vector3) -> void:
	pass

func allocate(engines: Array, force: Vector3, moment: Vector3) -> Vector2:
	var table := healthy if engines[0].health > .99 else damaged
	var demands := [force.x, force.y, force.z, moment.x, moment.y, moment.z]
	var mixed: Array[Vector3] = []
	mixed.resize(engines.size())
	mixed.fill(Vector3.ZERO)
	for axis in demands.size():
		var request: float = demands[axis]
		var mixture: Dictionary = table[axis][0 if request < 0.0 else 1]
		var ratio: float = absf(request) / mixture.max
		for i in engines.size():
			mixed[i] += Vector3(mixture.mix[i]) * ratio
	var fraction := 1.0
	for i in engines.size():
		var outlet: Dictionary = engines[i]
		var amount := mixed[i].length()
		var capacity: float = outlet.rated * outlet.health
		if amount > capacity:
			fraction = minf(fraction, capacity / amount)
	for i in engines.size():
		var outlet: Dictionary = engines[i]
		var magnitude := mixed[i].length()
		outlet.force = mixed[i] / magnitude if magnitude > .0001 else outlet.rest_force
		outlet.power = magnitude * fraction / float(outlet.rated)
		outlet.unit_moment = (Vector3(outlet.mount) - center).cross(Vector3(outlet.force))
	return Vector2(fraction, fraction)

static func vector(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])
