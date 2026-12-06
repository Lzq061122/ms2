# Render harness for the cockpit prototype (V2-COCKPIT-001 / MiniMax M4).
# Loads a GLB plus its layout JSON, renders a fixed set of views and writes PNGs.
#
#   godot --path . -- --mode=views --glb=<path> --layout=<path> --out=<dir> [--res=1920x1080]
#
# Views: driver (real eye point + fixed FOV), side, top, front, three-quarter.
# The driver camera is the only one that uses the layout eye point; the rest are
# orthographic and frame the cabin from outside with the shell hidden.
extends Node3D

var args := {}
var glb_path := ""
var layout_path := ""
var out_dir := ""
var res := Vector2i(1920, 1080)
var frames_wait := 6
var views: Array = []
var view_index := 0
var frame_counter := 0
var root: Node3D
var shell_nodes: Array = []
var wall_nodes: Array = []
var pano_nodes: Array = []          # [{node, az}] surround screens, cut like the walls
var nodrv_nodes: Array = []
var proxy_nodes: Array = []
var cam: Camera3D
var env: WorldEnvironment
var sun: DirectionalLight3D
var layout: Dictionary = {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	glb_path = args.get("glb", "")
	layout_path = args.get("layout", "")
	out_dir = args.get("out", "user://")
	if args.has("res"):
		var parts: PackedStringArray = args["res"].split("x")
		res = Vector2i(int(parts[0]), int(parts[1]))
	DirAccess.make_dir_recursive_absolute(out_dir)

	var f := FileAccess.open(layout_path, FileAccess.READ)
	layout = JSON.parse_string(f.get_as_text())
	f.close()

	_build_environment()
	root = Node3D.new()
	add_child(root)
	# Loaded at runtime with GLTFDocument so the harness takes any absolute path
	# and needs no editor import step.
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(glb_path, state)
	if err != OK:
		push_error("GLTF load failed: %s (%d)" % [glb_path, err])
		get_tree().quit(1)
		return
	var inst: Node3D = doc.generate_scene(state)
	root.add_child(inst)
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if nm.begins_with("Shell_Wall_"):
			wall_nodes.append(n)
		elif nm.begins_with("Shell_"):
			shell_nodes.append(n)
		if nm.contains("_NODRV"):
			nodrv_nodes.append(n)
		if nm.begins_with("Proxy_"):
			proxy_nodes.append(n)
		if nm.begins_with("Pano_") and nm.ends_with("_Screen"):
			var tag := nm.trim_prefix("Pano_").trim_suffix("_Screen")
			var paz := 0.0
			if tag != "F":
				paz = float(tag.substr(1)) * (-1.0 if tag.begins_with("L") else 1.0)
			pano_nodes.append({"node": n, "az": paz})

	cam = Camera3D.new()
	add_child(cam)
	cam.current = true

	views = [
		{"name": "driver", "persp": true},
		{"name": "side", "persp": false, "dir": Vector3(1, 0, 0), "size": 2.6, "cut": true},
		{"name": "top", "persp": false, "dir": Vector3(0, 1, 0), "size": 2.6, "cut": true, "hide_ceiling": true},
		{"name": "front", "persp": false, "dir": Vector3(0, 0, -1), "size": 2.4, "cut": true},
		{"name": "threequarter", "persp": false, "dir": Vector3(0.75, 0.45, -0.8), "size": 2.9, "cut": true},
		# Mechanism close-ups, shot from inside the cabin in Blender coordinates
		# (x right, y forward, z up). The pilot proxy is hidden so the arm, the
		# ball and the pedal linkage are not covered by a hand or a shin.
		{"name": "raker", "look": true, "from": [0.55, 0.10, 1.25], "at": [0.31, 0.14, 0.80],
			"fov": 50.0, "cut": true, "hide_proxy": true},
		{"name": "pedal", "look": true, "from": [0.0, 0.50, 0.56], "at": [0.0, 0.73, 0.15],
			"fov": 48.0, "cut": true, "hide_proxy": true},
	]
	if args.has("only"):
		var only: PackedStringArray = args["only"].split(",")
		views = views.filter(func(v): return only.has(v["name"]))
	_apply_view(views[0])


func _build_environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.09, 0.095, 0.105)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.74, 0.78)
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = false
	add_child(sun)


