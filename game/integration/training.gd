extends Node3D

const Simulation = preload("res://integration/sim/simulation.gd")
const Cabin = preload("res://integration/cabin/cabin.gd")
const Avionics = preload("res://integration/avionics/avionics.gd")
const Optics = preload("res://integration/optics.gd")
const Card = preload("res://integration/flight_card.gd")
const Recorder = preload("res://integration/flight_proof.gd")

var sortie
var sim = Simulation.new()
var cabin = Cabin.new()
var av = Avionics.new()
var optics = Optics.new()
var guide = Card.new()
var proof = Recorder.new()
var sound = preload("res://integration/training_sound.gd").new()
var held := {}
var device_keys := {}
var minimized := false
var wrist := Vector2.ZERO
var look := false
var middle_down := false
var toggle_focus := false
var focus_gain := 1.0
var discard_motion := false
var ready_for_input := false
var inspection_index := 0
var hit_ids := {}
var exited := false
var flight_move := Vector3.ZERO
var flight_turn := Vector3.ZERO
var intent_brake := false
var view_index := 0
var strategy_notice_until := 0.0
var last_mouse_delta := Vector2.ZERO
const DIAGNOSTIC_VIEWS := ["","head","arm"]
const INSPECTIONS := ["","side","hands","pedals","front","top"]
const AIM_SCALE := 0.0017
# Discard isolated low-amplitude events observed during the idle Windows trace.
const POINTER_START_PX := 2.5
const POINTER_CONTINUATION := 0.09
const POINTER_SETTLE := 0.08
const POINTER_CONFIG := "user://rx93_pointer.cfg"
var pointer_settle_until := 0.0
var last_accepted_motion := -10.0
var pointer_sensitivity := Vector2.ONE
var independent_sensitivity := 1.0
var look_sensitivity := 1.0
const HUD_CONFIG := "user://rx93_flight_hud.cfg"
var next_servo := 0.0

func _ready() -> void:
	add_child(optics)
	optics.feed.add_child(sim)
	add_child(cabin)
	cabin.add_child(av)
	av.configure(cabin,sim,optics.eye)
	av.set_world_camera(optics.sensor)
	add_child(sound)
	if sim.airframe_name == "RX-93":
			if sim.ms_ifcs:
				guide.lines.insert(4, ["握持与观察", "U 切单手 / 双手支撑　中键专注　O 切长按 / 点按　专注时 [ / ] 单独调灵敏度"])
				guide.lines.insert(4, ["飞行显示", "N 高级 / 简洁　Alt + 滚轮分级调速　圆翼指实际方向　LIM 限速　X 优先制动"])
			guide.lines.insert(4, ["鼠标灵敏度", "[ / ] 调整　 Ctrl 只调垂直　 Shift 只调水平　 G 调枪　按住右键调观察　反斜杠复位"])
	if sim.ms_ifcs and FileAccess.file_exists("res://private_rx93/sortie.json"):
		sortie = preload("res://integration/sortie/director.gd").new()
		guide.lines.append(["出击与返航","5 步枪　6 火箭筒　9 军刀　左键挥击　7 浮游炮　8 撤离　L 返航"])
		guide.lines.append(["舰船歼灭","逗号换目标　句点跟踪　/ 切舰体部位　End 接近或返航引导　方向键接管"])
		for row in guide.lines:
			if row[0] == "训练射击": row[1] = "左键单发　 T 举枪 / 收束　 M 辅助模式　 Home 中止确认"
	add_child(guide)
	if sortie:guide.footer.text="H / Esc 收起　·　Q 中止并退出　　L 申请返航，满足条件后再次确认"
	add_child(proof)
	proof.start(self)
	sim.sim_event.connect(sim_event)
	av.device_event.connect(device_event)
	sound.played.connect(func(_kind:String,details:Dictionary):proof.event("sound",details))
	av.fault_cue.connect(func(id:String,state:String):sound.event("fault","avionics",id,state))
	get_window().focus_exited.connect(focus_lost)
	get_window().focus_entered.connect(reset_pointer)
	get_tree().auto_accept_quit=false
	if sim.airframe_name == "RX-93":
		pointer_sensitivity = Vector2(1.20, 1.20)
		load_pointer_settings()
		if sim.ms_ifcs:
			var config := ConfigFile.new()
			if config.load(HUD_CONFIG) == OK:
				av.overlay.advanced = bool(config.get_value("hud","advanced",true))
				sim.frame.two_handed = bool(config.get_value("controls","support",false))
				toggle_focus = bool(config.get_value("controls","toggle_focus",false))
				focus_gain = clampf(float(config.get_value("controls","focus_gain",1.0)),.25,2.0)
	optics.step(sim,cabin,0.0)
	reset_pointer()
	if sortie:
		add_child(sortie)
		sortie.start(self)
	ready_for_input=true

