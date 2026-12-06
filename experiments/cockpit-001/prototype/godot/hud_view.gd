# HUD overlay drawn on the forward surround facet (V2-COCKPIT-001 / MiniMax M4).
# The HUD lives inside the external picture, as it does on the real machine, and
# deliberately carries only what is needed immediately: aim, attitude, G, the
# nearest tracked contact, weapon readiness, and the fault focus ring.
# Anything that needs reading stays on the MFDs.

extends Control

const Gfx := preload("res://gfx.gd")

var sim: RefCounted
var font: Font
var ring_rects: Dictionary = {}     # part id -> clickable rect
var az_center := 0.0                # facet azimuth, degrees
var az_half := 20.0                 # facet half width, degrees
var el_center := 14.58              # facet centre elevation, degrees
var el_half := 20.05                # facet half height in tangent space, degrees
var is_center := true               # only the forward facet carries the readouts


func setup(p_sim: RefCounted) -> void:
	sim = p_sim
	font = Gfx.mono_font()
	mouse_filter = Control.MOUSE_FILTER_PASS


func _process(_d: float) -> void:
	queue_redraw()


func project_dir(az_deg: float, el_deg: float) -> Vector2:
	# Direction in the head-camera view -> pixel on this facet. The facet is a
	# tangent plane, so the offset is a difference of tangents, not a tangent of
	# the difference.
	var daz := deg_to_rad(az_deg - az_center)
	var x := tan(daz) / tan(deg_to_rad(az_half))
	var y := (tan(deg_to_rad(el_deg)) - tan(deg_to_rad(el_center))) / (2.0 * tan(deg_to_rad(el_half)))
	return Vector2(size.x * 0.5 + x * size.x * 0.5, size.y * 0.5 - y * size.y * 0.5)


func contains_az(az_deg: float) -> bool:
	return absf(az_deg - az_center) <= az_half + 0.01


func _draw() -> void:
	ring_rects.clear()
	# The driver view only shows the lower part of the forward facet, so every
	# element is positioned by direction rather than by texture corner.
	_draw_reticle()
	_draw_contacts()
	if is_center:
		_draw_readouts()
	_draw_fault_rings()
	_draw_lost_unit()
	if is_center:
		_draw_flags()


func _draw_reticle() -> void:
	if not contains_az(0.0):
		return
	var ret := project_dir(0.0, 0.0)
	var col := Gfx.LINE
	draw_line(ret + Vector2(-34, 0), ret + Vector2(-10, 0), col, 1.5)
	draw_line(ret + Vector2(10, 0), ret + Vector2(34, 0), col, 1.5)
	draw_line(ret + Vector2(0, -26), ret + Vector2(0, -10), col, 1.5)
	draw_line(ret + Vector2(0, 10), ret + Vector2(0, 26), col, 1.5)
	draw_arc(ret, 6.0, 0, TAU, 24, col, 1.2)
	for el in [-10, 10]:
		var p := project_dir(0.0, el)
		draw_line(p + Vector2(-16, 0), p + Vector2(-6, 0), Gfx.LINE_DIM, 1.0)
		draw_line(p + Vector2(6, 0), p + Vector2(16, 0), Gfx.LINE_DIM, 1.0)
		Gfx.text(self, font, p + Vector2(20, 4), "%d" % el, Gfx.TEXT_DIM, 11)


func _draw_contacts() -> void:
	for t: Dictionary in sim.targets:
		if t["state"] != "TRACK":
			continue
		var az: float = t["az"]
		if not contains_az(az):
			continue
		var p := project_dir(az, t["el"])
		if p.y < 30.0 or p.y > size.y - 30.0:
			continue
		Gfx.corner_brackets(self, Rect2(p - Vector2(16, 16), Vector2(32, 32)), 8.0, Gfx.ACCENT, 1.6)
		Gfx.text(self, font, p + Vector2(20, -8), "%s  %.1fKM" % [t["id"], t["range"] / 1000.0], Gfx.ACCENT, 12)


