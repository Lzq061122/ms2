extends Node3D

signal device_event(kind: String)
signal fault_cue(id: String, state: String)

const SURFACE = preload("res://integration/avionics/screen_surface.gd")
const FACE = preload("res://integration/avionics/face.gd")
const OVERLAY = preload("res://integration/avionics/overlay.gd")
enum Page { AIRFRAME, PLOT, WEAPON, FLIGHT }
const PAGE_NAMES := ["AIRFRAME", "TRACK PLOT", "BEAM CONTROL", "FLIGHT"]
const TABS := ["SYS", "PLOT", "WPN", "FLT"]
const PREVIEW_SECONDS := .30
const PREVIEW_DEGREES := 4.5

var cabin: Node3D
var sim
var eye: Camera3D
var outside: Camera3D
var sensor_in_cabin := Basis.IDENTITY
var zoom := 1.0

func display_ray(lens: Vector3) -> Vector3:
	return sensor_in_cabin * Vector3(lens.x*zoom,lens.y*zoom,lens.z)

func world_ray_from_glass(direction: Vector3) -> Vector3:
	var ray := sensor_in_cabin.transposed() * direction
	return outside.global_basis * Vector3(ray.x,ray.y,ray.z*zoom).normalized()

var alert_book := {}
var alert_quiet_until := 0.0
var alert_tones := 0
var panels: Array = []
var panel_keys: StaticBody3D
var overlay: Control
var state: Dictionary = {}
var pages: Array = [Page.PLOT,Page.AIRFRAME,Page.WEAPON]
var rows: Array = [[0,0,0,0],[0,0,0,0],[0,0,0,0]]
var detail: Array = [false,false,false]
var focus_slot := 1
var borrowed := false
var loan_type := ""
var preview := ""
var id_held := false
var pointer_active := false
var pending_touch: Dictionary = {}
var assists_enabled := true
var cockpit_visible := true
var message := ""
var message_age := 0.0
var preview_age := 0.0
var touch_age := 0.0
var sample_clock := 0.0
var last_touch_uv := Vector2(-1,-1)
var last_touch_slot := -1
var contact_count := 0

func configure(cabin_node: Node3D, simulation, camera: Camera3D) -> void:
	cabin = cabin_node
	sim = simulation
	eye = camera
	for i in 3:
		var surface = SURFACE.new()
		surface.name = "Glass" + str(i)
		add_child(surface)
		surface.global_transform = cabin.global_transform * cabin.get_screen_pose(i)
		var face := FACE.new()
		face.deck = self
		face.slot = i
		surface.build(i,cabin.get_screen_size(i),face)
		panels.append(surface)
	if cabin.has_method("get_button_pose"):
		panel_keys = StaticBody3D.new()
		panel_keys.collision_layer = SURFACE.SCREEN_MASK
		panel_keys.collision_mask = 0
		add_child(panel_keys)
		panel_keys.global_transform = cabin.global_transform * cabin.get_button_pose()
		var button := BoxShape3D.new()
		var size_m: Vector2 = cabin.get_button_size()
		button.size = Vector3(size_m.x,size_m.y,.004)
		var collider := CollisionShape3D.new()
		collider.shape = button
		panel_keys.add_child(collider)
	cabin.contacted.connect(_on_contact)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	overlay = preload("res://integration/avionics/flight_hud.gd").new() if sim.ms_ifcs else OVERLAY.new()
	overlay.deck = self
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state = sim.telemetry()

func set_world_camera(camera: Camera3D) -> void:
	outside = camera

func set_cockpit_visible(on: bool) -> void:
	cockpit_visible = on
	if is_instance_valid(overlay):
		overlay.visible = on
	if not on:
		cancel_modes()

func _process(delta: float) -> void:
	if sim == null:
		return
	state = sim.telemetry()
	update_alerts(state, cockpit_visible and get_window().has_focus())
	if not cockpit_visible:
		return
	if not preview.is_empty():
		preview_age += delta
		if sight_id() != preview:
			_end_preview(false)
	if not pending_touch.is_empty():
		touch_age += delta
		if touch_age > 1.1:
			_cancel_touch()
			notice("TOUCH OUT OF REACH","reject")
	message_age = maxf(0,message_age-delta)
	sample_clock += delta
	if sample_clock >= .0625:
		sample_clock = 0
		for panel in panels:
			panel.ink.queue_redraw()
	overlay.queue_redraw()

