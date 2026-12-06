# Diagnostic: print viewport/camera facts and unproject known layout points.
extends Node3D
var args := {}
var cam: Camera3D
var layout: Dictionary = {}
var n := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var f := FileAccess.open(args["layout"], FileAccess.READ)
	layout = JSON.parse_string(f.get_as_text())
	f.close()
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = float(layout["camera"]["fov_vertical_deg"])
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.02
	var eye_b: Array = layout["eye"]
	var eye := Vector3(eye_b[0], eye_b[2], -eye_b[1])
	var pitch := deg_to_rad(float(layout["camera"]["pitch_down_deg"]))
	cam.global_transform = Transform3D(Basis.IDENTITY, eye) * Transform3D(Basis(Vector3.RIGHT, -pitch), Vector3.ZERO)

func _b2g(p: Array) -> Vector3:
	return Vector3(p[0], p[2], -p[1])

func _process(_d: float) -> void:
	n += 1
	if n < 5:
		return
	print("VIEWPORT ", get_viewport().get_visible_rect().size, " tex=", get_viewport().get_texture().get_size())
	print("CAM fov=", cam.fov, " keep_aspect=", cam.keep_aspect)
	print("CAM basis=", cam.global_transform.basis)
	for key in ["center", "right", "left"]:
		var m: Dictionary = layout["mfd"][key]
		var c := _b2g(m["center"])
		print("MFD ", key, " center=", c, " screen=", cam.unproject_position(c), " behind=", cam.is_position_behind(c))
	var f0: Dictionary = layout["pano_facets"]["live"][0]
	print("PANO bottom_left=", cam.unproject_position(_b2g(f0["corners"][0])), " top_right=", cam.unproject_position(_b2g(f0["corners"][2])))
	print("BALL r=", cam.unproject_position(_b2g(layout["ball"]["right"])))
	get_tree().quit()
