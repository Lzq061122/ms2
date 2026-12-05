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
var last_frame := -1.0
var image_index := 0
var pending_shot := false
var done := false
var host

func start(game) -> void:
	host=game
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): folder=arg.trim_prefix("--proof=")
		if arg=="--film":film=true
	if folder=="":return
	DirAccess.make_dir_recursive_absolute(folder)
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
	event("start",{"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name(),"viewport":get_viewport().get_visible_rect().size,"render":RenderingServer.get_current_rendering_method()})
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
	var grab:=film and t-last_frame>=1.0/24.0
	if not grab and not pending_shot:return
	var pixels:=get_viewport().get_texture().get_image()
	if grab:
		last_frame=t
		pixels.save_jpg(folder.path_join("frames/%09d.jpg"%roundi(t*1000)),.87)
	if pending_shot:
		pending_shot=false
		image_index+=1
		var stem=folder.path_join("%03d"%image_index)
		pixels.save_png(stem+".png")
		var data:=FileAccess.open(stem+".json",FileAccess.WRITE)
		data.store_string(JSON.stringify(serial(host.snapshot())))

func finish()->void:
	if done or not states:return
	event("end",{"frames":Engine.get_frames_drawn()})
	done=true
	if mixer:
		mixer.set_recording_active(false)
		var wav:=mixer.get_recording()
		if wav:wav.save_to_wav(folder.path_join("mixer.wav"))
	states.close()
	events.close()
	timing.close()