func notice(note: String, sound := "") -> void:
	message = note
	message_age = 1.35
	if not sound.is_empty():
		device_event.emit(sound)
	for panel in panels:
		panel.ink.queue_redraw()

func contact_by_id(id: String) -> Dictionary:
	for c in state.get("contacts",[]):
		if c.id == id:
			return c
	return {}

func sight_id() -> String:
	if not is_instance_valid(outside) or not sight_clear():
		return ""
	var min_dot := cos(deg_to_rad(PREVIEW_DEGREES))
	var result := ""
	var sight_axis := world_ray_from_glass(-eye.global_basis.z)
	for c in state.get("contacts",[]):
		if c.state != "LIVE" or c.position == null:
			continue
		var dir := outside.global_position.direction_to(c.position)
		if not inside_optic(c.position):
			continue
		var dot := sight_axis.dot(dir)
		if dot > min_dot:
			min_dot = dot
			result = c.id
	return result

func inside_optic(point: Vector3) -> bool:
	if outside.is_position_behind(point):
		return false
	return outside.get_viewport().get_visible_rect().has_point(outside.unproject_position(point))

func looking_at_signal() -> bool:
	if not is_instance_valid(outside):
		return false
	var cabin_ray := -eye.global_basis.z
	var world_ray := world_ray_from_glass(cabin_ray)
	return inside_optic(outside.global_position + world_ray * 50.0)

func sight_clear() -> bool:
	return is_instance_valid(overlay) and looking_at_signal() and overlay.size.y*.5 < overlay.windshield_limit()-12

func _end_preview(commit: bool) -> void:
	var id := preview
	preview = ""
	if id.is_empty():
		return
	if commit and preview_age >= PREVIEW_SECONDS and sight_id() == id:
		assign_id(id)
	else:
		notice("ID CHECK CANCELED","cancel")
	preview_age = 0.0

func assign_id(id: String) -> void:
	state = sim.telemetry()
	var c := contact_by_id(id)
	if not id.is_empty() and c.get("state","LOST") != "LIVE":
		notice("REJECTED   " + id + " / " + str(c.get("state","LOST")),"reject")
		return
	sim.set_reference(id)
	state = sim.telemetry()
	if str(state.get("reference_id","")) == id:
		notice("REFERENCE CLEARED" if id.is_empty() else "ASSIGNED   " + id,"accept")
	else:
		notice("REFERENCE REJECTED   " + id,"reject")

func _end_loan() -> void:
	if borrowed:
		borrowed = false
		loan_type = ""
		device_event.emit("return")

func _cancel_touch() -> void:
	if not pending_touch.is_empty():
		pending_touch.clear()
		if cabin.has_method("cancel_touch"):
			cabin.cancel_touch()

func cancel_modes() -> void:
	_end_loan()
	_end_preview(false)
	_cancel_touch()
	pointer_active = false
	id_held = false

func active_faults() -> Array:
	var result: Array = alert_book.values()
	result.sort_custom(func(a,b): return a.priority > b.priority if a.priority != b.priority else a.id < b.id)
	return result

func update_alerts(sample: Dictionary, audible: bool) -> void:
	var now := float(sample.get("sim_time",0.0))
	for part in sample.get("components",[]):
		var id: String = part.id
		var status: String = part.get("state","UNKNOWN")
		if status == "OK":
			if alert_book.erase(id):
				notice(str(part.name).to_upper()+"   /   RESTORED")
			continue
		var rank := 3 if status == "OFFLINE" else (2 if status == "LIMIT" else 1)
		var previous: Dictionary = alert_book.get(id,{})
		var new_alert := previous.is_empty() or rank > int(previous.get("priority",0))
		var entry: Dictionary = part.duplicate()
		entry.state = status
		entry.priority = rank
		entry.acknowledged = false if new_alert else previous.acknowledged
		entry.pending_tone = true if new_alert else previous.pending_tone
		alert_book[id] = entry
	if audible and now >= alert_quiet_until:
		for entry in active_faults():
			if entry.pending_tone and not entry.acknowledged:
				entry.pending_tone = false
				alert_quiet_until = now + 1.3
				alert_tones += 1
				fault_cue.emit(entry.id, entry.state)
				device_event.emit("fault")
				break

