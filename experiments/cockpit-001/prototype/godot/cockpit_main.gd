# RX-93 cockpit prototype, main scene (V2-COCKPIT-001 / MiniMax M4).
#
#   godot --path . --scene res://cockpit.tscn -- [options]
#
#   --mode=run                      interactive
#   --mode=shots --out=<dir>        fixed screenshot set
#   --mode=record --out=<dir>       scripted operation capture (video frames + log)
#   --mode=mfd --out=<dir>          raw MFD page images
#
# Keys (interactive and scripted use the same input paths):
#   1 2 3 4   fixture state: NORMAL / ARM R 62% / ARM R 0% + unit lost / RECOVERED
#   Z X C     next page on the left / centre / right MFD
#   G         fault focus: pin the worst fault, or release the pin
#   hold F    release the mouse cursor for direct MFD / HUD clicking
#   Esc       release cursor, or release the fault pin
#   mouse     look around when the cursor is captured
#   P         toggle the body / hand proxy

extends Node3D

const Gfx := preload("res://gfx.gd")
const SimState := preload("res://sim_state.gd")
const MfdView := preload("res://mfd_view.gd")
const HudView := preload("res://hud_view.gd")
const Exterior := preload("res://exterior.gd")

# Blender output lives outside the Godot project root, so resolve it from the
# project directory at runtime. Both can be overridden on the command line.
var glb_path := ""
var layout_path := ""

var args := {}
var mode := "run"
var out_dir := ""
var sim: RefCounted
var layout: Dictionary
var cockpit: Node3D
var cam: Camera3D
var pano_views: Array = []      # [{vp, cam, ext, hud}]
var mfd_views := {}              # slot -> {vp, ctrl}
var proxy_nodes: Array = []
var look_yaw := 0.0
var look_pitch := 0.0
var f_held := false
var f_hold_time := 0.0
var frame := 0
var capture_queue: Array = []
var capture_index := 0
var record_frames: Array = []
var record_log: Array = []
var record_step := 0
var record_timer := 0.0
var caption := ""
var caption_time := 0.0
var overlay: Label


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	mode = args.get("mode", "run")
	out_dir = args.get("out", "user://")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var build_dir := ProjectSettings.globalize_path("res://").path_join("../blender/build")
	glb_path = args.get("glb", build_dir.path_join("cockpit.glb"))
	layout_path = args.get("layout", build_dir.path_join("layout.json"))
	var f := FileAccess.open(layout_path, FileAccess.READ)
	if f == null:
		push_error("cannot open layout: " + layout_path)
		get_tree().quit(1)
		return
	layout = JSON.parse_string(f.get_as_text())
	f.close()

	sim = SimState.new()
	sim.apply("NORMAL")

	_build_environment()
	_load_cockpit()
	_build_camera()
	_build_pano()
	_build_mfds()
	_build_overlay()

	if mode == "shots":
		_queue_shots()
	elif mode == "record":
		_start_record()
	elif mode == "mfd":
		_queue_mfd()


func _b2g(p: Array) -> Vector3:
	return Vector3(p[0], p[2], -p[1])


