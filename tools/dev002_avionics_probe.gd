extends SceneTree

const PILOT = preload("res://integration/training.gd")
var pilot
var av
var failures: Array[String] = []
var emitted: Array[String] = []
var output := ""
var samples: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func key(k:int,down:=true) -> void:
	var edge := InputEventKey.new()
	edge.keycode = k
	edge.pressed = down
	pilot._input(edge)

func mouse_button(button:int,pressed:bool) -> void:
	var edge := InputEventMouseButton.new()
	edge.button_index=button
	edge.pressed=pressed
	pilot._input(edge)

func look_toward(id:String) -> void:
	# This integration probe also runs with Godot's headless display, which has no captured cursor.
	var desired := Vector2.ZERO
	for n in 90:
		var contact: Dictionary = av.contact_by_id(id)
		var mount: Transform3D = pilot.sim.get_sensor_pose()
		var axis: Vector3 = pilot.sim.body.global_basis.orthonormalized().inverse()*mount.origin.direction_to(contact.position)
		var seat_pitch: float = pilot.cabin.get_eye_pose().basis.get_euler().x
		desired = Vector2(atan2(-axis.x,-axis.z),asin(axis.y)-seat_pitch)
		var error: Vector2 = desired-pilot.optics.looking
		key(KEY_J,error.x>.007)
		key(KEY_L,error.x<-.007)
		key(KEY_I,error.y>.007)
		key(KEY_K,error.y<-.007)
		if error.length()<.012:
			break
		await wait_ticks(1)
	for k in [KEY_J,KEY_L,KEY_I,KEY_K]:
		key(k,false)
	await wait_ticks(3)
	await process_frame
	await process_frame
	samples["look_"+id] = {"command":str(desired),"look":str(pilot.optics.looking),"sight":av.sight_id(),"held":av.id_held,"preview":av.preview}

func check(ok: bool, title: String) -> void:
	if not ok:
		failures.append(title)
		push_error(title)

func wait_ticks(n: int) -> void:
	for i in n:
		await physics_frame

func capture(id: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(id+".png"))

func context() -> Array:
	return [av.pages.duplicate(),av.rows.duplicate(true),av.detail.duplicate(),av.focus_slot]

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(output)
	root.unresizable = true
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	pilot = PILOT.new()
	root.add_child(pilot)
	av = pilot.av
	av.device_event.connect(func(kind:String): emitted.append(kind))
	await wait_ticks(45)
	await capture("normal")
	if not av.sight_clear():
		key(KEY_Y)
		check(av.preview=="" and av.message=="LOOK ABOVE CONSOLE   /   RETRY Y","Sight behind a console returns the physical obstruction prompt")
		samples["sight_on_console"]=av.message
		key(KEY_Y,false)
	key(KEY_Z)
	key(KEY_1)
	key(KEY_DOWN)
	key(KEY_ENTER)
	key(KEY_C)
	key(KEY_4)
	var base := context()
	key(KEY_V)
	check(av.borrowed and av.loan_type=="STATUS","Borrow non-fault flight status")
	key(KEY_1)
	key(KEY_Y)
	check(av.preview=="" and context()==base,"Borrow resists mode and page conflicts")
	key(KEY_V,false)
	check(context()==base and not av.borrowed,"Return complete three-screen task")
	key(KEY_Z)
	key(KEY_2)
	key(KEY_X)
	key(KEY_F5)
	key(KEY_F6)
	await wait_ticks(3)
	key(KEY_V)
	check(av.loan_type=="FAULTS" and av.active_faults().size()>=2,"Two independent fault sources")
	await capture("two-fault-loan")
	pilot.focus_lost()
	check(not av.borrowed and av.focus_slot==1 and av.pages[0]==1,"Focus loss restores original task")
	key(KEY_F8)
	key(KEY_V)
	check(not av.borrowed,"Assist toggle prevents loan")
	key(KEY_F8)
	key(KEY_F7)
	key(KEY_X)
	key(KEY_R)
	check(not av.pending_touch.is_empty(),"R dispatches physical action")
	check(av.pages[1]==0,"R does not change page before contact")
	await wait_ticks(63)
	samples["basic_contact"] = {"page":av.pages[1],"count":av.contact_count,"message":av.message,"hand":str(pilot.cabin.diagnostics())}
	check(av.pages[1]==1 and av.contact_count==1,"R applies page exactly once after real hand contact")
	await capture("duplicate-plot-focus")
	var screen=av.panels[2]
	var uv:=Vector2(.625,.92)
	var pos:Vector2=pilot.optics.eye.unproject_position(screen.world_at(uv))
	key(KEY_F)
	var clicked:bool=av.pointer_press(pos)
	check(clicked,"Physical ray accepts right-screen tab")
	key(KEY_F,false)
	await wait_ticks(56)
	check(av.pages[2]==3 and av.contact_count==1,"Quick F release cancels queued touch")
	key(KEY_F)
	check(av.pointer_press(pos),"Re-grasp permits new physical ray")
	await wait_ticks(60)
	check(av.pages[2]==2 and av.last_touch_uv.distance_to(uv)<.005 and av.contact_count==2,"Ray UV drives chosen right-screen soft key on contact")
	await capture("pointer-mode")
	key(KEY_F,false)
	key(KEY_Z)
	key(KEY_2)
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(pilot.sim.reference_id=="KITE-7","List explicitly selects second track")
	key(KEY_F9)
	await wait_ticks(160)
	check(av.contact_by_id("KITE-7").get("state","")=="LOST","Stale feed expires")
	key(KEY_ENTER)
	check(pilot.sim.reference_id=="KITE-7" and emitted.has("reject"),"Expired identity is rejected")
	key(KEY_UP)
	key(KEY_ENTER)
	check(pilot.sim.reference_id=="SILT-2","Assign remaining live track")
	key(KEY_F9)
	await wait_ticks(12)
	var sight:Dictionary=av.contact_by_id("SILT-2")
	if sight.get("position")!=null:
		mouse_button(MOUSE_BUTTON_RIGHT,true)
		await look_toward("SILT-2")
		key(KEY_Y)
		check(av.preview=="SILT-2","Y identifies optical axis from external camera")
		key(KEY_Y,false)
		check(av.preview=="" and av.message=="ID CHECK CANCELED","Short Y cancels")
		key(KEY_Y)
		await wait_ticks(24)
		await capture("y-release")
		await look_toward("KITE-7")
		check(av.id_held and av.preview=="","View change cancels without rearming Y")
		key(KEY_Y,false)
		check(av.message=="ID CHECK CANCELED","Releasing after leaving sight cancels")
		await look_toward("SILT-2")
		key(KEY_Y)
		await wait_ticks(24)
		key(KEY_Y,false)
		check(av.message=="ASSIGNED   SILT-2" and pilot.sim.shots==0,"Matching Y confirms identity only")
		mouse_button(MOUSE_BUTTON_RIGHT,false)
	check(pilot.sim.shots==0,"No touch or identification input fired")
	samples["events"] = emitted
	samples["errors"] = failures
	samples["context"] = context()
	samples["contact_count"] = av.contact_count
	samples["contact_uv"] = str(av.last_touch_uv)
	if not output.is_empty():
		var f:=FileAccess.open(output.path_join("avionics.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify(samples,"  "))
	print("AVIONICS CHECK ",JSON.stringify(samples))
	quit(1 if not failures.is_empty() else 0)
