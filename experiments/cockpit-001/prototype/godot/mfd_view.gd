# MFD page renderer (V2-COCKPIT-001 / MiniMax M4).
# One Control per physical screen. Pages are drawn procedurally every frame from
# the shared SimState, so the three screens can page independently and always
# agree on the data.

extends Control

const Gfx := preload("res://gfx.gd")

var sim: RefCounted
var slot := "C"                       # "L", "C" or "R"
var pages: Array = []                 # page ids available on this screen
var page_titles := {}
var font: Font
var polys: Dictionary
var soft_keys: Array = []             # hit rects for the bottom soft-key row
var fault_rects: Dictionary = {}      # part id -> clickable rect on the schematic


func setup(p_sim: RefCounted, p_slot: String, p_pages: Array, p_titles: Dictionary) -> void:
	sim = p_sim
	slot = p_slot
	pages = p_pages
	page_titles = p_titles
	font = Gfx.mono_font()
	polys = Gfx.schematic()
	mouse_filter = Control.MOUSE_FILTER_PASS


func current_page() -> String:
	return pages[int(sim.page[slot]) % pages.size()]


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Gfx.BG, true)
	# header band
	draw_rect(Rect2(0, 0, size.x, 34), Gfx.BG_PANEL, true)
	Gfx.text(self, font, Vector2(12, 24), "MFD-%s  %s" % [slot, page_titles[current_page()]], Gfx.LINE, 18)
	var st_col := Gfx.OK if sim.faults().is_empty() else Gfx.WARN
	if sim.health.get("ARM_R", 100.0) <= 0.5:
		st_col = Gfx.FAULT
	Gfx.text_r(self, font, size.x - 12, 24, "FIXTURE / %s" % sim.state_label(), st_col, 14)
	draw_line(Vector2(0, 34), Vector2(size.x, 34), Gfx.LINE_DIM, 1.0)

	soft_keys.clear()
	fault_rects.clear()
	var body := Rect2(10, 42, size.x - 20, size.y - 42 - 34)
	match current_page():
		"STATUS":
			_page_status(body)
		"RADAR":
			_page_radar(body)
		"NAV":
			_page_stub(body, "3D NAVIGATION", "ENTRY ONLY - NOT IMPLEMENTED IN THIS TRIAL")
		"WEAPON":
			_page_weapon(body)
		"ENGINEER":
			_page_engineer(body)
		"REMOTE":
			_page_remote(body)
		"TAC":
			_page_tac(body)
		"COMMS":
			_page_stub(body, "COMMS / DATALINK", "ENTRY ONLY - NOT IMPLEMENTED IN THIS TRIAL")
		"LIFE":
			_page_life(body)
	# soft-key row
	_draw_soft_keys()


func _draw_soft_keys() -> void:
	var n := pages.size()
	var w := (size.x - 20.0) / float(n)
	var y := size.y - 28.0
	for i in n:
		var rr := Rect2(10.0 + i * w, y, w - 4.0, 22.0)
		var active := (i == int(sim.page[slot]) % n)
		draw_rect(rr, Gfx.BG_PANEL if not active else Color(Gfx.LINE.r, Gfx.LINE.g, Gfx.LINE.b, 0.22), true)
		draw_rect(rr, Gfx.LINE if active else Gfx.LINE_DIM, false, 1.0)
		Gfx.text(self, font, rr.position + Vector2(6, 16), page_titles[pages[i]], Gfx.TEXT if active else Gfx.TEXT_DIM, 12)
		soft_keys.append({"rect": rr, "index": i})


func soft_key_at(p: Vector2) -> int:
	for k in soft_keys:
		if k["rect"].has_point(p):
			return k["index"]
	return -1


func fault_at(p: Vector2) -> String:
	for part in fault_rects:
		if fault_rects[part].has_point(p):
			return part
	return ""