# The backslash key restores the old 1.0 gains; a missing file uses the new defaults.
func load_pointer_settings() -> void:
	if not FileAccess.file_exists(POINTER_CONFIG):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(POINTER_CONFIG))
	if parsed is Dictionary:
		pointer_sensitivity = Vector2(clampf(float(parsed.get("h",pointer_sensitivity.x)),0.2,4.0),clampf(float(parsed.get("v",pointer_sensitivity.y)),0.2,4.0))
		independent_sensitivity = clampf(float(parsed.get("gun",1.0)),0.2,4.0)
		look_sensitivity = clampf(float(parsed.get("look",1.0)),0.2,4.0)

func save_preferences() -> void:
	var config := ConfigFile.new()
	config.set_value("hud","advanced",av.overlay.advanced)
	config.set_value("controls","support",sim.frame.two_handed)
	config.set_value("controls","toggle_focus",toggle_focus)
	config.set_value("controls","focus_gain",focus_gain)
	config.save(HUD_CONFIG)

func save_pointer_settings() -> void:
	var file := FileAccess.open(POINTER_CONFIG,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"h":pointer_sensitivity.x,"v":pointer_sensitivity.y,"gun":independent_sensitivity,"look":look_sensitivity}))

func pointer_label() -> String:
	if sim.airframe_name != "RX-93":
		return ""
	return "   灵敏度 %.2f / %.2f / %.2f" % [pointer_sensitivity.x,pointer_sensitivity.y,independent_sensitivity]

func suppress_pointer() -> void:
	# RX-93 already rejects recapture noise for 80 ms. The first event after
	# that window may be the pilot's only fine correction.
	discard_motion = not sim.ms_ifcs
	last_accepted_motion = -10.0
	pointer_settle_until = Time.get_ticks_usec()*0.000001 + POINTER_SETTLE

func reset_pointer() -> void:
	var visible_cursor:bool = av.pointer_active or guide.paused_card or (sortie != null and not sortie.flying())
	var mode := Input.MOUSE_MODE_VISIBLE if visible_cursor else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != mode and DisplayServer.get_name()!="headless":
		Input.mouse_mode=mode
		suppress_pointer()

func cancel_focus() -> void:
	middle_down = false
	optics.focus = false

func can_focus() -> bool:
	return sim.ms_ifcs and not optics.chasing and optics.inspection=="" and optics.diagnostic=="" and device_keys.is_empty() and not (av.pointer_active or av.borrowed or av.id_held or guide.paused_card)

func clear_inputs() -> void:
	cancel_focus()
	held.clear()
	device_keys.clear()
	sim.cancel_trigger()
	look=false
	wrist=Vector2.ZERO
	flight_move=Vector3.ZERO
	flight_turn=Vector3.ZERO
	intent_brake=false
	last_mouse_delta=Vector2.ZERO
	suppress_pointer()
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
	av.cancel_modes()
	cabin.cancel_touch()

func focus_lost() -> void:
	if not ready_for_input:return
	clear_inputs()
	proof.event("focus_lost")
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func sim_event(kind:String,data:Dictionary) -> void:
	match kind:
		"shot":
			if not data.get("launcher",false): sound.event("fire","shot",str(data.get("index","")),"")
		"hit":
			sound.event("impact","hit",str(data.id),"")
			hit_ids[data.id]=true
		"mode":sound.event("mode","mode","",str(data))
	proof.event(kind,data)

func device_event(kind:String) -> void:
	match kind:
		"touch","return","cancel":sound.event("tap","device",kind,"")
		"accept","borrow":sound.event("confirm","device",kind,"")
		"reject":sound.event("reject","device",kind,"")
	proof.event("av_"+kind)

func switch_view(external:bool,inspection:String="",diagnostic:String="") -> void:
	cancel_focus()
	sim.cancel_trigger()
	av.cancel_modes()
	optics.chasing=external
	optics.inspection=inspection
	optics.diagnostic=diagnostic
	if diagnostic=="":view_index=0
	av.set_cockpit_visible(not external and inspection=="" and diagnostic=="")
	reset_pointer()
	optics.step(sim,cabin,0.0)
	proof.event("view",{"external":external,"inspection":inspection,"diagnostic":diagnostic})

