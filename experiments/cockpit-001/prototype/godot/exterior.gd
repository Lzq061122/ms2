# Exterior proxy scene (V2-COCKPIT-001 / MiniMax M4).
# PROXY ONLY. This is not the real exterior, not a real flight model and not a
# real all-range monitor system. It exists so the surround facets show a moving
# outside picture with the machine's own hands and weapon in frame, which is what
# the dispatch asks the external view to reserve.
#
# The scene origin is the mobile suit head camera. +X right, +Y up, -Z forward.

extends Node3D

const Gfx := preload("res://gfx.gd")

var sim: RefCounted
var body_parts := {}       # part id -> Node3D, so damage can be shown on the proxy
var targets: Array = []
var star_mm: MultiMesh


func build(p_sim: RefCounted) -> void:
	sim = p_sim
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.008, 0.010, 0.018)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.50, 0.60)
	e.ambient_light_energy = 0.22
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, 46, 0)
	sun.light_energy = 1.1
	add_child(sun)

	_build_stars()
	_build_planet()
	_build_proxy_body()
	_build_targets()


func _mat(c: Color, rough: float = 0.6, metal: float = 0.1, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	(parent if parent != null else self).add_child(mi)
	return mi


func _limb(p0: Vector3, p1: Vector3, thick: float, mat: Material, parent: Node3D) -> void:
	var d := p1 - p0
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(thick, thick, d.length())
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = (p0 + p1) * 0.5
	mi.look_at_from_position((p0 + p1) * 0.5, p1, Vector3.UP)


func _build_stars() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	mm.mesh = q
	var n := 520
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 93093
	for i in n:
		var az := rng.randf_range(-PI, PI)
		var el := rng.randf_range(-0.5, 1.2)
		var d := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
		var s := rng.randf_range(1.4, 4.6)
		var b := Basis.IDENTITY.scaled(Vector3(s, s, s))
		mm.set_instance_transform(i, Transform3D(b, d * 900.0))
	star_mm = mm
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat(Color(0.85, 0.90, 1.0), 1.0, 0.0, 1.2)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_planet() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1400.0
	sm.height = 2800.0
	sm.radial_segments = 64
	sm.rings = 32
	mi.mesh = sm
	mi.position = Vector3(-900.0, -1750.0, 2600.0)
	var m := _mat(Color(0.10, 0.22, 0.34), 0.9, 0.0, 0.25)
	mi.material_override = m
	add_child(mi)
	# atmosphere rim
	var mi2 := MeshInstance3D.new()
	var sm2 := SphereMesh.new()
	sm2.radius = 1418.0
	sm2.height = 2836.0
	sm2.radial_segments = 64
	sm2.rings = 32
	mi2.mesh = sm2
	mi2.position = mi.position
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(0.30, 0.62, 0.85, 0.18)
	m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m2.emission_enabled = true
	m2.emission = Color(0.30, 0.62, 0.85)
	m2.emission_energy_multiplier = 0.6
	mi2.material_override = m2
	add_child(mi2)


func _build_proxy_body() -> void:
	# Clearly a stand-in: flat mid-grey blocks, labelled in the HUD as a proxy.
	var white := _mat(Color(0.34, 0.35, 0.37), 0.6, 0.15)
	var dark := _mat(Color(0.10, 0.11, 0.12), 0.5, 0.3)
	var accent := _mat(Color(0.36, 0.10, 0.09), 0.5, 0.2)
	var metal := _mat(Color(0.22, 0.23, 0.25), 0.35, 0.8)

	var torso := Node3D.new()
	torso.name = "TORSO"
	add_child(torso)
	_box(Vector3(5.2, 5.0, 3.6), Vector3(0, -5.0, 0.6), white, torso)
	_box(Vector3(3.0, 1.6, 1.2), Vector3(0, -2.6, 1.6), accent, torso)
	body_parts["TORSO"] = torso

	var arm_r := Node3D.new()
	arm_r.name = "ARM_R"
	add_child(arm_r)
	_box(Vector3(1.5, 1.5, 1.7), Vector3(2.7, -2.3, 1.2), white, arm_r)
	_limb(Vector3(2.9, -2.4, 1.8), Vector3(3.1, -1.9, 3.4), 1.15, white, arm_r)
	_limb(Vector3(3.1, -1.9, 3.4), Vector3(2.5, -0.75, 5.7), 1.0, white, arm_r)
	_box(Vector3(0.95, 0.95, 1.25), Vector3(2.5, -0.70, 5.8), dark, arm_r)
	# beam rifle, held high enough to sit inside the forward facet
	_limb(Vector3(2.6, -0.55, 5.0), Vector3(1.95, -0.10, 11.6), 0.62, metal, arm_r)
	_box(Vector3(0.45, 0.75, 1.5), Vector3(2.55, -0.45, 5.4), dark, arm_r)
	_box(Vector3(0.30, 0.30, 0.9), Vector3(1.90, 0.18, 11.9), accent, arm_r)
	body_parts["ARM_R"] = arm_r

	var arm_l := Node3D.new()
	arm_l.name = "ARM_L"
	add_child(arm_l)
	_box(Vector3(1.5, 1.5, 1.7), Vector3(-2.7, -2.3, 1.2), white, arm_l)
	_limb(Vector3(-2.9, -2.4, 1.8), Vector3(-3.1, -1.9, 3.4), 1.15, white, arm_l)
	_limb(Vector3(-3.1, -1.9, 3.4), Vector3(-2.6, -0.9, 5.4), 1.0, white, arm_l)
	_box(Vector3(0.95, 0.95, 1.25), Vector3(-2.6, -0.85, 5.5), dark, arm_l)
	body_parts["ARM_L"] = arm_l

	var shield := Node3D.new()
	shield.name = "SHIELD"
	add_child(shield)
	_box(Vector3(0.45, 3.4, 2.5), Vector3(-3.35, -1.35, 4.9), white, shield, Vector3(0, 12, 0))
	_box(Vector3(0.30, 0.9, 0.5), Vector3(-3.30, -0.55, 5.9), accent, shield, Vector3(0, 12, 0))
	body_parts["SHIELD"] = shield

	var pack := Node3D.new()
	pack.name = "BACKPACK"
	add_child(pack)
	_box(Vector3(3.2, 3.0, 2.4), Vector3(0, -3.2, -2.2), dark, pack)
	for i in 6:
		var t := i / 5.0
		_limb(Vector3(0.9 + t * 0.5, -1.6, -1.6), Vector3(2.2 + t * 1.6, 0.9 + t * 1.5, -2.0), 0.34, white, pack)
	body_parts["BACKPACK"] = pack

	for part in ["LEG_R", "LEG_L"]:
		var leg := Node3D.new()
		leg.name = part
		add_child(leg)
		var sx := 1.0 if part == "LEG_R" else -1.0
		_box(Vector3(1.6, 5.5, 1.9), Vector3(sx * 1.5, -9.5, 1.2), white, leg)
		body_parts[part] = leg

	var head := Node3D.new()
	head.name = "HEAD"
	add_child(head)
	_box(Vector3(0.5, 0.5, 0.6), Vector3(0, 0.9, -0.6), white, head)
	body_parts["HEAD"] = head


func _build_targets() -> void:
	var mat := _mat(Color(0.70, 0.48, 0.20), 0.6, 0.2, 0.55)
	for t in sim.targets:
		var d := Vector3(sin(deg_to_rad(t["az"])) * cos(deg_to_rad(t["el"])),
			sin(deg_to_rad(t["el"])),
			-cos(deg_to_rad(t["az"])) * cos(deg_to_rad(t["el"])))
		var node := Node3D.new()
		node.name = t["id"]
		add_child(node)
		node.position = d * t["range"]
		var s := 9.0 if t["cls"] != "SHIP" else 40.0
		_box(Vector3(s, s * 1.2, s), Vector3.ZERO, mat, node)
		targets.append(node)


func set_damage(part: String, health: float) -> void:
	if not body_parts.has(part):
		return
	var n: Node3D = body_parts[part]
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var base: Material = mi.material_override
		var m := StandardMaterial3D.new()
		if base is StandardMaterial3D:
			m = (base as StandardMaterial3D).duplicate()
		var k := clampf(health / 100.0, 0.0, 1.0)
		m.albedo_color = m.albedo_color.lerp(Color(0.10, 0.09, 0.09), 1.0 - k)
		if health <= 0.5:
			m.emission_enabled = true
			m.emission = Color(0.9, 0.25, 0.1)
			m.emission_energy_multiplier = 0.35
		mi.material_override = m