# ------------------------------------------------------------------ pages ---
func _page_status(b: Rect2) -> void:
	# whole-machine line art with per-part health, plus a compact fault list
	var scale := minf(b.size.y / 3.5, (b.size.x * 0.52) / 2.3)
	var origin := Vector2(b.position.x + b.size.x * 0.27, b.position.y + b.size.y * 0.52)
	Gfx.frame(self, Rect2(b.position, Vector2(b.size.x * 0.54, b.size.y)), Gfx.GRID, 1.0)
	Gfx.draw_schematic(self, polys, sim.health, origin, scale, sim.focus_part, true, font)
	for part in Gfx.PART_IDS:
		var bb: Rect2 = Gfx._bbox(polys[part])
		var rr := Rect2(origin + Vector2(bb.position.x, -bb.end.y) * scale, bb.size * scale)
		fault_rects[part] = rr

	var x := b.position.x + b.size.x * 0.57
	var w := b.size.x * 0.43
	Gfx.text(self, font, Vector2(x, b.position.y + 18), "COMPONENT HEALTH", Gfx.TEXT_DIM, 13)
	var y := b.position.y + 38.0
	for part in Gfx.PART_IDS:
		var h: float = sim.health[part]
		var col: Color = Gfx.health_color(h)
		Gfx.text(self, font, Vector2(x, y), Gfx.PART_LABEL[part], Gfx.TEXT if h >= 70.0 else col, 13)
		Gfx.bar(self, Rect2(x + 92, y - 10, w - 150, 9), h / 100.0, col)
		Gfx.text_r(self, font, x + w, y, "%3d%%" % int(round(h)), col, 13)
		y += 22.0
	y += 6.0
	var fl: Array = sim.faults()
	if fl.is_empty():
		Gfx.text(self, font, Vector2(x, y), "NO ACTIVE FAULT", Gfx.OK, 15)
	else:
		Gfx.text(self, font, Vector2(x, y), "ACTIVE FAULTS %d" % fl.size(), Gfx.FAULT if sim.health[fl[0]] <= 0.5 else Gfx.WARN, 15)
		y += 20.0
		for part in fl:
			Gfx.text(self, font, Vector2(x, y), "%s  %s" % [Gfx.PART_LABEL[part], sim.consequences(part)], Gfx.WARN, 11)
			y += 16.0
	# remote unit summary, because a lost unit is not a component fault
	var linked: int = sim.linked_funnels()
	var rc := Gfx.OK if linked == sim.FUNNEL_COUNT else Gfx.FAULT
	Gfx.text(self, font, Vector2(x, b.end.y - 30), "REMOTE UNITS  %d/%d LINKED" % [linked, sim.FUNNEL_COUNT], rc, 14)
	if linked < sim.FUNNEL_COUNT:
		Gfx.text(self, font, Vector2(x, b.end.y - 12), "UNIT 4 DATALINK LOST", Gfx.FAULT, 12)


