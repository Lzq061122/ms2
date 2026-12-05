extends Node3D

const Simulation = preload("res://integration/sim/simulation.gd")
const Cabin = preload("res://integration/cabin/cabin.gd")
const Avionics = preload("res://integration/avionics/avionics.gd")
const Optics = preload("res://integration/optics.gd")
const Card = preload("res://integration/flight_card.gd")
const Recorder = preload("res://integration/flight_proof.gd")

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
var discard_motion := false
var ready_for_input := false
var inspection_index := 0
var hit_ids := {}
var exited := false
var next_servo := 0.0
var flight_move := Vector3.ZERO
var flight_turn := Vector3.ZERO
var intent_brake := false
var view_index := 0
var strategy_notice_until := 0.0
var last_mouse_delta := Vector2.ZERO
const DIAGNOSTIC_VIEWS := ["","head","arm"]
const INSPECTIONS := ["","side","hands","pedals","front","top"]
const AIM_SCALE := 0.0017

func _ready() -> void:
	add_child(optics)
	optics.feed.add_child(sim)
	add_child(cabin)
	cabin.add_child(av)
	av.configure(cabin,sim,optics.eye)
	av.set_world_camera(optics.sensor)
	add_child(sound)
	add_child(guide)
	add_child(proof)
	proof.start(self)
	sim.sim_event.connect(sim_event)
	av.device_event.connect(device_event)
	get_window().focus_exited.connect(focus_lost)
	get_window().focus_entered.connect(reset_pointer)
	get_tree().auto_accept_quit=false
	optics.step(sim,cabin,0.0)
	reset_pointer()
	ready_for_input=true

func reset_pointer() -> void:
	var visible_cursor:bool = av.pointer_active or guide.paused_card
	var mode := Input.MOUSE_MODE_VISIBLE if visible_cursor else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != mode and DisplayServer.get_name()!="headless":
		Input.mouse_mode=mode
		discard_motion=true

func clear_inputs() -> void:
	held.clear()
	device_keys.clear()
	sim.cancel_trigger()
	look=false
	wrist=Vector2.ZERO
	flight_move=Vector3.ZERO
	flight_turn=Vector3.ZERO
	intent_brake=false
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
	av.cancel_modes()
	cabin.cancel_touch()

func focus_lost() -> void:
	if not ready_for_input:return
	clear_inputs()
	discard_motion=true
	proof.event("focus_lost")
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func sim_event(kind:String,data:Dictionary) -> void:
	match kind:
		"shot":sound.event("fire")
		"hit":
			sound.event("impact")
			hit_ids[data.id]=true
		"mode":sound.event("mode")
	proof.event(kind,data)

func device_event(kind:String) -> void:
	match kind:
		"touch","return","cancel":sound.event("tap")
		"accept","borrow":sound.event("confirm")
		"reject":sound.event("reject")
		"fault":sound.event("fault")
	proof.event("av_"+kind)

func switch_view(external:bool,inspection:String="",diagnostic:String="") -> void:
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
	if not ready_for_input or exited:return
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
		var inside:bool=not optics.chasing and optics.inspection=="" and optics.diagnostic==""
		if k==KEY_G:
			if event.pressed and optics.inspection=="" and device_keys.is_empty() and not (av.pointer_active or av.borrowed or av.id_held):
				sim.toggle_pointer_mode()
			return
		if inside and event.pressed and (k==KEY_F or (av.assists_enabled and k in [KEY_Y,KEY_V])):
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
	elif event is InputEventMouseButton:
		proof.event("button",{"button":event.button_index,"down":event.pressed,"pixel":event.position})
		if guide.paused_card:return
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if event.pressed:sim.cancel_trigger()
			look=event.pressed and not av.pointer_active and optics.inspection==""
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
		if optics.inspection!="" or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return
		if look:
			var change := -movement*0.003
			if optics.chasing:
				optics.chase_orbit.x=wrapf(optics.chase_orbit.x+change.x,-PI,PI)
				optics.chase_orbit.y=clampf(optics.chase_orbit.y-change.y,-1.25,1.25)
			else:
				optics.looking.x=wrapf(optics.looking.x+change.x,-PI,PI)
				optics.looking.y=clampf(optics.looking.y+change.y,-1.22,1.46)
		elif device_keys.is_empty() and not av.id_held and not av.borrowed:
			adjust_aim(-movement*AIM_SCALE)

func axis(positive:int,negative:int)->float:
	return float(held.has(positive))-float(held.has(negative))

func adjust_aim(change:Vector2) -> void:
	if change.length_squared()<0.00000001:return
	sim.apply_pointer(change)
	wrist=(change*65.).limit_length(1.)
	if sim.sim_time>=next_servo:
		sound.event("aim")
		next_servo=sim.sim_time+.68

func _physics_process(delta:float)->void:
	if not ready_for_input:return
	flight_move=Vector3(axis(KEY_D,KEY_A),axis(KEY_SPACE,KEY_CTRL),axis(KEY_S,KEY_W)).limit_length()
	flight_turn=Vector3(axis(KEY_PAGEUP,KEY_PAGEDOWN),axis(KEY_LEFT,KEY_RIGHT),axis(KEY_Q,KEY_E)).limit_length()
	intent_brake=held.has(KEY_SHIFT)
	if look and optics.chasing:
		optics.chase_orbit.x=wrapf(optics.chase_orbit.x+axis(KEY_J,KEY_L)*delta*.85,-PI,PI)
		optics.chase_orbit.y=clampf(optics.chase_orbit.y+axis(KEY_I,KEY_K)*delta*.62,-1.25,1.25)
	elif look:
		optics.looking.x=wrapf(optics.looking.x+axis(KEY_J,KEY_L)*delta*.62,-PI,PI)
		optics.looking.y=clampf(optics.looking.y+axis(KEY_I,KEY_K)*delta*.62,-1.22,1.46)
	if device_keys.is_empty() and not av.pointer_active and not look and not av.id_held and not guide.paused_card and not av.borrowed:
		adjust_aim(Vector2(axis(KEY_J,KEY_L),axis(KEY_I,KEY_K))*delta*.46)
	sim.set_controls(flight_move,flight_turn,intent_brake)
	var state:Dictionary=sim.telemetry()
	var stick_turn:=flight_turn+Vector3(wrist.y,wrist.x,0.)
	cabin.drive_pose(flight_move,stick_turn.limit_length(),state.local_acceleration,intent_brake,delta)
	wrist=wrist.move_toward(Vector2.ZERO,delta*4.5)
	sound.step(delta,state.thrust,state.braking,not optics.chasing)

func _process(delta:float)->void:
	if not ready_for_input:return
	var now_minimized := get_window().mode==Window.MODE_MINIMIZED
	if now_minimized and not minimized:focus_lost()
	minimized=now_minimized
	if not look:
		optics.looking=optics.looking.lerp(Vector2.ZERO,1.-exp(-delta*9.))
	optics.step(sim,cabin,delta)
	av.sensor_in_cabin=optics.sensor_in_cabin
	var task: String
	if not hit_ids.has("SILT-2"):task="训练 1 / 2   命中固定靶 SILT-2"
	elif not hit_ids.has("KITE-7"):task="训练 2 / 2   命中移动靶 KITE-7"
	else:task="两靶已命中   /   自由机动"
	var mode_label: String = "独立枪口" if sim.independent_gun else "常规随视"
	guide.tag.text=mode_label+"   ·   G 切换    H 操作卡      "+task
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
	data.sound=sound.diagnostics()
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
	proof.finish()
	get_tree().quit()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and ready_for_input:close_game()
