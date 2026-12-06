# Shared drawing helpers, palette and the RX-93 schematic (V2-COCKPIT-001 / MiniMax M4).
# All MFD and HUD graphics are drawn procedurally with CanvasItem calls.
# No bitmap textures, no generated images: every line here is editable source.

# Palette follows the artbook's visual language (deep blue-violet ground, thin
# cyan structure lines, magenta / amber accents) without copying any layout.
const BG := Color(0.035, 0.045, 0.095)
const BG_PANEL := Color(0.055, 0.07, 0.14)
const GRID := Color(0.13, 0.18, 0.32)
const LINE := Color(0.32, 0.80, 0.92)
const LINE_DIM := Color(0.16, 0.36, 0.48)
const ACCENT := Color(0.86, 0.36, 0.78)
const OK := Color(0.30, 0.88, 0.52)
const WARN := Color(1.00, 0.64, 0.16)
const FAULT := Color(1.00, 0.24, 0.20)
const TEXT := Color(0.78, 0.90, 0.96)
const TEXT_DIM := Color(0.42, 0.55, 0.66)

const PART_IDS := ["HEAD", "TORSO", "ARM_R", "ARM_L", "LEG_R", "LEG_L", "BACKPACK", "SHIELD"]
const PART_LABEL := {
	"HEAD": "HEAD", "TORSO": "TORSO", "ARM_R": "ARM R", "ARM_L": "ARM L",
	"LEG_R": "LEG R", "LEG_L": "LEG L", "BACKPACK": "BACKPACK", "SHIELD": "SHIELD",
}

# Screen-space direction of each part in the head-camera view (azimuth, elevation
# in degrees). Used to anchor the fault focus ring to the real limb position.
const PART_VIEW_DIR := {
	"HEAD": Vector2(0.0, 4.0),
	"TORSO": Vector2(0.0, -18.0),
	"ARM_R": Vector2(24.0, -6.0),
	"ARM_L": Vector2(-24.0, -6.0),
	"LEG_R": Vector2(9.0, -26.0),
	"LEG_L": Vector2(-9.0, -26.0),
	"BACKPACK": Vector2(14.0, 16.0),
	"SHIELD": Vector2(-34.0, -4.0),
}


static func health_color(h: float) -> Color:
	if h <= 0.5:
		return FAULT
	if h < 70.0:
		return WARN
	return OK


static func mono_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Courier New", "monospace"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return f


# ---------------------------------------------------------------- helpers ---
static func frame(c: CanvasItem, r: Rect2, col: Color, w: float = 1.0) -> void:
	c.draw_rect(r, col, false, w)


static func corner_brackets(c: CanvasItem, r: Rect2, ln: float, col: Color, w: float = 1.5) -> void:
	var p := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % 4]
		c.draw_line(a, a + (b - a).normalized() * ln, col, w)