func _page_radar(b: Rect2) -> void:
	# 2D tactical radar: own ship at centre, forward up, range rings and bearing scale
	var c := b.get_center() + Vector2(0, 6)
	var rad := minf(b.size.x, b.size.y) * 0.46
	for i in 4:
		var rr := rad * (i + 1) / 4.0
		draw_arc(c, rr, 0, TAU, 72, Gfx.GRID if i < 3 else Gfx.LINE_DIM, 1.0)
		Gfx.text(self, font, c + Vector2(rr * 0.71 + 3, -rr * 0.71 - 3), "%d" % ((i + 1) * 10), Gfx.TEXT_DIM, 10)
	draw_line(c + Vector2(-rad, 0), c + Vector2(rad, 0), Gfx.GRID, 1.0)
	draw_line(c + Vector2(0, -rad), c + Vector2(0, rad), Gfx.GRID, 1.0)
	# forward arc
	draw_arc(c, rad, -PI * 0.5 - PI / 3.0, -PI * 0.5 + PI / 3.0, 32, Gfx.LINE, 1.5)
	# own ship
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(6, 7), c + Vector2(-6, 7)]), Gfx.LINE)
	# targets, scaled to the radar radius by range
	var marks: Array = []
	var placed: Array = []
	for t in sim.targets:
		var rng: float = t["range"]
		var k := clampf(rng / 4000.0, 0.0, 1.0) * rad
		var az := deg_to_rad(t["az"])
		var p := c + Vector2(sin(az), -cos(az)) * k
		var col := Gfx.OK
		if t["state"] == "LOST":
			col = Gfx.TEXT_DIM
		elif t["state"] == "TRACK":
			col = Gfx.ACCENT
		marks.append({"t": t, "p": p, "col": col})
		placed.append(Rect2(p - Vector2(8, 8), Vector2(16, 16)))
	for m: Dictionary in marks:
		var t: Dictionary = m["t"]
		var p: Vector2 = m["p"]
		var col: Color = m["col"]
		if t["state"] == "LOST":
			draw_line(p + Vector2(-5, -5), p + Vector2(5, 5), col, 1.5)
			draw_line(p + Vector2(-5, 5), p + Vector2(5, -5), col, 1.5)
		else:
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6), p + Vector2(6, 0),
				p + Vector2(0, 6), p + Vector2(-6, 0)]), col)
		# Label to the right of the marker, moved to the first free side when it
		# would cover another marker or another label.
		var lr := Rect2(p + Vector2(8, -9), Vector2(34, 13))
		for cand: Vector2 in [Vector2(8, -9), Vector2(-42, -9), Vector2(-17, -24), Vector2(-17, 12)]:
			lr = Rect2(p + cand, Vector2(34, 13))
			var free := true
			for q: Rect2 in placed:
				if q.intersects(lr):
					free = false
					break
			if free:
				break
		placed.append(lr)
		Gfx.text(self, font, lr.position + Vector2(0, 11), t["id"], col, 11)
	Gfx.text(self, font, b.position + Vector2(4, 16), "RANGE 40 KM / RING", Gfx.TEXT_DIM, 12)
	Gfx.text_r(self, font, b.end.x - 4, b.position.y + 16, "HDG %03d" % int(sim.heading), Gfx.LINE, 13)
	Gfx.text(self, font, b.position + Vector2(4, b.size.y - 6), "2D TACTICAL - FIXTURE CONTACTS", Gfx.TEXT_DIM, 11)


func _page_weapon(b: Rect2) -> void:
	var y := b.position.y + 18.0
	Gfx.text(self, font, Vector2(b.position.x, y), "WEAPON STATUS", Gfx.TEXT_DIM, 13)
	y += 24.0
	var rows := [
		["XBR-M92 BEAM RIFLE", "3.8 MW  E-CAP", sim.health["ARM_R"] > 0.5, "READY" if sim.health["ARM_R"] > 70.0 else ("DEGRADED" if sim.health["ARM_R"] > 0.5 else "OFFLINE")],
		["HEAD 60MM VULCAN x2", "600 RDS", true, "READY"],
		["A.E-BLASH SABER x2", "0.85 MW", true, "READY"],
		["SHIELD BEAM CANNON", "7.8 MW", sim.health["SHIELD"] > 0.5, "READY" if sim.health["SHIELD"] > 70.0 else ("DEGRADED" if sim.health["SHIELD"] > 0.5 else "OFFLINE")],
		["SHIELD MISSILE x4", "SAFE", sim.health["SHIELD"] > 0.5, "SAFE"],
		["FIN FUNNEL x6", "7 SHOTS EA", sim.linked_funnels() > 0, "%d/%d LINKED" % [sim.linked_funnels(), sim.FUNNEL_COUNT]],
	]
	for row in rows:
		var ok: bool = row[2]
		var col := Gfx.OK if ok else Gfx.FAULT
		if ok and row[3] == "DEGRADED":
			col = Gfx.WARN
		draw_rect(Rect2(b.position.x, y - 14, b.size.x, 20), Gfx.BG_PANEL, true)
		Gfx.text(self, font, Vector2(b.position.x + 6, y), row[0], Gfx.TEXT, 13)
		Gfx.text(self, font, Vector2(b.position.x + b.size.x * 0.52, y), row[1], Gfx.TEXT_DIM, 12)
		Gfx.text_r(self, font, b.end.x - 6, y, row[3], col, 13)
		y += 24.0
	y += 6.0
	var arm: float = sim.health["ARM_R"]
	Gfx.text(self, font, Vector2(b.position.x, y), "RIFLE MOUNT / ARM R", Gfx.TEXT_DIM, 12)
	Gfx.bar(self, Rect2(b.position.x, y + 8, b.size.x, 12), arm / 100.0, Gfx.health_color(arm))
	Gfx.text(self, font, Vector2(b.position.x, y + 38), sim.consequences("ARM_R"), Gfx.WARN if arm < 70.0 else Gfx.TEXT_DIM, 12)
	y += 62.0
	Gfx.text(self, font, Vector2(b.position.x, y), "CAPACITOR / HEAT BUDGET", Gfx.TEXT_DIM, 12)
	var budget := [
		["RIFLE E-CAP", 0.86 if arm > 70.0 else (0.41 if arm > 0.5 else 0.0)],
		["SABER", 1.0],
		["FUNNEL BUS", float(sim.linked_funnels()) / float(sim.FUNNEL_COUNT)],
		["RADIATOR", 0.78],
	]
	for it in budget:
		y += 20.0
		var v: float = it[1]
		Gfx.text(self, font, Vector2(b.position.x, y), it[0], Gfx.TEXT, 12)
		Gfx.bar(self, Rect2(b.position.x + 130, y - 10, b.size.x - 190, 9), v,
			Gfx.LINE if v >= 0.7 else Gfx.health_color(v * 100.0))
		Gfx.text_r(self, font, b.end.x, y, "%d%%" % int(round(v * 100.0)), Gfx.TEXT_DIM, 12)
	Gfx.text(self, font, Vector2(b.position.x, b.end.y - 6), "ALL READINGS ARE FIXTURE DATA", Gfx.TEXT_DIM, 11)