# ------------------------------------------------------------ scene build ---
func _build_environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.022, 0.028)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)

	var neutral: bool = args.get("light", "final") == "neutral"
	if neutral:
		# Neutral check: flat grey ambient plus one directional light, no colour
		# cast and no glow, so form and proportion can be judged on their own.
		e.ambient_light_color = Color(0.62, 0.63, 0.65)
		e.ambient_light_energy = 0.55
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-55, 35, 0)
		sun.light_energy = 0.55
		add_child(sun)
		return

	# Final cabin lighting. Dim on purpose: the screens must be the brightest
	# thing in the cabin, and no light sits close enough to a surface to blow it
	# out.
	e.ambient_light_color = Color(0.30, 0.36, 0.46)
	e.ambient_light_energy = 0.16
	e.glow_enabled = true
	e.glow_intensity = 0.22
	e.glow_bloom = 0.02
	var key := OmniLight3D.new()
	key.position = _b2g([0.0, 0.12, 1.62])
	key.light_color = Color(1.0, 0.86, 0.70)
	key.light_energy = 0.26
	key.omni_range = 3.2
	add_child(key)
	var fill := OmniLight3D.new()
	fill.position = _b2g([0.0, -0.30, 1.86])
	fill.light_color = Color(0.62, 0.78, 1.0)
	fill.light_energy = 0.16
	fill.omni_range = 3.2
	add_child(fill)
	for s in [1.0, -1.0]:
		var side := OmniLight3D.new()
		side.position = _b2g([s * 0.80, 0.15, 1.45])
		side.light_color = Color(0.45, 0.95, 0.65)
		side.light_energy = 0.07
		side.omni_range = 1.8
		add_child(side)


func _load_cockpit() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(glb_path, state) != OK:
		push_error("cannot load " + glb_path)
		get_tree().quit(1)
		return
	cockpit = doc.generate_scene(state)
	add_child(cockpit)
	for n in cockpit.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if nm.begins_with("Proxy_"):
			proxy_nodes.append(n)
		if nm.contains("_NODRV"):
			(n as Node3D).visible = false


func _build_camera() -> void:
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = float(layout["camera"]["fov_vertical_deg"])
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.02
	cam.far = 60.0
	_apply_look()


func _apply_look() -> void:
	var eye := _b2g(layout["eye"])
	var pitch := deg_to_rad(float(layout["camera"]["pitch_down_deg"]))
	cam.global_transform = Transform3D(Basis.IDENTITY, eye) \
		* Transform3D(Basis(Vector3.RIGHT, -pitch), Vector3.ZERO) \
		* Transform3D(Basis(Vector3.UP, -look_yaw), Vector3.ZERO) \
		* Transform3D(Basis(Vector3.RIGHT, look_pitch), Vector3.ZERO)


func _build_pano() -> void:
	# One SubViewport per live facet. Each camera sits at the head position and is
	# yawed to its facet azimuth, so the picture is continuous across the seams.
	var el_c := 0.0
	var facets: Array = layout["pano_facets"]["live"]
	for f in facets:
		var w: float = f["w"]
		var h: float = f["h"]
		var vp := SubViewport.new()
		vp.size = Vector2i(640, 640)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_2X
		# The exterior proxy has its own sun and environment and must not leak into
		# the cabin world: without an own world the SubViewport shares the parent
		# World3D, which puts the proxy body parts and the sun inside the cabin.
		vp.own_world_3d = true
		add_child(vp)
		var ext := Exterior.new()
		vp.add_child(ext)
		ext.build(sim)
		var c := Camera3D.new()
		vp.add_child(c)
		c.current = true
		c.keep_aspect = Camera3D.KEEP_HEIGHT
		c.fov = 2.0 * rad_to_deg(atan((h * 0.5) / float(layout["pano"]["radius"])))
		c.near = 0.3
		c.far = 6000.0
		var az := deg_to_rad(f["az_center"])
		var el := atan(((float(f["center"][2]) - float(layout["eye"][2]))) / float(layout["pano"]["radius"]))
		el_c = el
		c.global_transform = Transform3D(Basis.IDENTITY, Vector3.ZERO) \
			* Transform3D(Basis(Vector3.UP, -az), Vector3.ZERO) \
			* Transform3D(Basis(Vector3.RIGHT, el), Vector3.ZERO)
		# A HUD on every live facet. Each draws only the elements whose direction
		# falls inside its own azimuth span, so the overlay is continuous across
		# the seams instead of being confined to the centre panel.
		var hud := HudView.new()
		hud.setup(sim)
		hud.az_center = f["az_center"]
		hud.az_half = rad_to_deg(atan((w * 0.5) / float(layout["pano"]["radius"])))
		hud.el_center = rad_to_deg(el)
		hud.el_half = rad_to_deg(atan((h * 0.5) / float(layout["pano"]["radius"])))
		hud.is_center = absf(f["az_center"]) < 0.01
		hud.size = Vector2(vp.size)
		vp.add_child(hud)
		var node := _find_screen("Pano_%s_Screen" % _pano_tag(f["az_center"]))
		if node == null:
			print("SCREEN_NOT_FOUND Pano_%s_Screen" % _pano_tag(f["az_center"]))
		else:
			_apply_screen_material(node, vp.get_texture())
		pano_views.append({"vp": vp, "cam": c, "ext": ext, "hud": hud, "az": f["az_center"]})