func _input(event:InputEvent) -> void:
	if not ready_for_input or exited or not get_window().has_focus():return
	if event is InputEventKey:
		if event.echo:return
		var k:int=event.keycode
		if not event.pressed:device_keys.erase(k)
		proof.event("key",{"key":OS.get_keycode_string(k),"down":event.pressed})
		if k==KEY_F12 and event.pressed and proof.folder!="":
			proof.pending_shot=true
			return
		if k==KEY_F11 and event.pressed and proof.folder!="":
			close_game()
			return
		if sortie and not guide.paused_card and sortie.handle(k,event.pressed):
			return
		if k==KEY_H and event.pressed:
			clear_inputs()
			guide.show_card(not guide.paused_card)
			reset_pointer()
			return
		if guide.paused_card:
			if event.pressed and k==KEY_ESCAPE:
				guide.show_card(false)
				reset_pointer()
			elif event.pressed and k==KEY_Q:close_game()
			return
		if k==KEY_ESCAPE and event.pressed:
			if not device_keys.is_empty() or av.pointer_active or av.borrowed or av.id_held or look:
				clear_inputs()
			elif optics.inspection!="" or optics.diagnostic!="":
				inspection_index=0
				switch_view(false)
			else:
				clear_inputs()
				guide.show_card(true)
			reset_pointer()
			return
		if k==KEY_F3 and event.pressed:
			inspection_index=0
			switch_view(not optics.chasing)
			return
		if k==KEY_F2 and event.pressed:
			inspection_index=0
			view_index=(view_index+1)%DIAGNOSTIC_VIEWS.size()
			switch_view(false,"",DIAGNOSTIC_VIEWS[view_index])
			return
		if k==KEY_F4 and event.pressed:
			inspection_index=(inspection_index+1)%INSPECTIONS.size()
			switch_view(false,INSPECTIONS[inspection_index])
			return
		if sim.airframe_name == "RX-93" and event.pressed and k in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_BACKSLASH]:
			if k==KEY_BACKSLASH:
				pointer_sensitivity=Vector2.ONE
				independent_sensitivity=1.0
				look_sensitivity=1.0
				focus_gain=1.0
				save_preferences()
			else:
				var factor := 0.9 if k==KEY_BRACKETLEFT else 1.1
				if look:
					look_sensitivity = clampf(look_sensitivity * factor, 0.2, 4.0)
				elif optics.focus:
					focus_gain = clampf(focus_gain*factor,.25,2.0)
					save_preferences()
					av.notice("FOCUS  GAIN   %.2f"%focus_gain)
				elif sim.independent_gun and not (event.ctrl_pressed or event.shift_pressed):
					independent_sensitivity = clampf(independent_sensitivity * factor, 0.2, 4.0)
				else:
					if not event.ctrl_pressed:
						pointer_sensitivity.x = clampf(pointer_sensitivity.x * factor, 0.2, 4.0)
					if not event.shift_pressed:
						pointer_sensitivity.y = clampf(pointer_sensitivity.y * factor, 0.2, 4.0)
			save_pointer_settings()
			proof.event("pointer_sensitivity",{"h":pointer_sensitivity.x,"v":pointer_sensitivity.y,"gun":independent_sensitivity,"look":look_sensitivity})
			return
		var inside:bool=not optics.chasing and optics.inspection=="" and optics.diagnostic==""
		if sim.ms_ifcs and k == KEY_O and event.pressed:
			cancel_focus()
			toggle_focus = not toggle_focus
			save_preferences()
			av.notice("FOCUS   /   " + ("TOGGLE" if toggle_focus else "HOLD"))
			return
		if sim.ms_ifcs and k == KEY_U and event.pressed and not av.pointer_active:
			sim.cancel_trigger()
			sim.frame.two_handed = not sim.frame.two_handed
			save_preferences()
			return
		if sim.ms_ifcs and k == KEY_N and event.pressed:
			av.overlay.advanced = not av.overlay.advanced
			save_preferences()
			return
		if k==KEY_G:
			if event.pressed and optics.inspection=="" and device_keys.is_empty() and not (av.pointer_active or av.borrowed or av.id_held):
				sim.toggle_pointer_mode()
			return
		if inside and k == KEY_F and event.pressed:
			clear_inputs()
		if av.pointer_active and k in [KEY_SHIFT,KEY_X,KEY_CTRL,KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_PAGEUP,KEY_PAGEDOWN,KEY_LEFT,KEY_RIGHT,KEY_Q,KEY_E]:
			return
		if inside and event.pressed and (k==KEY_F or (av.assists_enabled and k in [KEY_Y,KEY_V])):
			cancel_focus()
			device_keys[k]=true
			sim.cancel_trigger()
		if inside and av.handle_key(k,event.pressed):
			reset_pointer()
			return
		if event.pressed:
			match k:
				KEY_TAB:sim.toggle_coupled()
				KEY_M:sim.cycle_weapon()
				KEY_T:sim.weapon_raised=not sim.weapon_raised
				KEY_P:
					sim.frame.mixed_pose=not sim.frame.mixed_pose
					strategy_notice_until=sim.sim_time+2.5
				KEY_F10:sim.toggle_debug()
				KEY_F5:sim.set_faults(not sim.thruster_fault,sim.arm_fault)
				KEY_F6:sim.set_faults(sim.thruster_fault,not sim.arm_fault)
				KEY_F7:sim.set_faults(false,false)
				KEY_F9:sim.set_feed(not sim.feed_enabled)
				KEY_HOME:
					if proof.folder=="":
						clear_inputs()
						get_tree().reload_current_scene.call_deferred()
					return
			held[k]=true
		else:held.erase(k)
	elif sortie and not sortie.flying():
		return
	elif event is InputEventMouseButton:
		proof.event("button",{"button":event.button_index,"down":event.pressed,"pixel":event.position})
		if guide.paused_card:return
		if sim.ms_ifcs and event.alt_pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed and not (av.pointer_active or av.borrowed or av.id_held or look):
				var up: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP
				var mark: float = sim.speed_limit if up else sim.speed_limit - .01
				var step := 5.0 if mark < 60 else (20.0 if mark < 300 else 100.0)
				if not up: step = -step
				sim.speed_limit = clampf(sim.speed_limit + step * event.factor, 0, sim.max_speed)
				av.overlay.limit_until = sim.sim_time + 1.25
			return
		if event.button_index == MOUSE_BUTTON_MIDDLE and sim.ms_ifcs:
			if event.pressed and can_focus():
				middle_down = true
				optics.focus = not look and (not optics.focus if toggle_focus else true)
			elif not event.pressed:
				middle_down = false
				if not toggle_focus: optics.focus = false
			return
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if event.pressed:sim.cancel_trigger()
			look=event.pressed and not av.pointer_active and optics.inspection==""
			optics.focus = not event.pressed and middle_down and can_focus()
			reset_pointer()
		if event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			if av.pointer_active:
				av.pointer_press(event.position)
			elif device_keys.is_empty() and not (av.borrowed or av.id_held or look or optics.inspection!=""):
				sim.trigger()
	elif event is InputEventMouseMotion and not (av.pointer_active or guide.paused_card):
		if discard_motion:
			discard_motion=false
			return
		var movement:Vector2=event.screen_relative
		last_mouse_delta=movement
		if proof.folder!="":proof.event("motion",{"relative":movement,"look":look,"captured":Input.mouse_mode==Input.MOUSE_MODE_CAPTURED})
		if optics.inspection != "" or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if sim.airframe_name == "RX-93":
			var now := Time.get_ticks_usec() * 0.000001
			if now < pointer_settle_until:
				return
			var starts_gesture := movement.length_squared() >= POINTER_START_PX * POINTER_START_PX
			if not sim.ms_ifcs and not starts_gesture and now - last_accepted_motion > POINTER_CONTINUATION:
				return
			# Small increments can refine a gesture, but cannot sustain it alone.
			if starts_gesture:
				last_accepted_motion = now
		proof.event("motion_accepted", {"relative":movement,"look":look,"independent":sim.independent_gun})
		if look:
			var change: Vector2 = -movement * .003 * sim.performance * look_sensitivity
			if optics.chasing:
				optics.chase_orbit.x=wrapf(optics.chase_orbit.x+change.x,-PI,PI)
				optics.chase_orbit.y=clampf(optics.chase_orbit.y-change.y,-1.25,1.25)
			else:
				optics.looking.x = look_yaw(optics.looking.x + change.x)
				optics.looking.y=clampf(optics.looking.y+change.y,-1.22,1.46)
		elif device_keys.is_empty() and not av.id_held and not av.borrowed:
			if sim.ms_ifcs and proof.control_trace: proof.arm_pointer_probe(sim.independent_gun)
			var gain := independent_sensitivity if sim.independent_gun else 1.0
			gain *= lerpf(1.0,focus_gain,optics.zoom-1.0)/optics.zoom
			adjust_aim(Vector2(-movement.x*AIM_SCALE*pointer_sensitivity.x*gain,-movement.y*AIM_SCALE*pointer_sensitivity.y*gain))

