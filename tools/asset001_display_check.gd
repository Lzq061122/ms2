extends SceneTree
## Compare sampling on the normal FT-01 scene from an identical stationary cockpit.

var output := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	if output.is_empty() or not output.is_absolute_path():
		printerr("Pass an absolute --out= path")
		quit(1)
		return
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://integration/boot.tscn")
	await scene_changed
	await scene_changed
	var trainer = current_scene
	var monitor: SubViewport = trainer.optics.feed
	var original_monitor := monitor.size
	var original_window_msaa := root.msaa_3d
	var original_monitor_msaa := monitor.msaa_3d
	var original_panel: Vector2i = trainer.av.panels[0].viewport.size
	var original_cap := Engine.max_fps
	Engine.max_fps = 0
	trainer.sim.set_faults(true, true)
	var profiles := [
		{"name": "baseline", "monitor": original_monitor, "panel": original_panel,
			"window_msaa": original_window_msaa, "monitor_msaa": original_monitor_msaa},
		{"name": "more_pixels", "monitor": original_monitor * 3 / 2, "panel": original_panel * 3 / 2,
			"window_msaa": original_window_msaa, "monitor_msaa": original_monitor_msaa},
		{"name": "msaa4", "monitor": original_monitor, "panel": original_panel,
			"window_msaa": Viewport.MSAA_4X, "monitor_msaa": Viewport.MSAA_4X},
	]
	DirAccess.make_dir_recursive_absolute(output)
	var results := []
	for profile in profiles:
		monitor.size = profile.monitor
		root.msaa_3d = profile.window_msaa
		monitor.msaa_3d = profile.monitor_msaa
		for panel in trainer.av.panels:
			var surface: SubViewport = panel.viewport
			surface.size_2d_override = original_panel
			surface.size_2d_override_stretch = profile.panel != original_panel
			surface.size = profile.panel
		await create_timer(0.7).timeout
		var intervals: Array[float] = []
		var stamp := Time.get_ticks_usec()
		for i in 180:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			intervals.append((now - stamp) / 1000.0)
			stamp = now
		intervals.sort()
		var shot := root.get_texture().get_image()
		var file_name: String = profile.name + ".png"
		var success := shot.save_png(output.path_join(file_name)) == OK
		if not success:
			printerr("Could not write ", file_name)
			quit(1)
			return
		results.append({
			"profile": profile.name, "window_pixels": str(root.size),
			"png_pixels": str(shot.get_size()), "logical_canvas": str(root.get_visible_rect().size),
			"monitor_pixels": str(monitor.size), "panel_pixels": str(trainer.av.panels[0].viewport.size),
			"window_msaa": int(root.msaa_3d), "monitor_msaa": int(monitor.msaa_3d),
			"sample_count": intervals.size(), "median_ms": intervals[90], "p95_ms": intervals[170],
		})
	var report := FileAccess.open(output.path_join("sampling.json"), FileAccess.WRITE)
	if report == null:
		printerr("Could not write sampling.json")
		quit(1)
		return
	report.store_string(JSON.stringify({"original_frame_cap": original_cap, "device": RenderingServer.get_video_adapter_name(), "profiles": results}, "  "))
	report.close()
	quit()