func _pano_tag(az: float) -> String:
	if absf(az) < 0.01:
		return "F"
	return ("L%d" % abs(int(az))) if az < 0.0 else ("R%d" % int(az))


func _find_screen(nm: String) -> MeshInstance3D:
	for n in cockpit.find_children("*", "MeshInstance3D", true, false):
		if String(n.name) == nm:
			return n as MeshInstance3D
	return null


func _apply_screen_material(node: MeshInstance3D, tex: Texture2D) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear;
void fragment() { ALBEDO = texture(tex, UV).rgb; }
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", tex)
	node.material_override = m


func _build_mfds() -> void:
	var cfg := {
		"L": [["TAC", "COMMS", "LIFE"], {"TAC": "TACTICAL", "COMMS": "COMMS", "LIFE": "LIFE SUPP"}],
		"C": [["STATUS", "RADAR", "NAV"], {"STATUS": "MACHINE STATUS", "RADAR": "RADAR", "NAV": "NAV"}],
		"R": [["WEAPON", "ENGINEER", "REMOTE"], {"WEAPON": "WEAPON", "ENGINEER": "ENGINEER", "REMOTE": "REMOTE"}],
	}
	for slot in cfg:
		var f: Dictionary = layout["mfd"][{"L": "left", "C": "center", "R": "right"}[slot]]
		var w: float = f["w"]
		var h: float = f["h"]
		var vp := SubViewport.new()
		vp.size = Vector2i(int(round(500.0 * w / h)), 500)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.transparent_bg = false
		add_child(vp)
		var ctrl: MfdView = MfdView.new()
		ctrl.setup(sim, slot, cfg[slot][0], cfg[slot][1])
		ctrl.size = Vector2(vp.size)
		vp.add_child(ctrl)
		var node := _find_screen(f["name"] + "_Screen")
		if node == null:
			print("SCREEN_NOT_FOUND ", f["name"], "_Screen")
		else:
			_apply_screen_material(node, vp.get_texture())
		mfd_views[slot] = {"vp": vp, "ctrl": ctrl, "node": node}


func _build_overlay() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	overlay = Label.new()
	overlay.anchor_left = 0.0
	overlay.anchor_right = 1.0
	overlay.anchor_top = 1.0
	overlay.anchor_bottom = 1.0
	overlay.offset_left = 40.0
	overlay.offset_right = -40.0
	overlay.offset_top = -70.0
	overlay.offset_bottom = -20.0
	overlay.add_theme_font_override("font", Gfx.mono_font())
	overlay.add_theme_font_size_override("font_size", 22)
	overlay.add_theme_color_override("font_color", Color(0.95, 0.85, 0.35))
	overlay.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	overlay.add_theme_constant_override("outline_size", 6)
	cl.add_child(overlay)


func _set_caption(s: String) -> void:
	caption = s
	caption_time = 3.5
	overlay.text = s