func axis(positive:int,negative:int)->float:
	return float(held.has(positive))-float(held.has(negative))

func adjust_aim(change:Vector2) -> void:
	if change.is_zero_approx():return
	if sortie and sortie.fleet.active and not sim.independent_gun:sortie.fleet.follow=false
	sim.apply_pointer(change)
	wrist=(change*65.).limit_length(1.)
	# On RX-93 the moving sight already shows the response to mouse motion.
	if sim.airframe_name != "RX-93" and sim.sim_time >= next_servo:
		sound.event("aim", "pointer")
		next_servo = sim.sim_time + 0.68

func _physics_process(delta:float)->void:
	if not ready_for_input:return
	if sortie and not sortie.flying():
		cabin.drive_pose(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,delta)
		sound.step(delta,Vector3.ZERO,false,true)
		return
	flight_move=Vector3(axis(KEY_D,KEY_A),axis(KEY_SPACE,KEY_CTRL),axis(KEY_S,KEY_W)).limit_length()
	flight_turn=Vector3(axis(KEY_PAGEUP,KEY_PAGEDOWN),axis(KEY_LEFT,KEY_RIGHT),axis(KEY_Q,KEY_E)).limit_length()
	intent_brake=held.has(KEY_X)
	if look and optics.chasing:
		optics.chase_orbit.x=wrapf(optics.chase_orbit.x+axis(KEY_J,KEY_L)*delta*.85*sim.performance,-PI,PI)
		optics.chase_orbit.y=clampf(optics.chase_orbit.y+axis(KEY_I,KEY_K)*delta*.62*sim.performance,-1.25,1.25)
	elif look:
		optics.looking.x = look_yaw(optics.looking.x + axis(KEY_J,KEY_L)*delta*.62*sim.performance)
		optics.looking.y=clampf(optics.looking.y+axis(KEY_I,KEY_K)*delta*.62*sim.performance,-1.22,1.46)
	if device_keys.is_empty() and not av.pointer_active and not look and not av.id_held and not guide.paused_card and not av.borrowed:
		adjust_aim(Vector2(axis(KEY_J,KEY_L),axis(KEY_I,KEY_K))*delta*.46)
	sim.set_controls(flight_move,flight_turn,intent_brake,held.has(KEY_SHIFT))
	var state:Dictionary=sim.telemetry()
	var stick_turn:=flight_turn+Vector3(wrist.y,wrist.x,0.)
	cabin.drive_pose(flight_move,stick_turn.limit_length(),state.local_acceleration,intent_brake,delta)
	wrist=wrist.move_toward(Vector2.ZERO,delta*4.5)
	sound.step(delta,state.thrust,state.braking,not optics.chasing)