func _page_engineer(b: Rect2) -> void:
	# per-component detail; when a fault is pinned this page shows that component
	var part: String = sim.focus_part if sim.focus_part != "" else sim.worst_part()
	Gfx.text(self, font, Vector2(b.position.x, b.position.y + 18), "ENGINEERING", Gfx.TEXT_DIM, 13)
	if part == "":
		Gfx.text(self, font, Vector2(b.position.x, b.position.y + 60), "ALL COMPONENTS NOMINAL", Gfx.OK, 16)
		_draw_cooling(b, b.position.y + 90)
		return
	var h: float = sim.health[part]
	var col: Color = Gfx.health_color(h)
	Gfx.text(self, font, Vector2(b.position.x, b.position.y + 52), Gfx.PART_LABEL[part], Gfx.TEXT, 26)
	Gfx.text_r(self, font, b.end.x, b.position.y + 52, "%d%%" % int(round(h)), col, 26)
	Gfx.bar(self, Rect2(b.position.x, b.position.y + 64, b.size.x, 14), h / 100.0, col)
	var y := b.position.y + 100.0
	Gfx.text(self, font, Vector2(b.position.x, y), "EFFECT", Gfx.TEXT_DIM, 12)
	y += 18.0
	Gfx.text(self, font, Vector2(b.position.x, y), sim.consequences(part), Gfx.WARN, 13)
	y += 26.0
	Gfx.text(self, font, Vector2(b.position.x, y), "REDUNDANCY", Gfx.TEXT_DIM, 12)
	y += 18.0
	var red := "NONE - REPAIR OR ABORT" if h <= 0.5 else ("LIMITED" if h < 70.0 else "FULL")
	Gfx.text(self, font, Vector2(b.position.x, y), red, col, 13)
	y += 26.0
	Gfx.text(self, font, Vector2(b.position.x, y), "PINNED BY FAULT FOCUS", Gfx.ACCENT if sim.focus_part != "" else Gfx.TEXT_DIM, 12)
	y += 16.0
	Gfx.text(self, font, Vector2(b.position.x, y), "RELEASE: G AGAIN / ESC / FAULT CLEARED", Gfx.TEXT_DIM, 11)
	# The component itself, so the page is about the limb and not only its number.
	var box := Rect2(b.position.x + b.size.x * 0.60, b.position.y + 92.0, b.size.x * 0.40, 210.0)
	Gfx.frame(self, box, Gfx.GRID, 1.0)
	var entry: Dictionary = polys[part]
	var bb: Rect2 = Gfx._bbox(entry)
	var sc := minf((box.size.x - 24.0) / maxf(bb.size.x, 0.01), (box.size.y - 24.0) / maxf(bb.size.y, 0.01))
	var org := box.get_center() + Vector2(-bb.get_center().x, bb.get_center().y) * sc
	Gfx.draw_schematic(self, polys, sim.health, org, sc, part, true, font, [part])
	_draw_cooling(b, b.end.y - 74)