# ------------------------------------------------------------------ input ---
func _unhandled_input(ev: InputEvent) -> void:
	if mode != "run":
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_1:
				_set_state("NORMAL")
			KEY_2:
				_set_state("ARM_R_62")
			KEY_3:
				_set_state("ARM_R_0_FUNNEL_LOST")
			KEY_4:
				_set_state("RECOVERED")
			KEY_Z:
				_cycle_page("L")
			KEY_X:
				_cycle_page("C")
			KEY_C:
				_cycle_page("R")
			KEY_G:
				_toggle_focus()
			KEY_P:
				_toggle_proxy()
			KEY_ESCAPE:
				if sim.cursor_mode:
					_set_cursor_mode(false)
				elif sim.focus_part != "":
					_release_focus()
	if ev is InputEventMouseMotion and not sim.cursor_mode:
		# Positive look_yaw turns right, so it must grow with the mouse.
		look_yaw = clampf(look_yaw + ev.relative.x * 0.0022, -1.2, 1.2)
		look_pitch = clampf(look_pitch - ev.relative.y * 0.0022, -0.6, 0.7)
		_apply_look()
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and sim.cursor_mode:
		_click(ev.position)


func _click(p: Vector2) -> void:
	# HUD focus ring on the forward facet
	for pv: Dictionary in pano_views:
		var h: HudView = pv["hud"]
		var part: String = h.ring_at(h.get_local_mouse_position())
		if part != "":
			_pin_focus(part)
			return
	# MFD soft keys and schematic parts, via a ray from the cursor
	var hit := _pick_mfd(p)
	if hit != "":
		var d: Dictionary = mfd_views[hit]
		var ctrl: MfdView = d["ctrl"]
		var lp := _screen_uv_to_local(d["node"], p, ctrl)
		var idx: int = ctrl.soft_key_at(lp)
		if idx >= 0:
			sim.page[hit] = idx
			sim.changed.emit()
			_set_caption("MFD-%s PAGE -> %s" % [hit, ctrl.page_titles[ctrl.current_page()]])
			return
		var fp: String = ctrl.fault_at(lp)
		if fp != "":
			_pin_focus(fp)
			return


func _pick_mfd(p: Vector2) -> String:
	var from := cam.project_ray_origin(p)
	var dir := cam.project_ray_normal(p)
	var best := ""
	var best_d := 1e9
	for slot in mfd_views:
		var node: MeshInstance3D = mfd_views[slot]["node"]
		var xf := node.global_transform
		var n := xf.basis.y.normalized()
		var c := xf.origin
		var denom := n.dot(dir)
		if absf(denom) < 1e-5:
			continue
		var t := n.dot(c - from) / denom
		if t <= 0.0 or t > best_d:
			continue
		var hit := from + dir * t
		var lp := xf.affine_inverse() * hit
		var f: Dictionary = layout["mfd"][{"L": "left", "C": "center", "R": "right"}[slot]]
		if absf(lp.x) <= float(f["w"]) * 0.5 and absf(lp.z) <= float(f["h"]) * 0.5:
			best = slot
			best_d = t
	return best


func _screen_uv_to_local(node: MeshInstance3D, p: Vector2, ctrl: Control) -> Vector2:
	var from := cam.project_ray_origin(p)
	var dir := cam.project_ray_normal(p)
	var xf := node.global_transform
	var n := xf.basis.y.normalized()
	var t := n.dot(xf.origin - from) / n.dot(dir)
	var lp := xf.affine_inverse() * (from + dir * t)
	var f: Dictionary = layout["mfd"][{"L": "left", "C": "center", "R": "right"}[
		"L" if node.name.begins_with("MFD_L") else ("C" if node.name.begins_with("MFD_C") else "R")]]
	var u := lp.x / float(f["w"]) + 0.5
	var v := 0.5 - lp.z / float(f["h"])
	return Vector2(u * ctrl.size.x, v * ctrl.size.y)


