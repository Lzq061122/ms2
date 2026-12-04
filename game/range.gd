extends Node3D

var target: StaticBody3D
var target_light: OmniLight3D
var target_face: MeshInstance3D
var target_energy := 0.0
var enamel := make_material(Color("#2c4751"), 0.53, 0.38)
var face := make_material(Color("#506d74"), 0.70, 0.39)
var recess := make_material(Color("#102029"), 0.48, 0.41)
var amber := make_material(Color("#efad61"), 0.42, 0.50)
var lamp := make_material(Color("#68c8da"), 0.22, 0.43, 1.45)
var hot := make_material(Color("#ffd288"), 0.35, 0.35, 2.0)

func _ready() -> void:
	make_world()
	make_gates()
	make_target()
	make_belt()

static func make_material(color: Color, metallic: float, roughness: float, emission := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material

func make_world() -> void:
	var room := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://orbit.gdshader")
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a7c4d5")
	env.ambient_light_energy = 0.60
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.47
	env.glow_bloom = 0.06
	room.environment = env
	add_child(room)
	sun(Vector3(-35, -38, -18), Color("#fff0d9"), 2.0, true)
	sun(Vector3(43, 148, 25), Color("#88cfee"), 1.30, false)
	sun(Vector3(62, 32, 1), Color("#e2ba90"), 0.8, false)

func sun(angles: Vector3, color: Color, energy: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	light.light_cull_mask = 1
	light.shadow_enabled = shadows
	light.directional_shadow_max_distance = 200.0
	add_child(light)

func box(part: Node3D, tag: String, place: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	var node := MeshInstance3D.new()
	node.name = tag
	node.mesh = shape
	node.material_override = material
	part.add_child(node)
	node.position = place
	return node

func cylinder(part: Node3D, tag: String, place: Vector3, radius: float, thickness: float, material: Material, sides := 20) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.height = thickness
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.radial_segments = sides
	var node := MeshInstance3D.new()
	node.name = tag
	node.mesh = shape
	node.material_override = material
	part.add_child(node)
	node.position = place
	node.rotation.x = PI / 2.0
	return node

func make_gates() -> void:
	for gate_index in range(16):
		var gate := Node3D.new()
		gate.position = Vector3(0, 0, 38.0 - gate_index * 40.0)
		add_child(gate)
		for side: float in [-1.0, 1.0]:
			var p := side * (23.0 + float(gate_index % 2) * 3.0)
			box(gate, "Rail", Vector3(p, -8.9, 0), Vector3(4.2, 2.9, 25.0), recess)
			box(gate, "Track", Vector3(p, -7.2, -2), Vector3(2.7, 0.8, 23.8), enamel)
			box(gate, "EdgeLamp", Vector3(p - side * 0.95, -6.74, 1), Vector3(0.16, 0.14, 19.0), lamp)
			box(gate, "Mast", Vector3(p + side * 1.0, -3.3, -8), Vector3(1.45, 7.1, 1.7), face).rotation.z = -side * 0.13
			box(gate, "MastLamp", Vector3(p + side * 1.4, 0.6, -8), Vector3(1.05, 0.75, 1.12), hot)
			for j in range(4):
				var stripe := box(gate, "Mark", Vector3(p - side * 1.03, -7.75, 7 - j * 2.2), Vector3(0.10, 1.2, 1.1), amber)
				stripe.rotation.x = -0.40
			if gate_index % 3 == 0:
				for j in range(3):
					box(gate, "PowerPack", Vector3(p + side * 4.0, -9.4 + j, -1), Vector3(4.4, 0.76, 12.5), enamel)
		if gate_index % 2 == 0:
			box(gate, "ServiceBeam", Vector3(0, -15.0, -12), Vector3(44, 2.2, 2.8), recess)
			for j in range(8):
				box(gate, "Locator", Vector3((j - 3.5) * 6, -13.85, -12), Vector3(0.40, 0.10, 2.0), lamp)

func make_target() -> void:
	target = StaticBody3D.new()
	target.name = "CalibrationTarget"
	target.collision_layer = 2
	target.collision_mask = 0
	add_child(target)
	target.position = Vector3(20.0, 5.5, -503.0)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 5.0
	shape.height = 1.4
	collision.shape = shape
	collision.rotation.x = PI / 2.0
	target.add_child(collision)
	cylinder(target, "Frame", Vector3.ZERO, 5.0, 1.45, recess, 12)
	cylinder(target, "Bezel", Vector3(0, 0, 0.85), 4.74, 0.65, face, 12)
	cylinder(target, "BlackRing", Vector3(0, 0, 1.24), 4.01, 0.20, recess, 32)
	cylinder(target, "Outline", Vector3(0, 0, 1.37), 3.33, 0.04, lamp, 32)
	cylinder(target, "Inset", Vector3(0, 0, 1.42), 3.13, 0.04, recess, 32)
	cylinder(target, "CrossX", Vector3(0, 0, 1.45), 1.13, 0.10, hot, 16)
	target_face = cylinder(target, "Signal", Vector3(0, 0, 1.54), 0.66, 0.15, lamp, 16)
	for side: float in [-1.0, 1.0]:
		box(target, "Receiver", Vector3(5.0 * side, 0.0, -0.4), Vector3(2.8, 1.0, 2.8), enamel)
		box(target, "ReceiverMark", Vector3(5.85 * side, 0.0, 0.99), Vector3(1.2, 0.35, 0.1), hot)
	target_light = OmniLight3D.new()
	target_light.position.z = 2.0
	target_light.light_color = Color("#ff9654")
	target_light.omni_range = 17.0
	target_light.visible = false
	target.add_child(target_light)

func impact() -> void:
	target_energy = 1.0

func _process(delta: float) -> void:
	target_energy = maxf(0.0, target_energy - delta * 4.1)
	target_light.visible = target_energy > 0.0
	target_light.light_energy = target_energy * 5.0
	target_face.material_override = hot if target_energy > 0.12 else lamp

func make_belt() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 26501
	var rock_material := make_material(Color("#324252"), 0.18, 0.94)
	var source := SphereMesh.new()
	source.radial_segments = 6
	source.rings = 4
	var shape := MultiMesh.new()
	shape.transform_format = MultiMesh.TRANSFORM_3D
	shape.mesh = source
	shape.instance_count = 88
	for i in range(shape.instance_count):
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(side * random.randf_range(61.0, 420.0), random.randf_range(-140.0, 71.0), random.randf_range(-730.0, 150.0))
		var scale := random.randf_range(0.65, 6.7)
		var basis := Basis.from_euler(Vector3(random.randf(), random.randf(), random.randf()))
		basis = basis.scaled(Vector3(scale * 1.3, scale * 0.86, scale))
		shape.set_instance_transform(i, Transform3D(basis, p))
	var belt := MultiMeshInstance3D.new()
	belt.multimesh = shape
	belt.material_override = rock_material
	add_child(belt)