func _draw_cooling(b: Rect2, y: float) -> void:
	Gfx.text(self, font, Vector2(b.position.x, y), "COOLANT LOOP", Gfx.TEXT_DIM, 12)
	Gfx.bar(self, Rect2(b.position.x, y + 8, b.size.x * 0.62, 10), 0.78, Gfx.LINE)
	Gfx.text(self, font, Vector2(b.position.x + b.size.x * 0.66, y + 18), "78%", Gfx.LINE, 12)
	Gfx.text(self, font, Vector2(b.position.x, y + 40), "LIFE SUPPORT  O2 21.0%  CABIN 1.0 ATM", Gfx.TEXT_DIM, 12)


func _page_remote(b: Rect2) -> void:
	Gfx.text(self, font, Vector2(b.position.x, b.position.y + 18), "FIN FUNNEL  AEV/PFF93AR", Gfx.TEXT_DIM, 13)
	var y := b.position.y + 44.0
	var cw := (b.size.x - 10.0 * 2) / 3.0
	for i in sim.FUNNEL_COUNT:
		var col_i: int = int(i) % 3
		var row_i: int = int(i) / 3
		var rr := Rect2(b.position.x + col_i * (cw + 10.0), y + row_i * 78.0, cw, 68.0)
		var linked: bool = sim.funnel_linked[i]
		var col := Gfx.OK if linked else Gfx.FAULT
		draw_rect(rr, Gfx.BG_PANEL, true)
		draw_rect(rr, col, false, 1.5 if not linked else 1.0)
		Gfx.text(self, font, rr.position + Vector2(8, 20), "UNIT %d" % (i + 1), Gfx.TEXT, 14)
		Gfx.text_r(self, font, rr.end.x - 8, rr.position.y + 20, "LINK" if linked else "LOST", col, 13)
		Gfx.text(self, font, rr.position + Vector2(8, 42), "SHOTS %d/7" % sim.funnel_shots[i], Gfx.TEXT_DIM, 12)
		Gfx.bar(self, Rect2(rr.position.x + 8, rr.position.y + 50, rr.size.x - 16, 8),
			float(sim.funnel_shots[i]) / 7.0, col)
	Gfx.text(self, font, Vector2(b.position.x, b.end.y - 8), "NO RECHARGE AFTER LAUNCH - FIXTURE", Gfx.TEXT_DIM, 11)
	# Formation plot: own ship at the bottom, units on a fan ahead of it, link
	# lines solid for a live link and dashed for a lost one.
	var plot := Rect2(b.position.x, b.position.y + 204.0, b.size.x, b.size.y - 204.0 - 24.0)
	Gfx.frame(self, plot, Gfx.GRID, 1.0)
	Gfx.text(self, font, plot.position + Vector2(8, 16), "FORMATION / LINK", Gfx.TEXT_DIM, 12)
	var c := Vector2(plot.get_center().x, plot.end.y - 22.0)
	var rx := plot.size.x * 0.40
	var ry := plot.size.y - 52.0
	var arc := PackedVector2Array()
	for i in 33:
		var a := -PI * (0.10 + 0.80 * float(i) / 32.0)
		arc.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(arc, Gfx.LINE_DIM, 1.0, true)
	for i in sim.FUNNEL_COUNT:
		var a := -PI * (0.10 + 0.80 * float(i) / float(sim.FUNNEL_COUNT - 1))
		var p := c + Vector2(cos(a) * rx, sin(a) * ry)
		var col := Gfx.OK if sim.funnel_linked[i] else Gfx.FAULT
		if sim.funnel_linked[i]:
			draw_line(c, p, Color(col.r, col.g, col.b, 0.40), 1.0)
		else:
			draw_dashed_line(c, p, col, 1.2, 6.0)
		draw_arc(p, 9.0, 0, TAU, 20, col, 1.4)
		Gfx.text(self, font, p + Vector2(13, 4), "%d" % (i + 1), col, 11)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(6, 7), c + Vector2(-6, 7)]), Gfx.LINE)