func _draw_readouts() -> void:
	# Left of the aim point: velocity and G. Right: heading. Kept close to the
	# reticle so the eye does not leave the target.
	var l := project_dir(-13.0, 2.0)
	Gfx.text(self, font, l + Vector2(-40, -6), "VEL", Gfx.TEXT_DIM, 12)
	Gfx.text(self, font, l + Vector2(-40, 18), "%03d" % int(sim.speed), Gfx.LINE, 24)
	Gfx.text(self, font, l + Vector2(-40, 34), "M/S", Gfx.TEXT_DIM, 11)
	var l2 := project_dir(-13.0, -4.0)
	Gfx.text(self, font, l2 + Vector2(-40, 0), "G", Gfx.TEXT_DIM, 12)
	Gfx.text(self, font, l2 + Vector2(-40, 24), "%.1f" % sim.g_load,
		Gfx.LINE if sim.g_load < 4.0 else Gfx.WARN, 24)
	var r := project_dir(13.0, 2.0)
	Gfx.text_r(self, font, r.x + 40, r.y - 6, "HDG", Gfx.TEXT_DIM, 12)
	Gfx.text_r(self, font, r.x + 40, r.y + 18, "%03d" % int(sim.heading), Gfx.LINE, 24)
	var arm: float = sim.health["ARM_R"]
	var wcol := Gfx.OK if arm > 70.0 else (Gfx.WARN if arm > 0.5 else Gfx.FAULT)
	var wtxt := "RIFLE READY" if arm > 70.0 else ("RIFLE DEGRADED" if arm > 0.5 else "RIFLE OFFLINE")
	var r2 := project_dir(13.0, -4.0)
	Gfx.text_r(self, font, r2.x + 40, r2.y + 0, wtxt, wcol, 15)
	var lf: int = sim.linked_funnels()
	Gfx.text_r(self, font, r2.x + 40, r2.y + 22, "FUNNEL %d/%d" % [lf, sim.FUNNEL_COUNT],
		Gfx.OK if lf == sim.FUNNEL_COUNT else Gfx.FAULT, 15)


func _draw_fault_rings() -> void:
	# Anchored to the real limb direction in the external picture, so the pilot
	# learns where the fault is on the body without reading a list.
	for part: String in sim.faults():
		var d: Vector2 = Gfx.PART_VIEW_DIR[part]
		if not contains_az(d.x):
			continue
		var p := project_dir(d.x, d.y)
		p.x = clampf(p.x, 52.0, size.x - 52.0)
		p.y = clampf(p.y, 52.0, size.y - 52.0)
		var h: float = sim.health[part]
		var fcol: Color = Gfx.health_color(h)
		var pinned: bool = sim.focus_part == part
		var rr := Rect2(p - Vector2(40, 40), Vector2(80, 80))
		ring_rects[part] = rr
		draw_arc(p, 34.0, 0, TAU, 48, fcol, 2.6 if pinned else 1.8)
		if pinned:
			draw_arc(p, 42.0, 0, TAU, 48, Gfx.ACCENT, 1.8)
		Gfx.corner_brackets(self, rr.grow(-6.0), 12.0, fcol, 2.0)
		Gfx.text(self, font, p + Vector2(-34, -46), "%s %d%%" % [Gfx.PART_LABEL[part], int(round(h))], fcol, 14)
		Gfx.text(self, font, p + Vector2(-34, 58), "PINNED  G/ESC" if pinned else "G TO PIN",
			Gfx.ACCENT if pinned else Gfx.TEXT_DIM, 12)


func _draw_lost_unit() -> void:
	if sim.linked_funnels() >= sim.FUNNEL_COUNT:
		return
	var az := 30.0
	if not contains_az(az):
		return
	# Elevation 12 deg, not higher: the driver frame only reaches +20.5 deg, so a
	# marker above that is cut by the top edge of the picture.
	var p := project_dir(az, 12.0)
	draw_arc(p, 16.0, 0, TAU, 32, Gfx.FAULT, 1.8)
	draw_line(p + Vector2(-11, -11), p + Vector2(11, 11), Gfx.FAULT, 1.8)
	draw_line(p + Vector2(-11, 11), p + Vector2(11, -11), Gfx.FAULT, 1.8)
	Gfx.text(self, font, p + Vector2(22, 4), "UNIT 4 LINK LOST", Gfx.FAULT, 13)


func _draw_flags() -> void:
	var p := project_dir(0.0, -5.0)
	Gfx.text(self, font, p + Vector2(-120, 0), "EXTERNAL VIEW = PROXY SCENE", Gfx.TEXT_DIM, 12)
	if sim.cursor_mode:
		Gfx.text(self, font, p + Vector2(-120, 18), "CURSOR FREE - CLICK MFD KEYS", Gfx.ACCENT, 13)


func ring_at(p: Vector2) -> String:
	for part in ring_rects:
		if ring_rects[part].has_point(p):
			return part
	return ""
