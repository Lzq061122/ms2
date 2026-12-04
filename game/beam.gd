extends Node3D

var rays: Array[MeshInstance3D] = []
var components: Array[StandardMaterial3D] = []
var flare: OmniLight3D
var start := Vector3.ZERO
var end := Vector3.ZERO
var age := 2.0
var spark := GPUParticles3D.new()

func _ready() -> void:
	for color: Color in [Color("#f5fbff"), Color("#61cbee"), Color("#ce91ff")]:
		var node := MeshInstance3D.new()
		node.mesh = CylinderMesh.new()
		node.mesh.radial_segments = 10
		node.mesh.height = 1.0
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.albedo_color = color
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.7
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		rays.append(node)
		components.append(material)
	flare = OmniLight3D.new()
	flare.omni_range = 20.0
	flare.light_color = Color("#93d5ff")
	add_child(flare)
	spark.one_shot = true
	spark.emitting = false
	spark.amount = 30
	spark.lifetime = 0.48
	spark.explosiveness = 1.0
	var particles := ParticleProcessMaterial.new()
	particles.direction = Vector3(0, 0, 1)
	particles.spread = 72.0
	particles.initial_velocity_min = 2.2
	particles.initial_velocity_max = 20.5
	particles.gravity = Vector3.ZERO
	particles.scale_min = 0.38
	particles.scale_max = 1.45
	spark.process_material = particles
	var spark_shape := SphereMesh.new()
	spark_shape.radius = 0.11
	spark_shape.height = 0.22
	spark_shape.radial_segments = 6
	spark_shape.rings = 3
	spark_shape.material = components[0].duplicate()
	spark.draw_pass_1 = spark_shape
	add_child(spark)

func fire(from: Vector3, to: Vector3, hit: bool) -> void:
	start = from
	end = to
	age = 0.0
	var forward := (to - from).normalized()
	var x := Vector3.UP.cross(forward).normalized()
	if x.length_squared() < 0.001:
		x = Vector3.RIGHT
	var z := x.cross(forward).normalized()
	for node: MeshInstance3D in rays:
		node.global_transform = Transform3D(Basis(x, forward, z), (from + to) * 0.5)
	flare.global_position = from
	if hit:
		spark.global_position = to
		spark.restart()
		spark.emitting = true

func _process(delta: float) -> void:
	age += delta
	var visible_fraction := clampf(age * 54.0, 0.0, 1.0)
	var opacity := clampf(1.0 - age / 0.31, 0.0, 1.0)
	if visible_fraction <= 0.0:
		return
	var distance := start.distance_to(end) * visible_fraction
	for i in range(rays.size()):
		var width := [0.09, 0.24, 0.59][i] as float
		var color := components[i].albedo_color
		color.a = opacity * ([1.0, 0.51, 0.19][i] as float)
		components[i].albedo_color = color
		rays[i].visible = opacity > 0.0
		rays[i].global_position = start.lerp(end, visible_fraction * 0.5)
		rays[i].scale = Vector3(width * (1.0 + age * 2.0), maxf(0.001, distance), width * (1.0 + age * 2.0))
	flare.visible = age < 0.16
	flare.light_energy = opacity * 2.75
