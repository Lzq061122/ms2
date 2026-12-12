extends "res://range.gd"

var moving := AnimatableBody3D.new()
var moving_lamp: MeshInstance3D
var moving_flash := 0.0
var beacons := {}

func _ready() -> void:
	super()
	target.name = "SILT-2"
	# Keep the training disk within the initial aim cone and clear of the straight launch lane.
	target.position = Vector3(9,2,-118)
	target.set_meta("track_id", "SILT-2")
	moving.name = "KITE-7"
	moving.sync_to_physics = false
	moving.collision_layer = 2
	moving.collision_mask = 0
	moving.position = Vector3(24,6,-165)
	moving.set_meta("track_id","KITE-7")
	add_child(moving)
	var shape := BoxShape3D.new()
	shape.size = Vector3(7.8, 5.8, 1.75)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	moving.add_child(collider)
	box(moving, "Body", Vector3.ZERO, shape.size, recess)
	box(moving, "ShieldPlate", Vector3(0,0,0.90), Vector3(7.45,5.45,0.25), face)
	box(moving, "Center", Vector3(0,0,1.07), Vector3(5.8,4.2,0.20), recess)
	moving_lamp = cylinder(moving,"Beacon",Vector3(0,0,1.21),1.03,0.18,hot)
	for side: float in [-1.0,1.0]:
		box(moving,"FlightVane",Vector3(side*4.65,0,-0.29),Vector3(1.7,1.1,0.65),amber)
		box(moving,"Stripe",Vector3(side*2.67,0,1.19),Vector3(0.26,3.15,0.13),lamp)
	beacons = {"SILT-2":target,"KITE-7":moving}
	# The large rail, post, and crossbeam silhouettes also block a training pulse.
	for rail in find_children("*","MeshInstance3D", true, false):
		if not (String(rail.name).begins_with("Rail") or String(rail.name).begins_with("Mast") or String(rail.name).begins_with("ServiceBeam")):
			continue
		if not rail.mesh is BoxMesh:
			continue
		var obstacle := StaticBody3D.new()
		obstacle.collision_layer = 1
		obstacle.collision_mask = 0
		rail.add_child(obstacle)
		var collision := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = rail.mesh.size
		collision.shape = box_shape
		obstacle.add_child(collision)
	for source in find_children("*", "DirectionalLight3D", true, false):
		source.light_cull_mask = 3

func advance(time: float, delta: float) -> void:
	moving.position = Vector3(24.0 + 13.0 * sin(time * 0.39), 6.0 + 3.0 * sin(time * 0.61), -165.0)
	moving_flash = maxf(0, moving_flash - delta)
	moving_lamp.material_override = lamp if moving_flash > 0 else hot

func flash(id: String) -> void:
	if id == "SILT-2":
		impact()
	elif id == "KITE-7":
		moving_flash = 0.35

# Sparse, collidable pairs at 1 km intervals. Colour and height mark every tenth.
func make_speed_lane() -> void:
	# Leave room for the 21 m hull and a small departure angle below the rails.
	# The attached collision shapes move with the service beams.
	for part in find_children("*","MeshInstance3D",true,false):
		if String(part.name).begins_with("ServiceBeam") or String(part.name).begins_with("Locator"):
			part.position.y -= 14.0
	for side in [-1,1]:
		for km in range(1,481):
			var size := Vector3(3, 58 if km % 10 == 0 else 24, 5)
			var post := StaticBody3D.new()
			post.position = Vector3(side * 72, -6, -km * 1000)
			add_child(post)
			box(post,"RangeMark",Vector3.ZERO,size,amber if km % 10 == 0 else lamp)
			var shape := BoxShape3D.new()
			shape.size = size
			var collider := CollisionShape3D.new()
			collider.shape = shape
			post.add_child(collider)
