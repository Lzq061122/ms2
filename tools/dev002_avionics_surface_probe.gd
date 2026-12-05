extends SceneTree

const SCREEN = preload("res://integration/avionics/screen_surface.gd")
var stage := Node3D.new()
var camera := Camera3D.new()
var surface := SCREEN.new()
var frames := 0

class Marks extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0,0,600,380), Color(.02,.08,.12))
		draw_rect(Rect2(0,0,300,190), Color(.2,.9,.4))

func _initialize() -> void:
	root.add_child(stage)
	stage.add_child(camera)
	camera.position.z = 1.3
	stage.add_child(surface)
	surface.rotation.y = .24
	surface.build(1,Vector2(.72,.4),Marks.new())

func _physics_process(_dt: float) -> bool:
	frames += 1
	if frames < 8:
		return false
	var uv := Vector2(.25,.28)
	var point: Vector3 = surface.world_at(uv)
	var screen := camera.unproject_position(point)
	var start := camera.project_ray_origin(screen)
	var q := PhysicsRayQueryParameters3D.create(start,start+camera.project_ray_normal(screen)*3,SCREEN.SCREEN_MASK)
	var hit := stage.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or surface.uv_at(hit.position).distance_to(uv) > .002:
		printerr("Projected touch did not return requested UV")
		quit(1)
		return false
	if DisplayServer.get_name() != "headless":
		var pixels := root.get_texture().get_image()
		var pixel := screen * Vector2(pixels.get_size()) / root.get_visible_rect().size
		var sample := pixels.get_pixelv(Vector2i(pixel))
		if sample.g < sample.r + .2:
			pixels.save_png(OS.get_environment("TEMP")+"/regz-av-surface.png")
			print("logical ",screen," pixel ",pixel," dim ",pixels.get_size()," visible ",root.get_visible_rect())
			printerr("Physical ray selected one quadrant but viewport rendered another: ",sample)
			quit(2)
			return false
	print("Projected aim, rendered screen quadrant and ray UV agree at ",screen," -> ",surface.uv_at(hit.position))
	quit(0)
	return false