static func text(c: CanvasItem, font: Font, pos: Vector2, s: String, col: Color, size: int = 14) -> void:
	c.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func text_r(c: CanvasItem, font: Font, right_x: float, y: float, s: String, col: Color, size: int = 14) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_string(font, Vector2(right_x - w, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func bar(c: CanvasItem, r: Rect2, frac: float, col: Color, back: Color = GRID) -> void:
	c.draw_rect(r, back, true)
	if frac > 0.0:
		c.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col, true)
	c.draw_rect(r, LINE_DIM, false, 1.0)


static func hatch(c: CanvasItem, r: Rect2, col: Color, step: float = 6.0) -> void:
	var x := r.position.x
	while x < r.end.x:
		var a := Vector2(x, r.end.y)
		var b := Vector2(minf(x + r.size.y, r.end.x), r.position.y)
		c.draw_line(a, b, col, 1.0)
		x += step


# ------------------------------------------------------- RX-93 schematic ---
# Front view line art, authored as polygons in a normalised space:
# x in [-1.1, 1.1] (viewer left = machine right), y in [-1.6, 1.8] (up).
# Returns { part_id: [PackedVector2Array, ...] }.
static func schematic() -> Dictionary:
	# part id -> {"polys": [...], "lines": [...]} in the normalised space.
	# Polygons are filled and outlined; lines are stroked only. Keeping them
	# separate avoids feeding open polylines to the triangulator.
	var d := {}
	d["HEAD"] = {
		"polys": [
			PackedVector2Array([Vector2(-0.13, 1.28), Vector2(-0.16, 1.42), Vector2(-0.10, 1.56),
				Vector2(0.10, 1.56), Vector2(0.16, 1.42), Vector2(0.13, 1.28)]),
			PackedVector2Array([Vector2(-0.07, 1.28), Vector2(0.07, 1.28), Vector2(0.045, 1.19), Vector2(-0.045, 1.19)]),
			PackedVector2Array([Vector2(-0.31, 1.74), Vector2(-0.09, 1.50), Vector2(-0.05, 1.45)]),
			PackedVector2Array([Vector2(0.31, 1.74), Vector2(0.09, 1.50), Vector2(0.05, 1.45)]),
		],
		"lines": [],
	}
	d["TORSO"] = {
		"polys": [
			PackedVector2Array([Vector2(-0.42, 1.16), Vector2(-0.53, 0.92), Vector2(-0.30, 0.66),
				Vector2(0.30, 0.66), Vector2(0.53, 0.92), Vector2(0.42, 1.16)]),
			PackedVector2Array([Vector2(-0.24, 0.66), Vector2(0.24, 0.66), Vector2(0.20, 0.44), Vector2(-0.20, 0.44)]),
			PackedVector2Array([Vector2(-0.34, 0.44), Vector2(0.34, 0.44), Vector2(0.39, 0.16), Vector2(-0.39, 0.16)]),
		],
		"lines": [],
	}
	var rack := PackedVector2Array()
	for i in 6:
		var t := i / 5.0
		rack.append(Vector2(0.40 + t * 0.62, 1.14 + t * 0.44))
	d["BACKPACK"] = {
		"polys": [PackedVector2Array([Vector2(-0.30, 1.22), Vector2(0.30, 1.22), Vector2(0.35, 0.82), Vector2(-0.35, 0.82)])],
		"lines": [rack],
	}
	d["ARM_R"] = {
		"polys": [
			PackedVector2Array([Vector2(-0.52, 1.10), Vector2(-0.78, 1.06), Vector2(-0.83, 0.80), Vector2(-0.54, 0.76)]),
			PackedVector2Array([Vector2(-0.81, 0.76), Vector2(-0.60, 0.76), Vector2(-0.60, 0.34), Vector2(-0.81, 0.34)]),
			PackedVector2Array([Vector2(-0.85, 0.34), Vector2(-0.56, 0.34), Vector2(-0.58, -0.06), Vector2(-0.83, -0.06)]),
			PackedVector2Array([Vector2(-0.79, -0.06), Vector2(-0.62, -0.06), Vector2(-0.64, -0.24), Vector2(-0.77, -0.24)]),
		],
		"lines": [],
	}
	d["ARM_L"] = _mirror(d["ARM_R"])
	d["SHIELD"] = {
		"polys": [
			PackedVector2Array([Vector2(0.60, 0.72), Vector2(1.03, 0.62), Vector2(1.07, -0.42), Vector2(0.63, -0.54)]),
			PackedVector2Array([Vector2(0.72, 0.50), Vector2(0.95, 0.44), Vector2(0.97, -0.30), Vector2(0.74, -0.38)]),
		],
		"lines": [],
	}
	d["LEG_R"] = {
		"polys": [
			PackedVector2Array([Vector2(-0.37, 0.16), Vector2(-0.06, 0.16), Vector2(-0.10, -0.50), Vector2(-0.35, -0.50)]),
			PackedVector2Array([Vector2(-0.39, -0.50), Vector2(-0.06, -0.50), Vector2(-0.08, -1.20), Vector2(-0.41, -1.20)]),
			PackedVector2Array([Vector2(-0.45, -1.20), Vector2(-0.04, -1.20), Vector2(-0.02, -1.46), Vector2(-0.49, -1.46)]),
		],
		"lines": [],
	}
	d["LEG_L"] = _mirror(d["LEG_R"])
	return d


static func _mirror(part: Dictionary) -> Dictionary:
	var out := {"polys": [], "lines": []}
	for key in ["polys", "lines"]:
		for p in part[key]:
			var q := PackedVector2Array()
			for v in p:
				q.append(Vector2(-v.x, v.y))
			out[key].append(q)
	return out


static func draw_schematic(c: CanvasItem, parts: Dictionary, health: Dictionary, origin: Vector2,
		scale: float, highlight: String = "", show_pct: bool = true, font: Font = null,
		only: Array = []) -> void:
	for part: String in PART_IDS:
		if not only.is_empty() and not only.has(part):
			continue
		var h: float = health.get(part, 100.0)
		var col := health_color(h)
		var is_hl: bool = (part == highlight)
		var fill := Color(col.r, col.g, col.b, 0.30 if is_hl else 0.10)
		var stroke := col if (h < 70.0 or is_hl) else LINE
		var w := 2.0 if is_hl else 1.4
		var entry: Dictionary = parts[part]
		for poly: PackedVector2Array in entry["polys"]:
			var pts := PackedVector2Array()
			for v in poly:
				pts.append(origin + Vector2(v.x, -v.y) * scale)
			c.draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			c.draw_polyline(pts, stroke, w, true)
		for line: PackedVector2Array in entry["lines"]:
			var pts := PackedVector2Array()
			for v in line:
				pts.append(origin + Vector2(v.x, -v.y) * scale)
			c.draw_polyline(pts, stroke, w, true)
		if h <= 0.5:
			var bb := _bbox(entry)
			var r := Rect2(origin + Vector2(bb.position.x, -bb.end.y) * scale, bb.size * scale)
			hatch(c, r, Color(FAULT.r, FAULT.g, FAULT.b, 0.55), 5.0)
			c.draw_rect(r, FAULT, false, 1.5)
		if show_pct and font != null and h < 100.0:
			var bb2 := _bbox(entry)
			var p := origin + Vector2(bb2.get_center().x, -bb2.position.y) * scale
			text_r(c, font, p.x + 26.0, p.y - 4.0, "%d%%" % int(round(h)), col, 13)


static func _bbox(entry: Dictionary) -> Rect2:
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for key in ["polys", "lines"]:
		for p: PackedVector2Array in entry[key]:
			for v in p:
				mn = mn.min(v)
				mx = mx.max(v)
	return Rect2(mn, mx - mn)
