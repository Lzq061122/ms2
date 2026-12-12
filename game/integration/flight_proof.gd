extends Node
# Opt-in observer. Inputs come from the operating game client. The observer never drives it.
var folder := ""
var film := false
var events: FileAccess
var states: FileAccess
var timing: FileAccess
var mixer: AudioEffectRecord
var begin_us := 0
var last_us := 0
var next_state := 0.0
var next_frame := 0.0
var writers: Array[int] = []
var image_index := 0
var pending_shot := false
var done := false
var host
var pointer_probe := {}
var views := {}
var control_trace: FileAccess
var input_overlay: Label

func start(game) -> void:
	host=game
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): folder=arg.trim_prefix("--proof=")
		if arg=="--film":film=true
	if folder=="":return
	DirAccess.make_dir_recursive_absolute(folder)
	if "--multiview" in OS.get_cmdline_user_args():
		var names := ["head","full","arm","grip-front","grip-side"]
		if "--grip-review" in OS.get_cmdline_user_args() and host.sim.airframe_name == "RX-93":
			names.append_array(["palm","under","front","side","crown"])
		for view_name in names:
			var viewport := SubViewport.new()
			viewport.size=Vector2i(960,540)
			viewport.world_3d=host.sim.get_world_3d()
			viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			add_child(viewport)
			var camera := Camera3D.new()
			viewport.add_child(camera)
			camera.make_current()
			views[view_name]=camera
			DirAccess.make_dir_recursive_absolute(folder.path_join(view_name))
	events=FileAccess.open(folder.path_join("events.jsonl"),FileAccess.WRITE)
	states=FileAccess.open(folder.path_join("states.jsonl"),FileAccess.WRITE)
	timing=FileAccess.open(folder.path_join("frames-us.csv"),FileAccess.WRITE)
	if "--control-trace" in OS.get_cmdline_user_args():
		control_trace = FileAccess.open(folder.path_join("control.jsonl"), FileAccess.WRITE)
		process_physics_priority = 100
	if film:
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		input_overlay = Label.new()
		input_overlay.position = Vector2(16, 35)
		input_overlay.add_theme_font_override("font", host.guide.font)
		input_overlay.add_theme_font_size_override("font_size", 20)
		input_overlay.add_theme_constant_override("outline_size", 8)
		layer.add_child(input_overlay)
		DirAccess.make_dir_recursive_absolute(folder.path_join("frames"))
		mixer=AudioEffectRecord.new()
		mixer.format=AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(0,mixer)
		mixer.set_recording_active(true)
	begin_us=Time.get_ticks_usec()
	last_us=begin_us
	event("start",{"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name(),"viewport":get_viewport().get_visible_rect().size,"window_pixels":get_window().size,"views":views.keys(),"render":RenderingServer.get_current_rendering_method()})
	RenderingServer.frame_post_draw.connect(after_draw)

func seconds()->float:
	return (Time.get_ticks_usec()-begin_us)/1000000.

# In proof runs, measure first submitted camera / muzzle pose after an accepted event.
func arm_pointer_probe(independent: bool) -> void:
	if not control_trace or not pointer_probe.is_empty(): return
	var axis: Vector3 = -host.sim.frame.muzzle.global_basis.z if independent else -host.optics.sensor.global_basis.z
	pointer_probe = {"wall":seconds(),"axis":axis,"independent":independent}

func event(kind:String,payload:Dictionary={}) -> void:
	if not events or done:return
	var data=payload.duplicate()
	data.event=kind
	data.wall=seconds()
	events.store_line(JSON.stringify(serial(data)))
	events.flush()

func serial(value):
	if value is Vector2 or value is Vector2i:return [value.x,value.y]
	if value is Vector3:return [value.x,value.y,value.z]
	if value is Transform3D:return {"origin":serial(value.origin),"basis":[serial(value.basis.x),serial(value.basis.y),serial(value.basis.z)]}
	if value is Dictionary:
		var d={}
		for k in value:d[k]=serial(value[k])
		return d
	if value is Array:
		var a=[]
		for v in value:a.append(serial(v))
		return a
	return value

func review_view(id: String, basis: Transform3D, pivot: Vector3, offset: Vector3) -> void:
	var cam: Camera3D = views[id]
	cam.global_position = basis * (pivot + offset)
	cam.look_at(basis * pivot, basis.basis.y)
	cam.fov = 40.0
	cam.near = .05
	cam.cull_mask = 3

func _process(_delta:float)->void:
	if not states or done:return
	if not views.is_empty():
		host.optics.place_monitor(views.head,host.sim)
		host.optics.place_full_body(views.full,host.sim)
		host.optics.place_weapon_arm(views.arm,host.sim)
		host.optics.place_grip(views["grip-front"],host.sim,Vector3(2.7,-1.3,-2.8))
		host.optics.place_grip(views["grip-side"],host.sim,Vector3(3.4,-0.75,0.2))
		if views.has("palm"):
			var frame = host.sim.frame
			var gun: Transform3D = frame.skeleton.global_transform * frame.weapon_transform
			var hull: Transform3D = host.sim.body.global_transform
			review_view("palm", gun, Vector3(0,-.36,-1.13), Vector3(3.3,-1.4,-1.2))
			review_view("under", gun, Vector3(0,-.35,-.5), Vector3(-1.9,-4.1,-1.6))
			review_view("front", hull, Vector3(0,5,0), Vector3(0,0,-20))
			review_view("side", hull, Vector3(0,5,-3), Vector3(20,.25,0))
			var crown: Vector3 = hull.affine_inverse() * host.sim.get_sensor_pose().origin
			review_view("crown", hull, crown, Vector3(4.3,1.5,-3))
	if input_overlay:
		var keys := PackedStringArray()
		for code in host.held:
			keys.append(OS.get_keycode_string(code))
		for code in host.device_keys:
			keys.append(OS.get_keycode_string(code))
		if host.middle_down: keys.append("中键")
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): keys.append("左键")
		if host.look:
			keys.append("右键")
		input_overlay.text = "%s / %s   %s" % [
			"耦合" if host.sim.coupled else "解耦", "独立枪口" if host.sim.independent_gun else "随视",
			" + ".join(keys) if not keys.is_empty() else "松键"]
		if host.sortie:
			input_overlay.visible = host.sortie.flying() and not host.guide.paused_card
			input_overlay.position = Vector2(16,86)
	var now:=Time.get_ticks_usec()
	timing.store_line(str(now-last_us))
	last_us=now
	if seconds()<next_state:return
	next_state=seconds()+0.19
	states.store_line(JSON.stringify(serial(host.snapshot())))
	states.flush()

func _physics_process(_delta: float) -> void:
	if not control_trace or done:
		return
	var sim = host.sim
	control_trace.store_line(JSON.stringify(serial({
		"wall":seconds(), "time":sim.sim_time, "mode":sim.coupled, "gun":sim.independent_gun,
		"boost":sim.boost_button,"active":sim.boost_active,"zoom":host.optics.zoom,"focus":host.optics.focus,"dual":sim.frame.two_handed,"move":sim.command, "turn":sim.turn, "brake":sim.brake_button, "target_speed":sim.requested_velocity_world,
		"velocity":sim.body.linear_velocity, "position":sim.body.global_position, "spin":sim.body.angular_velocity,
		"goal":-sim.attitude_goal.z, "request_force":sim.requested_force_world, "force":sim.actual_force_world,
		"request_moment":sim.requested_moment_local, "moment":sim.actual_moment_local, "authority":sim.authority,
		"hull":-sim.body.global_basis.z, "head":-sim.get_sensor_pose().basis.z,
		"eye":-host.optics.eye.global_basis.z, "view":-host.optics.sensor.global_basis.z,
		"looking":host.optics.looking, "look":host.look, "external":host.optics.chasing,
		"lift":sim.raise_weight, "right_error":sim.frame.primary_error, "left_error":sim.frame.support_error,
		"muzzle":-sim.frame.muzzle.global_basis.z, "pointer":sim.pointer_request_world})))

func after_draw()->void:
	if done or not states:return
	var t:=seconds()
	if not pointer_probe.is_empty():
		var axis: Vector3 = -host.sim.frame.muzzle.global_basis.z if pointer_probe.independent else -host.optics.sensor.global_basis.z
		var elapsed := t-float(pointer_probe.wall)
		if axis.angle_to(pointer_probe.axis)>deg_to_rad(.005):
			event("pointer_pose_drawn",{"input_wall":pointer_probe.wall,"elapsed_ms":elapsed*1000,"independent":pointer_probe.independent})
			pointer_probe.clear()
		elif elapsed>.35:
			pointer_probe.clear()
	for i in range(writers.size()-1,-1,-1):
		if WorkerThreadPool.is_task_completed(writers[i]):
			WorkerThreadPool.wait_for_task_completion(writers[i])
			writers.remove_at(i)
	var grab:=film and t>=next_frame and writers.size()<5
	if not grab and not pending_shot:return
	var pixels:=get_viewport().get_texture().get_image()
	var images := {}
	if grab:
		# Keep the wall-clock cadence after a slow frame; never invent an intervening sample.
		next_frame=(floor(t*30.)+1.)/30.
		images[folder.path_join("frames/%09d.jpg"%roundi(t*1000))]=pixels
	for view_name in views:
		var view_pixels:Image=views[view_name].get_viewport().get_texture().get_image()
		var view_dir:=folder.path_join(str(view_name))
		if grab:images[view_dir.path_join("%09d.jpg"%roundi(t*1000))]=view_pixels
		if pending_shot:images[view_dir.path_join("mark-%03d.png"%(image_index+1))]=view_pixels
	if pending_shot:
		pending_shot=false
		image_index+=1
		var stem=folder.path_join("%03d"%image_index)
		images[stem+".png"]=pixels
		var data:=FileAccess.open(stem+".json",FileAccess.WRITE)
		var snapshot: Dictionary = host.snapshot()
		if views.has("palm"):
			var rig: Skeleton3D = host.sim.frame.skeleton
			var transforms := {}
			for i in rig.get_bone_count():
				var bone := rig.get_bone_name(i)
				transforms[bone] = rig.get_bone_global_pose(i) * rig.get_bone_global_rest(i).affine_inverse()
			snapshot["skin"] = transforms
		data.store_string(JSON.stringify(serial(snapshot)))
	writers.append(WorkerThreadPool.add_task(save_images.bind(images)))

func save_images(images:Dictionary)->void:
	for path:String in images:
		var img:Image=images[path]
		if path.ends_with(".jpg"):img.save_jpg(path,.90)
		else:img.save_png(path)

func finish()->void:
	if done or not states:return
	event("end",{"frames":Engine.get_frames_drawn()})
	# Every actual AudioStreamPlayer.play() has its own row: resource, node, bus,
	# volume, repeat count, source event and both start and stop times.
	if host.sound.has_method("play_events"):
		var audio_log:=FileAccess.open(folder.path_join("audio-events.jsonl"),FileAccess.WRITE)
		if audio_log:
			for entry in host.sound.play_events():
				audio_log.store_line(JSON.stringify(serial(entry)))
			audio_log.close()
	done=true
	if control_trace:
		control_trace.close()
	if mixer:
		mixer.set_recording_active(false)
		var wav:=mixer.get_recording()
		if wav:wav.save_to_wav(folder.path_join("mixer.wav"))
	for task_id in writers:WorkerThreadPool.wait_for_task_completion(task_id)
	writers.clear()
	states.close()
	events.close()
	timing.close()
