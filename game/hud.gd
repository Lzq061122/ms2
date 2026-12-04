extends Control

const INK := Color("#e5f5f8")
const SOFT := Color("#a1bdc9")
const CYAN := Color("#7ce4ec")
const AMBER := Color("#ffbf82")
const LINE := Color(0.35, 0.63, 0.70, 0.44)
const PANEL := Color(0.023, 0.052, 0.071, 0.89)
const LAB := {"A": "COCKPIT", "B": "FLIGHT RANGE", "C": "AUDIO LAB"}

var face := SystemFont.new()
var digits := SystemFont.new()
var view_mode := ""
var variant := false
var pedals := false
var cabin := false
var velocity := 0.0
var requested := Vector3.ZERO
var stabilize := true
var action := ""
var arm := 0.0
var rounds := 0
var contacts := 0
var marker := Vector2.ZERO
var target := Vector2.ZERO
var help := true
var manual := false
var audio := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.font_names = PackedStringArray(["Bahnschrift", "Segoe UI"])
	face.font_weight = 550
	digits.font_names = PackedStringArray(["Cascadia Mono", "Consolas"])

func update_state(mode: String, detail: bool, pedal_camera: bool, interior: bool, speed: float, thrust: Vector3, coupled: bool, status: String, aim: float, shots: int, hits: int, screen_point: Vector2, target_point: Vector2, show_help: bool, hand_control: bool, mix: Dictionary) -> void:
	view_mode = mode
	variant = detail
	pedals = pedal_camera
	cabin = interior
	velocity = speed
	requested = thrust
	stabilize = coupled
	action = status
	arm = aim
	rounds = shots
	contacts = hits
	marker = screen_point
	target = target_point
	help = show_help
	manual = hand_control
	audio = mix
	queue_redraw()

func text_at(point: Vector2, value: String, height: int, color: Color, mono := false) -> void:
	draw_string(digits if mono else face, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, height, color)

func panel(rect: Rect2) -> void:
	draw_rect(rect, PANEL)
	draw_line(rect.position, rect.position + Vector2(rect.size.x, 0), LINE)
	draw_line(rect.position, rect.position + Vector2(0, 10), CYAN, 1.5)
	draw_line(rect.end, rect.end - Vector2(12, 0), LINE)

func bars(origin: Vector2, value: float, tint: Color, width: float) -> void:
	for i in range(12):
		var mark := float(i + 1) / 12.0
		draw_rect(Rect2(origin + Vector2(i * width / 12.0, 0), Vector2(width / 12.0 - 3.0, 5.0)), tint if value >= mark - 0.045 else LINE)

func bracket(point: Vector2, radius: float, color: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner := point + Vector2(sx, sy) * radius
			draw_line(corner, corner - Vector2(sx * 5.5, 0), color, 1.25, true)
			draw_line(corner, corner - Vector2(0, sy * 5.5), color, 1.25, true)

func _draw() -> void:
	if view_mode.is_empty():
		return
	var viewport_size := get_viewport_rect().size
	var view := "PILOT EYE" if cabin else "CHASE"
	if variant and view_mode == "A":
		view = "CONTACT CAMERA"
	elif pedals and view_mode == "A":
		view = "PEDAL CAMERA"
	elif variant and view_mode == "B":
		view = "TRACKING CAMERA"
	var left := Vector2(26.0, 25.0)
	panel(Rect2(left, Vector2(194, 58)))
	draw_rect(Rect2(left + Vector2(13, 12), Vector2(5, 16)), AMBER if view_mode == "C" else CYAN)
	text_at(left + Vector2(25, 26), LAB[view_mode], 21, INK)
	text_at(left + Vector2(14, 46), view, 11, SOFT, true)
	if view_mode == "B":
		text_at(left + Vector2(0, 76), "ORIGINAL TEST UNIT", 11, SOFT, true)
	var right := Vector2(viewport_size.x - 213.0, 25.0)
	panel(Rect2(right, Vector2(187, 71)))
	text_at(right + Vector2(13, 23), action, 13, CYAN if stabilize else AMBER, true)
	text_at(right + Vector2(13, 54), "%05.1f" % velocity, 27, INK, true)
	text_at(right + Vector2(109, 51), "M/S", 12, SOFT, true)
	var foot := Vector2(26, viewport_size.y - 106)
	panel(Rect2(foot, Vector2(215, 70)))
	text_at(foot + Vector2(12, 22), "COUPLED" if stabilize else "DECOUPLED", 13, CYAN if stabilize else AMBER, true)
	text_at(foot + Vector2(12, 48), "THRUST", 11, SOFT, true)
	bars(foot + Vector2(75, 42), clampf(requested.length(), 0.0, 1.0), CYAN, 124.0)
	if view_mode == "C":
		audio_panel(viewport_size)
	if not cabin:
		var score := Vector2(viewport_size.x - 213.0, viewport_size.y - 83.0)
		panel(Rect2(score, Vector2(187.0, 47.0)))
		text_at(score + Vector2(13.0, 20.0), "SHOTS  %02d   HITS  %02d" % [rounds, contacts], 12, SOFT, true)
		bars(score + Vector2(13.0, 30.0), arm, AMBER, 159.0)
		if arm > 0.15:
			if Rect2(Vector2(4.0, 4.0), viewport_size - Vector2(8.0, 8.0)).has_point(marker):
				bracket(marker, 10.0, AMBER)
				draw_circle(marker, 1.7, AMBER)
			if Rect2(Vector2(4.0, 4.0), viewport_size - Vector2(8.0, 8.0)).has_point(target):
				bracket(target, 16.0, CYAN)
	if manual and cabin:
		var note := viewport_size * Vector2(0.5, 0.84)
		panel(Rect2(note - Vector2(113.0, 16.0), Vector2(226.0, 30.0)))
		text_at(note - Vector2(98.0, -4.0), "MANUAL  /  CLICK SCREEN", 13, AMBER, true)
	if help:
		draw_rect(Rect2(0, viewport_size.y - 23.0, viewport_size.x, 23.0), PANEL)
		var commands := "1–3  Bench     WASD  Drive     Q/E  Yaw     Space/Ctrl  Altitude     Shift  Brake     C  Coupling     V  View     "
		if cabin:
			commands += "R  Reach   F  Screen   "
			if view_mode == "A":
				commands += "I  Pedals   "
		else:
			commands += "RMB  Aim    LMB  Fire    "
		commands += "H  Help"
		text_at(Vector2(26.0, viewport_size.y - 7.0), commands, 12, SOFT, true)

func audio_panel(viewport_size: Vector2) -> void:
	var origin := Vector2(viewport_size.x - 213.0, 107.0)
	panel(Rect2(origin, Vector2(187.0, 100.0)))
	text_at(origin + Vector2(13, 23), "CABIN BUS" if cabin else "EXTERNAL BUS", 12, AMBER, true)
	text_at(origin + Vector2(13, 44), "THRUSTER MIX", 10, SOFT, true)
	bars(origin + Vector2(13, 52), float(audio.get("power", 0.0)), CYAN, 159.0)
	var cutoff := float(audio.get("structure_cutoff_hz", 20000))
	text_at(origin + Vector2(13, 80), "%4.1f kHz   FILTER" % (cutoff / 1000.0), 11, INK, true)