func acknowledge_alert() -> void:
	for entry in active_faults():
		if not entry.acknowledged:
			entry.acknowledged = true
			entry.pending_tone = false
			notice(str(entry.name).to_upper()+"   /   ACKNOWLEDGED")
			return

func alert_details(part: Dictionary) -> Array:
	if sim.fleet and sim.fleet.active:
		match str(part.id):
			"thruster":return ["PORT DRIVE DAMAGED","LESS FWD THRUST","RETURN FOR SERVICE"]
			"arm":return ["ARM DAMAGED","AIM ARC REDUCED","RETURN FOR SERVICE"]
			"hull":return ["ARMOR BREACHED","CORE EXPOSED","BREAK CONTACT"]
			"sensor":return ["NO PHYSICAL SHIELD","PORT SIDE EXPOSED","RETURN FOR SERVICE"]
	match [str(part.id),str(part.state)]:
		["thruster","LIMIT"]: return ["TRAINING LIMIT / F5", "LESS FWD THRUST", "F7 RESTORE"]
		["arm","LIMIT"]: return ["TRAINING LIMIT / F6", "AIM ARC REDUCED", "F7 RESTORE"]
		["sensor","OFFLINE"]: return ["RANGE RELAY / F9", "KITE-7 DATA LOST", "F9 RECONNECT"]
	return ["CAUSE UNKNOWN","EFFECT UNKNOWN","CHECK TELEMETRY"]

func option_count(slot: int) -> int:
	match pages[slot]:
		Page.AIRFRAME: return state.get("components",[]).size()
		Page.PLOT: return state.get("contacts",[]).size()
		Page.WEAPON: return 1
	return 0

func selected_index(slot: int) -> int:
	return clampi(rows[slot][pages[slot]],0,maxi(0,option_count(slot)-1))

func select_page(slot: int, page: int) -> void:
	pages[slot] = page
	detail[slot] = false
	focus_slot = slot
	panels[slot].ink.queue_redraw()

func set_row(slot: int, index: int) -> void:
	rows[slot][pages[slot]] = clampi(index,0,maxi(0,option_count(slot)-1))
	if message.begins_with("REJECTED"):
		message_age = 0
	panels[slot].ink.queue_redraw()

func activate_row(slot: int, captured_id := "") -> void:
	var idx := selected_index(slot)
	match pages[slot]:
		Page.AIRFRAME:
			if option_count(slot):
				detail[slot] = not detail[slot]
		Page.PLOT:
			if not captured_id.is_empty():
				assign_id(captured_id)
			elif option_count(slot):
				assign_id(state.contacts[idx].id)
		Page.WEAPON:
			sim.cycle_weapon()
			state = sim.telemetry()
			notice("BEAM MODE   "+str(state.weapon_mode),"accept")

func handle_key(keycode: int, pressed: bool) -> bool:
	if not cockpit_visible or sim == null:
		return false
	if keycode == KEY_B:
		if pressed:
			acknowledge_alert()
		return true
	if keycode == KEY_F:
		cancel_modes()
		pointer_active = pressed
		return true
	if keycode == KEY_ESCAPE:
		cancel_modes()
		return false
	if keycode == KEY_F8 and pressed:
		cancel_modes()
		assists_enabled = not assists_enabled
		notice("V / Y SHORTCUTS   " + ("ON" if assists_enabled else "OFF"))
		return true
	if keycode == KEY_V:
		if not pressed:
			_end_loan()
		elif assists_enabled and not borrowed and not id_held and not pointer_active and pending_touch.is_empty():
			state = sim.telemetry()
			borrowed = true
			loan_type = "STATUS" if active_faults().is_empty() else "FAULTS"
			device_event.emit("borrow")
		return true
	if keycode == KEY_Y:
		if not pressed:
			_end_preview(true)
			id_held = false
		elif assists_enabled and not borrowed and not pointer_active and pending_touch.is_empty() and not id_held:
			id_held = true
			state = sim.telemetry()
			preview = sight_id()
			preview_age = 0.0
			if preview.is_empty():
				if not looking_at_signal():
					notice("OUTSIDE HEAD OPTIC   /   LOOK FORWARD","reject")
				else:
					notice("NO LIVE ID ON SIGHT" if sight_clear() else "LOOK ABOVE CONSOLE   /   RETRY Y","reject")
		return true
	var commands := [KEY_Z,KEY_0,KEY_C,KEY_1,KEY_2,KEY_3,KEY_4,KEY_UP,KEY_DOWN,KEY_ENTER,KEY_KP_ENTER,KEY_BACKSPACE,KEY_DELETE,KEY_R]
	if not keycode in commands:
		return false
	if not pressed or borrowed or id_held or pointer_active or not pending_touch.is_empty():
		return true
	state = sim.telemetry()
	match keycode:
		KEY_Z: focus_slot = 0
		KEY_0: focus_slot = 1
		KEY_C: focus_slot = 2
		KEY_1,KEY_2,KEY_3,KEY_4: select_page(focus_slot,keycode-KEY_1)
		KEY_UP,KEY_DOWN:
			if not detail[focus_slot] and option_count(focus_slot):
				var step := -1 if keycode == KEY_UP else 1
				set_row(focus_slot,posmod(selected_index(focus_slot)+step,option_count(focus_slot)))
		KEY_ENTER,KEY_KP_ENTER: activate_row(focus_slot)
		KEY_BACKSPACE: detail[focus_slot] = false
		KEY_DELETE: assign_id("")
		KEY_R:
			var next := (int(pages[focus_slot])+1)%4
			var uv := Vector2((next+.5)/4.0,.92)
			_request_touch(focus_slot,uv,panels[focus_slot].world_at(uv))
	return true

