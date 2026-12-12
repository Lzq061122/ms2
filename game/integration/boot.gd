extends Node

func _ready() -> void:
	if FileAccess.file_exists("res://private_rx93/sortie.json"):
		ResourceLoader.load_threaded_request("res://private_rx93/deck.glb","PackedScene",true)
	var scene := "res://integration/training.tscn"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--prototype="):
			scene = "res://main.tscn"
	get_tree().change_scene_to_file.call_deferred(scene)
