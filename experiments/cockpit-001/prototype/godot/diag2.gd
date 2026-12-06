# Diagnostic: what does the driver camera actually see at given pixels?
# Loads the same GLB the prototype uses and reports, for each requested pixel,
# the nearest mesh surfaces along the ray (name + distance + world point).
extends Node3D

var args := {}
var cam: Camera3D
var layout: Dictionary = {}
var cockpit: Node3D
var n := 0
var rays: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var f := FileAccess.open(args["layout"], FileAccess.READ)
	layout = JSON.parse_string(f.get_as_text())
	f.close()

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(args["glb"], state)
	cockpit = doc.generate_scene(state)
	add_child(cockpit)
	for m in cockpit.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).contains("_NODRV"):
			(m as Node3D).visible = false

	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = float(layout["camera"]["fov_vertical_deg"])
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.02
	var eye_b: Array = layout["eye"]
	var eye := Vector3(eye_b[0], eye_b[2], -eye_b[1])
	var pitch := deg_to_rad(float(layout["camera"]["pitch_down_deg"]))
	cam.global_transform = Transform3D(Basis.IDENTITY, eye) * Transform3D(Basis(Vector3.RIGHT, -pitch), Vector3.ZERO)

	var raw: String = args.get("px", "960,700")
	for item in raw.split(";"):
		var xy := item.split(",")
		rays.append(Vector2(float(xy[0]), float(xy[1])))


func _process(_d: float) -> void:
	n += 1
	if n < 4:
		return
	var vp_size := get_viewport().get_visible_rect().size
	print("VIEWPORT ", vp_size)
	for p: Vector2 in rays:
		var from := cam.project_ray_origin(p)
		var dir := cam.project_ray_normal(p)
		var hits: Array = []
		for m in cockpit.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if not mi.visible:
				continue
			var mesh := mi.mesh
			if mesh == null:
				continue
			var xf := mi.global_transform
			var faces := mesh.get_faces()
			var best := 1e9
			for i in range(0, faces.size(), 3):
				var a := xf * faces[i]
				var b := xf * faces[i + 1]
				var c := xf * faces[i + 2]
				var hit = Geometry3D.ray_intersects_triangle(from, dir, a, b, c)
				if hit != null:
					var d := from.distance_to(hit)
					if d < best:
						best = d
			if best < 1e8:
				hits.append({"name": String(mi.name), "d": best})
		hits.sort_custom(func(x, y): return x["d"] < y["d"])
		var line := "PX %s:" % p
		for i in min(4, hits.size()):
			line += "  %s @%.3f" % [hits[i]["name"], hits[i]["d"]]
		print(line)
	if args.has("shot"):
		var img := get_viewport().get_texture().get_image()
		img.save_png(args["shot"])
		print("SAVED ", args["shot"])
	get_tree().quit()
