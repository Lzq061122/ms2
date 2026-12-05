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
var views := {}

func start(game) -> void:
	host=game
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): folder=arg.trim_prefix("--proof=")
		if arg=="--film":film=true
	if folder=="":return
	DirAccess.make_dir_recursive_absolute(folder)
	if "--multiview" in OS.get_cmdline_user_args():
		for view_name in ["head","full","arm"]:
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
	if film:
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

func _process(_delta:float)->void:
	if not states or done:return
	if not views.is_empty():
		host.optics.place_monitor(views.head,host.sim)
		host.optics.place_full_body(views.full,host.sim)
		host.optics.place_weapon_arm(views.arm,host.sim)
	var now:=Time.get_ticks_usec()
	timing.store_line(str(now-last_us))
	last_us=now
	if seconds()<next_state:return
	next_state=seconds()+0.19
	states.store_line(JSON.stringify(serial(host.snapshot())))
	states.flush()

func after_draw()->void:
	if done or not states:return
	var t:=seconds()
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
		data.store_string(JSON.stringify(serial(host.snapshot())))
	writers.append(WorkerThreadPool.add_task(save_images.bind(images)))

func save_images(images:Dictionary)->void:
	for path:String in images:
		var img:Image=images[path]
		if path.ends_with(".jpg"):img.save_jpg(path,.90)
		else:img.save_png(path)

func finish()->void:
	if done or not states:return
	event("end",{"frames":Engine.get_frames_drawn()})
	done=true
	if mixer:
		mixer.set_recording_active(false)
		var wav:=mixer.get_recording()
		if wav:wav.save_to_wav(folder.path_join("mixer.wav"))
	for task_id in writers:WorkerThreadPool.wait_for_task_completion(task_id)
	writers.clear()
	states.close()
	events.close()
	timing.close()