# ----------------------------------------------------------------- actions ---
func _set_state(s: String) -> void:
	var pinned: String = sim.focus_part
	sim.apply(s)
	if pinned != "" and sim.faults().has(pinned):
		# The pin holds while its component is still faulty, and the pinned screen
		# keeps its page. Only the fault clearing releases it.
		pass
	else:
		if pinned != "":
			_release_focus()
		for slot in sim.page:
			sim.page[slot] = 0
		sim.focus_part = ""
		sim.focus_prev_page = -1
		sim.focus_screen = ""
	for pv in pano_views:
		(pv["ext"] as Exterior).set_damage("ARM_R", sim.health["ARM_R"])
		(pv["ext"] as Exterior).set_damage("SHIELD", sim.health["SHIELD"])
	_set_caption("FIXTURE STATE -> %s" % sim.state_label())


func _cycle_page(slot: String) -> void:
	var d: Dictionary = mfd_views[slot]
	var ctrl: MfdView = d["ctrl"]
	sim.page[slot] = (int(sim.page[slot]) + 1) % ctrl.pages.size()
	_set_caption("MFD-%s PAGE -> %s" % [slot, ctrl.page_titles[ctrl.current_page()]])


func _toggle_focus() -> void:
	if sim.focus_part != "":
		_release_focus()
		return
	var fl: Array = sim.faults()
	if fl.is_empty():
		_set_caption("FAULT FOCUS: NO ACTIVE FAULT")
		return
	_pin_focus(fl[0])


func _pin_focus(part: String) -> void:
	# Original interaction: pin the fault to the side MFD on the same side as the
	# limb, leaving the centre screen (attitude / radar) untouched.
	var slot := "R" if part in ["ARM_R", "LEG_R", "BACKPACK"] else "L"
	if part in ["HEAD", "TORSO"]:
		slot = "C"
	var ctrl: MfdView = mfd_views[slot]["ctrl"]
	sim.focus_prev_page = sim.page[slot]
	sim.focus_screen = slot
	sim.focus_part = part
	var idx: int = ctrl.pages.find("ENGINEER") if slot == "R" else ctrl.pages.find("LIFE")
	if slot == "C":
		idx = ctrl.pages.find("STATUS")
	if idx >= 0:
		sim.page[slot] = idx
	_set_caption("FAULT FOCUS PINNED: %s -> MFD-%s  (G / ESC RELEASE)" % [Gfx.PART_LABEL[part], slot])


func _release_focus() -> void:
	if sim.focus_screen != "" and sim.focus_prev_page >= 0:
		sim.page[sim.focus_screen] = sim.focus_prev_page
	_set_caption("FAULT FOCUS RELEASED - MFD-%s PAGE RESTORED" % sim.focus_screen)
	sim.focus_part = ""
	sim.focus_prev_page = -1
	sim.focus_screen = ""


func _set_cursor_mode(on: bool) -> void:
	sim.cursor_mode = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	_set_caption("CURSOR FREE - CLICK MFD SOFT KEYS OR THE FAULT RING" if on else "CURSOR CAPTURED")


func _toggle_proxy() -> void:
	for n in proxy_nodes:
		(n as Node3D).visible = not (n as Node3D).visible
	_set_caption("BODY / HAND PROXY TOGGLED")


# ---------------------------------------------------------------- process ---
func _process(delta: float) -> void:
	frame += 1
	sim.time += delta
	sim.heading = fmod(sim.heading + delta * 2.0, 360.0)
	sim.speed = 180.0 + 40.0 * sin(sim.time * 0.7)
	sim.g_load = 1.0 + 0.6 * maxf(0.0, sin(sim.time * 0.9))
	if caption_time > 0.0:
		caption_time -= delta
		if caption_time <= 0.0:
			overlay.text = ""

	if mode == "run":
		if Input.is_key_pressed(KEY_F):
			f_hold_time += delta
			if f_hold_time > 0.45 and not sim.cursor_mode:
				_set_cursor_mode(true)
		else:
			f_hold_time = 0.0
			if sim.cursor_mode and f_held:
				_set_cursor_mode(false)
		f_held = Input.is_key_pressed(KEY_F)

	if mode == "shots" or mode == "mfd":
		_run_capture()
	elif mode == "record":
		_run_record(delta)