func pointer_press(pos: Vector2) -> bool:
	if not pointer_active or not pending_touch.is_empty() or not is_instance_valid(eye):
		return false
	var start := eye.project_ray_origin(pos)
	var ray := eye.project_ray_normal(pos)
	var query := PhysicsRayQueryParameters3D.create(start,start+ray*3.0,SURFACE.SCREEN_MASK)
	var hit := eye.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	if panel_keys != null and hit.collider == panel_keys:
		var next := (int(pages[1])+1)%4
		return _request_touch(1,Vector2((next+.5)/4.0,.92),hit.position)
	if hit.collider not in panels:
		return false
	var surface = hit.collider
	return _request_touch(surface.slot,surface.uv_at(hit.position),hit.position)

func _request_touch(slot: int, uv: Vector2, world_point: Vector3) -> bool:
	var command: Dictionary = panels[slot].ink.hit_command(uv)
	if command.is_empty():
		return false
	pending_touch = {"slot":slot,"uv":uv,"command":command,"page":pages[slot]}
	touch_age = 0
	if not cabin.touch(cabin.to_local(world_point)):
		pending_touch.clear()
		notice("CONTROL OUT OF REACH","reject")
		return false
	return true

func _on_contact() -> void:
	if pending_touch.is_empty():
		return
	var action := pending_touch.duplicate()
	pending_touch.clear()
	var slot: int = action.slot
	if not cockpit_visible or pages[slot] != action.page:
		return
	focus_slot = slot
	last_touch_uv = action.uv
	last_touch_slot = slot
	contact_count += 1
	device_event.emit("touch")
	var cmd: Dictionary = action.command
	match cmd.kind:
		"page": select_page(slot,cmd.index)
		"back": detail[slot] = false
		"row":
			set_row(slot,cmd.index)
			activate_row(slot,cmd.get("id",""))
		"focus": pass
	panels[slot].ink.queue_redraw()

func diagnostics() -> Dictionary:
	var projection: Dictionary = overlay.aim_solution(state) if cockpit_visible else {}
	# Use native-frame pixels or null in serialized diagnostics; never JSON-encode INF.
	projection.erase("actual")
	projection.erase("request")
	return {"flight_hud":overlay.readings if sim.ms_ifcs else {},"aim_projection":projection,"alerts":active_faults(),"alert_tones":alert_tones,"focus":focus_slot,"pages":pages.duplicate(),"rows":rows.duplicate(true),"detail":detail.duplicate(),"borrowed":borrowed,"loan_type":loan_type,"preview":preview,"id_held":id_held,"sight_id":sight_id(),"preview_age":preview_age,"pointer_active":pointer_active,"pending_touch":not pending_touch.is_empty(),"contact_count":contact_count,"last_touch_slot":last_touch_slot,"last_touch_uv":last_touch_uv,"assists_enabled":assists_enabled,"message":message if message_age>0 else ""}
