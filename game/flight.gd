extends RigidBody3D

const DRIVE_LIMIT := Vector3(23.0, 19.0, 40.0)
const CRUISE_SPEED := Vector3(56.0, 42.0, 112.0)
const TURN_LIMIT := 0.92
const MAX_FORCE_SPEED := 168.0

var coupled := true
var braking := false
var thrust := Vector3.ZERO
var local_accel := Vector3.ZERO
var measured_accel := Vector3.ZERO
var last_velocity := Vector3.ZERO
var turn_load := 0.0

func _ready() -> void:
	gravity_scale = 0.0
	mass = 14500.0
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	collision_layer = 1
	collision_mask = 2
	var hull := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 2.2
	shape.height = 13.5
	hull.shape = shape
	add_child(hull)

func drive(delta: float, movement: Vector3, yaw: float, brake: bool) -> void:
	var local_velocity := global_basis.inverse() * linear_velocity
	measured_accel = global_basis.inverse() * ((linear_velocity - last_velocity) / delta)
	last_velocity = linear_velocity
	var desired_accel := movement * DRIVE_LIMIT
	braking = brake or (coupled and movement.length_squared() < 0.01 and local_velocity.length() > 3.0)
	if brake:
		desired_accel = -local_velocity * 3.2
	elif coupled:
		desired_accel = (movement * CRUISE_SPEED - local_velocity) * 1.58
	elif linear_velocity.length() >= MAX_FORCE_SPEED:
		var forward_accel := desired_accel.project(local_velocity)
		if forward_accel.dot(local_velocity) > 0.0:
			desired_accel -= forward_accel
	thrust = (desired_accel / DRIVE_LIMIT).limit_length()
	local_accel = thrust * DRIVE_LIMIT
	apply_central_force(global_basis * local_accel * mass)
	if absf(angular_velocity.y - yaw * TURN_LIMIT) > 0.0001:
		angular_velocity.y = move_toward(angular_velocity.y, yaw * TURN_LIMIT, delta * 2.9)
	turn_load = lerpf(turn_load, angular_velocity.y / TURN_LIMIT, 1.0 - exp(-delta * 9.0))