# --------------------------------------------------------------- capture ----
func _queue_shots() -> void:
	capture_queue = [
		{"name": "driver-normal", "state": "NORMAL", "yaw": 0.0, "pitch": 0.0, "caption": ""},
		{"name": "driver-fault", "state": "ARM_R_0_FUNNEL_LOST", "yaw": 0.0, "pitch": 0.0, "caption": ""},
		{"name": "driver-arm62", "state": "ARM_R_62", "yaw": 0.0, "pitch": 0.0, "caption": ""},
		{"name": "driver-fault-pinned", "state": "ARM_R_0_FUNNEL_LOST", "yaw": 0.0, "pitch": 0.0,
			"pin": "ARM_R", "caption": ""},
		{"name": "driver-normal-nohud", "state": "NORMAL", "yaw": 0.0, "pitch": 0.0, "caption": "", "nohud": true},
		{"name": "driver-look-right", "state": "NORMAL", "yaw": 0.75, "pitch": -0.05, "caption": ""},
		{"name": "driver-look-down", "state": "NORMAL", "yaw": 0.0, "pitch": -0.55, "caption": ""},
		{"name": "driver-look-left", "state": "NORMAL", "yaw": -0.85, "pitch": -0.05, "caption": ""},
	]
	_apply_shot(capture_queue[0])


func _queue_mfd() -> void:
	capture_queue = [
		{"name": "mfd-C-status", "state": "NORMAL", "slot": "C", "page": 0},
		{"name": "mfd-C-radar", "state": "NORMAL", "slot": "C", "page": 1},
		{"name": "mfd-C-nav", "state": "NORMAL", "slot": "C", "page": 2},
		{"name": "mfd-R-weapon", "state": "NORMAL", "slot": "R", "page": 0},
		{"name": "mfd-R-engineer", "state": "ARM_R_0_FUNNEL_LOST", "slot": "R", "page": 1, "pin": "ARM_R"},
		{"name": "mfd-R-remote", "state": "ARM_R_0_FUNNEL_LOST", "slot": "R", "page": 2},
		{"name": "mfd-L-tac", "state": "NORMAL", "slot": "L", "page": 0},
		{"name": "mfd-L-comms", "state": "NORMAL", "slot": "L", "page": 1},
		{"name": "mfd-L-life", "state": "NORMAL", "slot": "L", "page": 2},
		{"name": "mfd-C-status-fault", "state": "ARM_R_0_FUNNEL_LOST", "slot": "C", "page": 0},
		{"name": "mfd-R-weapon-fault", "state": "ARM_R_62", "slot": "R", "page": 0},
	]
	_apply_shot(capture_queue[0])


func _apply_shot(s: Dictionary) -> void:
	_set_state(s.get("state", "NORMAL"))
	for slot in sim.page:
		sim.page[slot] = 0
	if s.has("slot"):
		sim.page[s["slot"]] = s["page"]
	if s.has("pin"):
		_pin_focus(s["pin"])
	look_yaw = s.get("yaw", 0.0)
	look_pitch = s.get("pitch", 0.0)
	_apply_look()
	for pv: Dictionary in pano_views:
		(pv["hud"] as HudView).visible = not s.get("nohud", false)
	overlay.text = s.get("caption", "")


func _run_capture() -> void:
	# Apply a shot, let it render for a while, then save. Saving in the same
	# frame as the apply would capture the previous shot's picture.
	if capture_index >= capture_queue.size():
		get_tree().quit()
		return
	if frame == 1:
		_apply_shot(capture_queue[capture_index])
		return
	if frame < 14:
		return
	var s: Dictionary = capture_queue[capture_index]
	var img := get_viewport().get_texture().get_image()
	if mode == "mfd":
		var d: Dictionary = mfd_views[s["slot"]]
		img = (d["vp"] as SubViewport).get_texture().get_image()
	img.save_png(out_dir.path_join(s["name"] + ".png"))
	print("SHOT ", s["name"])
	frame = 0
	capture_index += 1


