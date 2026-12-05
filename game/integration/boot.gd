extends Node

func _ready() -> void:
	var scene := "res://integration/training.tscn"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--prototype="):
			scene = "res://main.tscn"
	get_tree().change_scene_to_file.call_deferred(scene)