func look_yaw(angle: float) -> float:
	return clampf(angle, -1.257, 1.257) if sim.ms_ifcs else wrapf(angle, -PI, PI)

func _process(delta:float)->void:
	if not ready_for_input:return
	var now_minimized := get_window().mode==Window.MODE_MINIMIZED
	if now_minimized and not minimized:focus_lost()
	minimized=now_minimized
	if sortie:
		sortie.render(delta)
		if not sortie.flying(): return
	if not look:
		optics.looking=optics.looking.lerp(Vector2.ZERO,1.-exp(-delta*9.*sim.performance))
	optics.step(sim,cabin,delta)
	av.sensor_in_cabin=optics.sensor_in_cabin
	av.zoom=optics.zoom
	if sim.ms_ifcs:
		av.overlay.free_look = look
	var task: String
	if not hit_ids.has("SILT-2"):task="训练 1 / 2   命中固定靶 SILT-2"
	elif not hit_ids.has("KITE-7"):task="训练 2 / 2   命中移动靶 KITE-7"
	else:task="两靶已命中   /   自由机动"
	var mode_label: String = "独立枪口" if sim.independent_gun else "常规随视"
	guide.tag.text=mode_label+"   ·   G 切换    H 操作卡      "+task+pointer_label()
	if sim.ms_ifcs:
		guide.tag.text = "RX-93　 H 操作卡　 N 飞行显示　 Shift 加力　 X 制动　 ·　" + task
		if look: guide.tag.text += "　观察 %.2f" % (look_sensitivity * sim.performance)
	if sortie: guide.tag.text = sortie.flight_text()
	if optics.diagnostic=="head":guide.tag.text+="   ·   顶部主镜原图"
	elif optics.diagnostic=="arm":guide.tag.text+="   ·   右肩与持械手"
	if not sim.weapon_raised:guide.tag.text+="   ·   枪已收束  T 举枪"
	if sim.sim_time<strategy_notice_until:
		guide.tag.text+="   ·   随推力调整姿态" if sim.frame.mixed_pose else "   ·   稳定战斗姿态"
	if sim.vectors.visible:
		var reading:Dictionary=sim.telemetry()
		guide.tag.text+="\n青 航向　黄 期望速度　绿 实际速度　橙 加速度　紫 转速\n%.1f m/s　%.0f kN　%.1f°/s　平移/转动 %.0f%% / %.0f%%" % [
			reading.speed,Vector3(reading.actual_force_world).length()*.001,
			rad_to_deg(Vector3(reading.angular_velocity).length()),reading.translation_authority*100.,reading.rotation_authority*100.]