func _page_tac(b: Rect2) -> void:
	Gfx.text(self, font, Vector2(b.position.x, b.position.y + 18), "TACTICAL / CONTACTS", Gfx.TEXT_DIM, 13)
	var y := b.position.y + 40.0
	Gfx.text(self, font, Vector2(b.position.x, y), "ID", Gfx.TEXT_DIM, 11)
	Gfx.text(self, font, Vector2(b.position.x + 70, y), "CLASS", Gfx.TEXT_DIM, 11)
	Gfx.text(self, font, Vector2(b.position.x + 160, y), "RNG KM", Gfx.TEXT_DIM, 11)
	Gfx.text(self, font, Vector2(b.position.x + 250, y), "STATE", Gfx.TEXT_DIM, 11)
	y += 6.0
	draw_line(Vector2(b.position.x, y), Vector2(b.end.x, y), Gfx.LINE_DIM, 1.0)
	y += 18.0
	for t in sim.targets:
		var col := Gfx.OK
		if t["state"] == "TRACK":
			col = Gfx.ACCENT
		elif t["state"] == "LOST":
			col = Gfx.WARN
		Gfx.text(self, font, Vector2(b.position.x, y), t["id"], col, 14)
		Gfx.text(self, font, Vector2(b.position.x + 70, y), t["cls"], Gfx.TEXT, 13)
		Gfx.text(self, font, Vector2(b.position.x + 160, y), "%.1f" % (t["range"] / 1000.0), Gfx.TEXT, 13)
		Gfx.text(self, font, Vector2(b.position.x + 250, y), t["state"], col, 13)
		y += 26.0
	Gfx.text(self, font, Vector2(b.position.x, b.end.y - 26), "SENSOR RANGE 21300 M", Gfx.TEXT_DIM, 12)
	Gfx.text(self, font, Vector2(b.position.x, b.end.y - 8), "FIXTURE CONTACTS - NO LIVE TARGETING", Gfx.TEXT_DIM, 11)


func _page_life(b: Rect2) -> void:
	Gfx.text(self, font, Vector2(b.position.x, b.position.y + 18), "LIFE SUPPORT / CABIN", Gfx.TEXT_DIM, 13)
	var y := b.position.y + 48.0
	var rows := [["O2", "21.0 %", 1.0], ["CABIN PRESS", "1.00 ATM", 1.0], ["CO2 SCRUB", "0.04 %", 0.9],
		["SUIT TEMP", "22 C", 0.7], ["AIRMAT", "ARMED", 1.0]]
	for row in rows:
		Gfx.text(self, font, Vector2(b.position.x, y), row[0], Gfx.TEXT, 13)
		Gfx.text_r(self, font, b.end.x, y, row[1], Gfx.LINE, 13)
		Gfx.bar(self, Rect2(b.position.x + 150, y - 10, b.size.x - 240, 9), row[2], Gfx.LINE)
		y += 26.0
	Gfx.text(self, font, Vector2(b.position.x, b.end.y - 8), "ENTRY PAGE - NO ACTIVE CONTROL IN THIS TRIAL", Gfx.TEXT_DIM, 11)


func _page_stub(b: Rect2, title: String, note: String) -> void:
	Gfx.corner_brackets(self, b.grow(-8.0), 26.0, Gfx.LINE_DIM, 2.0)
	Gfx.text(self, font, Vector2(b.position.x + 18, b.position.y + b.size.y * 0.42), title, Gfx.LINE, 22)
	Gfx.text(self, font, Vector2(b.position.x + 18, b.position.y + b.size.y * 0.42 + 30), note, Gfx.TEXT_DIM, 13)
	Gfx.text(self, font, Vector2(b.position.x + 18, b.position.y + b.size.y * 0.42 + 54),
		"PHYSICAL SPACE AND PAGE ENTRY ARE RESERVED", Gfx.TEXT_DIM, 12)