func _apply_view(v: Dictionary) -> void:
	var persp: bool = v.get("persp", false) or v.get("look", false)
	var cut: bool = v.get("cut", false)
	var d: Vector3 = v.get("dir", Vector3.ZERO)
	var from := Vector3.ZERO
	var at := Vector3.ZERO
	if v.get("look", false):
		var fb: Array = v["from"]
		var ab: Array = v["at"]
		from = Vector3(fb[0], fb[2], -fb[1])
		at = Vector3(ab[0], ab[2], -ab[1])
		d = from - at
	for n in nodrv_nodes:
		(n as Node3D).visible = not persp
	for n in proxy_nodes:
		(n as Node3D).visible = not v.get("hide_proxy", false)
	# Section views: hide every wall whose outward normal faces the camera, so the
	# cabin is opened toward the viewer instead of being stripped bare.
	for n in wall_nodes:
		var nm := String(n.name)
		var az_str := nm.trim_prefix("Shell_Wall_Az").replace("N", "-")
		var az := deg_to_rad(float(az_str))
		# Blender azimuth 0 = +Y = Godot -Z; +az turns toward +X.
		var outward := Vector3(sin(az), 0.0, -cos(az))
		var facing := outward.dot(d.normalized()) > 0.12
		(n as Node3D).visible = not (cut and facing)
	# The surround screens are cut with the walls they sit in, otherwise a section
	# view from the front only shows the back of the display ring.
	for pn: Dictionary in pano_nodes:
		var paz: float = pn["az"]
		var pout := Vector3(sin(deg_to_rad(paz)), 0.0, -cos(deg_to_rad(paz)))
		(pn["node"] as Node3D).visible = not (cut and pout.dot(d.normalized()) > 0.12)
	for n in shell_nodes:
		var nm := String(n.name)
		var hide := false
		if not persp and nm == "Shell_Ceiling":
			hide = true
		if v.get("hide_ceiling", false) and (nm == "Shell_Ceiling" or nm == "Shell_Overhead"):
			hide = true
		if not persp and nm == "Shell_Overhead":
			hide = true
		(n as Node3D).visible = not hide
	if persp:
		# Blender (x, y, z) -> Godot (x, z, -y)
		var eye_b: Array = layout["eye"]
		var eye := Vector3(eye_b[0], eye_b[2], -eye_b[1])
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = float(layout["camera"]["fov_vertical_deg"])
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.near = 0.02
		cam.far = 60.0
		var pitch := deg_to_rad(float(layout["camera"]["pitch_down_deg"]))
		cam.global_transform = Transform3D(Basis.IDENTITY, eye) * Transform3D(Basis(Vector3.RIGHT, -pitch), Vector3.ZERO)
		if v.get("look", false):
			cam.fov = v.get("fov", 45.0)
			cam.look_at_from_position(from, at, Vector3.UP)
	else:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		var size: float = v["size"]
		cam.size = size
		cam.near = 0.01
		cam.far = 40.0
		var centre := Vector3(0.0, 0.95, 0.15)
		var up := Vector3.UP
		if absf(d.normalized().dot(Vector3.UP)) > 0.95:
			up = Vector3(0, 0, -1)
		cam.look_at_from_position(centre + d.normalized() * 12.0, centre, up)


func _process(_delta: float) -> void:
	frame_counter += 1
	if frame_counter < frames_wait:
		return
	frame_counter = 0
	var v: Dictionary = views[view_index]
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join("%s.png" % v["name"])
	img.save_png(path)
	print("VIEW_SAVED ", path, " ", img.get_width(), "x", img.get_height())
	view_index += 1
	if view_index >= views.size():
		get_tree().quit()
		return
	_apply_view(views[view_index])