# ---------------------------------------------------------------- record ----
# Scripted operation. Every action goes through the same functions the keyboard
# and mouse handlers call, and each step is logged with its frame number.
func _start_record() -> void:
	record_log.append({"step": 0, "action": "start", "state": "NORMAL"})
	_set_state("NORMAL")
	for slot in sim.page:
		sim.page[slot] = 0
	record_step = 0
	record_timer = 0.0


func _run_record(delta: float) -> void:
	record_timer += delta
	# Frames are written as they are produced: holding a full 1920x1080 image per
	# frame in memory would need several gigabytes for a 20 s take. When the run
	# is driven by --write-movie the engine already records every frame, so the
	# PNG sequence is skipped with --frames=0.
	record_frames.append(null)
	if args.get("frames", "1") == "1":
		var dir := out_dir.path_join("frames")
		DirAccess.make_dir_recursive_absolute(dir)
		get_viewport().get_texture().get_image().save_png(dir.path_join("f%05d.png" % (record_frames.size() - 1)))
	var script := [
		[1.0, "observe", "LOOK AROUND: TURN RIGHT 40 DEG"],
		[1.6, "look", 0.70, -0.05],
		[1.2, "look", 0.0, 0.0],
		[1.0, "page", "C", "CENTRE MFD -> RADAR"],
		[1.4, "page", "R", "RIGHT MFD -> ENGINEER"],
		[1.2, "page", "R", "RIGHT MFD -> REMOTE UNITS"],
		[1.2, "page", "L", "LEFT MFD -> COMMS"],
		[1.0, "page", "L", "LEFT MFD -> TACTICAL"],
		[1.2, "state", "ARM_R_62", "FAULT: RIGHT ARM 62%"],
		[1.6, "focus", "", "PRESS G: PIN THE FAULT TO THE RIGHT MFD"],
		[1.4, "state", "ARM_R_0_FUNNEL_LOST", "FAULT: RIGHT ARM 0% + REMOTE UNIT 4 LOST"],
		[1.8, "observe", "PIN HOLDS ON MFD-R - CENTRE SCREEN NOT TOUCHED"],
		[1.6, "focus", "", "PRESS G AGAIN: RELEASE PIN, PAGE RESTORED"],
		[1.4, "state", "RECOVERED", "RECOVERED: ALL COMPONENTS NOMINAL"],
		[1.6, "end", "", ""],
	]
	if record_step < script.size():
		var s: Array = script[record_step]
		if record_timer >= float(s[0]):
			record_timer = 0.0
			_do_record_step(s)
			record_step += 1
	if record_step >= script.size():
		_finish_record()


func _do_record_step(s: Array) -> void:
	match s[1]:
		"observe":
			_set_caption(s[2])
		"look":
			look_yaw = s[2]
			look_pitch = s[3]
			_apply_look()
			_set_caption("MOUSE LOOK")
		"page":
			_cycle_page(s[2])
			overlay.text = s[3]
		"state":
			_set_state(s[2])
			overlay.text = s[3]
		"focus":
			_toggle_focus()
		"end":
			overlay.text = ""
	record_log.append({"step": record_step, "action": s[1], "arg": str(s[2]) if s.size() > 2 else "",
		"frame": record_frames.size(), "state": sim.state_name,
		"pages": "%s/%s/%s" % [sim.page["L"], sim.page["C"], sim.page["R"]],
		"focus": sim.focus_part})


func _finish_record() -> void:
	var f := FileAccess.open(out_dir.path_join("record_log.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(record_log, "\t"))
	f.close()
	print("RECORD_DONE frames=", record_frames.size())
	get_tree().quit()
