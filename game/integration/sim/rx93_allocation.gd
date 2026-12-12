extends "res://integration/sim/thruster_allocation.gd"
## Combine measured, balanced force mixtures. Each entry is the force of one real outlet.
var trim: Array[Vector3] = []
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

## Preserve the old shared fraction as a floor for both demands. Spend the
## remaining outlet capacity first on attitude trim, then on translation.
func allocate(engines: Array, force: Vector3, moment: Vector3) -> Vector2:
	var table := healthy if engines[0].health > .99 else damaged
	var count := engines.size()
	var linear := mixture(table, [force.x, force.y, force.z, 0.0, 0.0, 0.0], count)
	var angular := mixture(table, [0.0, 0.0, 0.0, moment.x, moment.y, moment.z], count)
	var shared := 1.0
	for i in count:
		var amount := (linear[i] + angular[i]).length()
		var capacity := float(engines[i].rated) * float(engines[i].health)
		if amount > capacity:
			shared = minf(shared, capacity / amount)
	var angular_fraction := expand_fraction(engines, linear, shared, angular, shared)
	trim = angular.duplicate()
	for i in count:
		trim[i] *= angular_fraction
	var linear_fraction := expand_fraction(engines, angular, angular_fraction, linear, shared)
	for i in count:
		var outlet: Dictionary = engines[i]
		var vector := trim[i] + linear[i] * linear_fraction
		var magnitude := vector.length()
		outlet.force = vector/magnitude if magnitude > .0001 else outlet.rest_force
		outlet.power = magnitude/float(outlet.rated)
		outlet.unit_moment = (Vector3(outlet.mount)-center).cross(Vector3(outlet.force))
	return Vector2(linear_fraction,angular_fraction)

func mixture(table: Array, demands: Array, count: int) -> Array[Vector3]:
	var mixed: Array[Vector3] = []
	mixed.resize(count)
	mixed.fill(Vector3.ZERO)
	for axis in demands.size():
		var request: float = demands[axis]
		if is_zero_approx(request):
			continue
		var row: Dictionary = table[axis][0 if request < 0.0 else 1]
		var ratio: float = absf(request)/row.max
		for i in count:
			mixed[i] += Vector3(row.mix[i])*ratio
	return mixed

func expand_fraction(engines: Array, fixed: Array[Vector3], fixed_scale: float,
		demand: Array[Vector3], floor_scale: float) -> float:
	if fits(engines, fixed, fixed_scale, demand, 1.0):
		return 1.0
	# Each outlet's thrust magnitude is a convex constraint over this interval.
	var low := floor_scale
	var high := 1.0
	for _step in 14:
		var mid := (low + high) * 0.5
		if fits(engines, fixed, fixed_scale, demand, mid):
			low = mid
		else:
			high = mid
	return low

func fits(engines: Array, fixed: Array[Vector3], fixed_scale: float,
		demand: Array[Vector3], scale: float) -> bool:
	for i in engines.size():
		var capacity := float(engines[i].rated) * float(engines[i].health)
		if (fixed[i] * fixed_scale + demand[i] * scale).length() > capacity:
			return false
	return true

static func vector(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])

# The blend of single-axis solutions is conservative for mixed commands.
func balanced_limit(engines: Array, direction: Vector3, budget: float) -> float:
	var table := healthy if engines[0].health > .99 else damaged
	var mix := mixture(table, [direction.x,direction.y,direction.z,0,0,0],engines.size())
	var limit := budget
	for i in engines.size():
		var demand := mix[i].length()
		if demand > 1e-10:
			limit = minf(limit, engines[i].rated * engines[i].health / demand)
	return limit

## Maximum balanced force along a unit hull direction, retaining this step's attitude jets.
func remaining_force(engines: Array, direction: Vector3) -> float:
	var table := healthy if engines[0].health > .99 else damaged
	var unit := mixture(table, [direction.x,direction.y,direction.z,0,0,0],engines.size())
	var limit := INF
	for i in engines.size():
		var a := unit[i].length_squared()
		if a < 1e-16: continue
		var b := trim[i].dot(unit[i])
		var capacity: float = engines[i].rated * engines[i].health
		var c := trim[i].length_squared() - capacity * capacity
		limit = minf(limit,(-b + sqrt(maxf(0.0,b*b-a*c)))/a)
	return maxf(limit,0.0)

func braking_alpha(engines: Array, axis: Vector3, inertia: Vector3) -> float:
	var table := healthy if engines[0].health > .99 else damaged
	var unit_moment := -axis * inertia
	var utilization := 0.0
	for i in 3:
		var row: Dictionary = table[3+i][0 if unit_moment[i]<0 else 1]
		utilization += absf(unit_moment[i])/float(row.max)
	return 1.0/maxf(utilization,.001)