func snapshot()->Dictionary:
	var data:Dictionary=sim.telemetry().duplicate()
	if sortie: data.sortie=sortie.snapshot()
	data.wall=proof.seconds()
	data.avionics=av.diagnostics()
	data.cabin=cabin.diagnostics()
	data.move_input=flight_move
	data.turn_input=flight_turn
	data.brake_input=intent_brake
	data.look=look
	data.keys=held.keys()
	data.focused=get_window().has_focus()
	data.pointer_mode=Input.mouse_mode
	data.last_pointer_delta=last_mouse_delta
	data.diagnostic_view=optics.diagnostic
	data.pose_strategy="mixed" if sim.frame.mixed_pose else "stable"
	data.aim_input=sim.pointer_angles()
	data.exterior=optics.chasing
	data.inspection=optics.inspection
	data.sensor=sim.get_sensor_pose()
	data.world_camera=optics.sensor.global_transform
	data.seat_camera=optics.eye.global_transform
	data.sight_basis=Transform3D(optics.sensor.global_basis*optics.sensor_in_cabin.inverse()*optics.eye.global_basis,optics.sensor.global_position)
	data.fov=optics.eye.fov
	data.zoom=optics.zoom
	data.camera_fov=optics.sensor.fov
	data.display_basis=Transform3D(optics.sensor_in_cabin,Vector3.ZERO)
	data.focus_input=middle_down
	data.focus_mode=optics.focus
	data.focus_toggle=toggle_focus
	data.focus_gain=focus_gain
	data.sound=sound.diagnostics()
	data.look_gain=look_sensitivity*sim.performance
	data.pointer_gain=[pointer_sensitivity.x,pointer_sensitivity.y,independent_sensitivity]
	data.weapon_pose=sim.frame.weapon_transform
	data.hand_pose=sim.frame.skeleton.get_bone_global_pose(sim.frame.arms[1].hand)
	data.grip_offset=sim.frame.primary_grip_offset
	data.grip_goal=sim.frame.weapon_transform*sim.frame.primary_grip_offset
	data.task_hits=hit_ids.keys()
	data.canvas_size=get_viewport().get_visible_rect().size
	data.projection_size=optics.feed.size
	data.window_pixels=get_window().size
	data.panel_pixels=[]
	for i in 3:
		var plane:Transform3D=cabin.global_transform*cabin.get_screen_pose(i)
		var size_m:Vector2=cabin.get_screen_size(i)
		var corners=[]
		for xy in [Vector2(-.5,.5),Vector2(.5,.5),Vector2(.5,-.5),Vector2(-.5,-.5)]:
			var point:Vector3=plane*Vector3(xy.x*size_m.x,xy.y*size_m.y,0)
			corners.append(optics.eye.unproject_position(point))
		data.panel_pixels.append(corners)
	return data

func close_game()->void:
	if exited:return
	exited=true
	if sortie: sortie.close()
	proof.finish()
	get_tree().quit()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and ready_for_input:close_game()
