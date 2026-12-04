extends Control

const CYAN := Color("78d7e4")
const CYAN_MID := Color("39738b")
const AMBER := Color("f5b575")
const WHITE := Color("d3e9ed")

var is_forward := false
var speed := 0.0
var power := 0.0
var coupled := true
var propulsion_page := false
var heading := 0.0
var slide := Vector2.ZERO
var received := 0.0
var feed_texture: Texture2D
var stars := PackedVector2Array()


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 230411
	for index in 132:
		stars.append(Vector2(random.randf_range(0, 1160), random.randf_range(0, 418)))


func _draw() -> void:
	if is_forward:
		_draw_forward()
	else:
		_draw_mfd()


func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_forward() -> void:
	draw_rect(Rect2(0, 0, 1160, 418), Color("09141f"))
	if feed_texture:
		var source := feed_texture.get_size()
		var crop_height := source.x * 418.0 / 1160.0
		var crop := Rect2(0, (source.y - crop_height) * .5, source.x, crop_height)
		draw_texture_rect_region(feed_texture, Rect2(0, 0, 1160, 418), crop)
		draw_rect(Rect2(0, 0, 1160, 418), Color(.025, .09, .13, .23))
	else:
		_draw_range_fallback()
	var center := Vector2(580, 211)
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + direction * 18, center + direction * 30, CYAN, 1.25, true)
	draw_circle(center, 7, CYAN_MID, false, 1.15, true)
	for sign_x in [-1, 1]:
		var mark := center + Vector2(sign_x * 150, 0)
		draw_line(mark, mark + Vector2(sign_x * 86, 0), CYAN_MID, 1.5, true)
		for fraction in range(1, 5):
			var position := mark + Vector2(sign_x * 18 * fraction, 0)
			draw_line(position + Vector2(0, -3), position + Vector2(0, 3), CYAN_MID, 1)
	for section in 9:
		var x := 358 + section * 55
		draw_line(Vector2(x, 58), Vector2(x, 63 if section % 2 else 71), CYAN_MID, 1.0)
	_text(Vector2(46, 54), "TRAINING RANGE", 21, WHITE)
	_text(Vector2(46, 78), "FORWARD OPTICS", 13, CYAN_MID)
	_text(Vector2(973, 54), "FLIGHT CONTROL", 17, CYAN)
	_text(Vector2(46, 360), "%03d M/S" % roundi(speed), 30, WHITE)
	_text(Vector2(47, 383), "VELOCITY", 13, CYAN)
	_text(Vector2(950, 382), "COUPLED" if coupled else "INERTIAL", 18, AMBER if not coupled else CYAN)
	_draw_corner(Vector2(19, 17), 1, 1)
	_draw_corner(Vector2(1140, 17), -1, 1)
	_draw_corner(Vector2(19, 399), 1, -1)
	_draw_corner(Vector2(1140, 399), -1, -1)
	for line in range(0, 418, 6):
		draw_line(Vector2(0, line), Vector2(1160, line), Color(.02, .05, .10, .19))


func _draw_range_fallback() -> void:
	for index in 60:
		var brightness := float(index) / 59.0
		draw_rect(Rect2(0, index * 7, 1160, 7), Color("0a1722").lerp(Color("122c3d"), brightness))
	for index in stars.size():
		var star := stars[index] + slide + Vector2(heading * 42, 0)
		star = Vector2(fposmod(star.x, 1160), fposmod(star.y, 418))
		var radius := 1.3 if index % 14 == 0 else 0.42 + float(index % 3) * 0.2
		draw_circle(star, radius, WHITE if index % 6 == 0 else CYAN_MID, true, -1, true)
	var limb := Vector2(1030 + sin(heading * .40) * 142, 612 + slide.y * .17)
	for width in range(20, 0, -2):
		draw_circle(limb, 393 + width, Color(.19, .43, .60, .026))
	draw_circle(limb, 393, Color("152f43"), true, -1, true)
	draw_arc(limb, 393, PI, TAU, 144, Color("78aab6"), 2.1, true)
	for panel in range(4):
		var y := 286 + panel * 25
		var displacement := sin(heading + float(panel) * 1.3) * 34.0
		draw_polyline(PackedVector2Array([Vector2(828 + displacement, y), Vector2(891 + displacement, y - 10), Vector2(961 + displacement, y - 9), Vector2(1049 + displacement, y + 6), Vector2(1135 + displacement, y - 19)]), Color(.22, .42, .52, .43), 2.0, true)


func _draw_corner(at: Vector2, x: int, y: int) -> void:
	draw_line(at, at + Vector2(x * 33, 0), CYAN_MID, 2.0)
	draw_line(at, at + Vector2(0, y * 26), CYAN_MID, 2.0)


func _draw_mfd() -> void:
	draw_rect(Rect2(0, 0, 440, 201), Color("0c2130"))
	draw_rect(Rect2(0, 0, 440, 37), Color("183748"))
	draw_line(Vector2(0, 38), Vector2(440, 38), CYAN_MID, 2.0)
	_text(Vector2(17, 25), "PROPULSION" if propulsion_page else "FLIGHT SYSTEMS", 19, WHITE)
	_text(Vector2(352, 24), "ACTIVE", 14, CYAN)
	if propulsion_page:
		_text(Vector2(17, 68), "ACTUAL OUTPUT", 16, CYAN)
		_text(Vector2(17, 114), "%02d%%" % roundi(power * 100), 39, WHITE)
		for index in 11:
			var lit := float(index + 1) / 11.0 <= power
			draw_rect(Rect2(153 + index * 22, 83, 17, 30), AMBER if lit else Color("1d3948"))
	else:
		_text(Vector2(17, 69), "VELOCITY", 16, CYAN)
		_text(Vector2(17, 115), "%03d" % roundi(speed), 39, WHITE)
		_text(Vector2(102, 112), "M/S", 15, CYAN)
		_text(Vector2(235, 69), "CONTROL LAW", 16, CYAN)
		_text(Vector2(235, 108), "COUPLED" if coupled else "INERTIAL", 25, WHITE)
	var tab_accent := AMBER if received > .01 else CYAN
	draw_rect(Rect2(17, 145, 406, 38), Color("193b4a"))
	draw_rect(Rect2(17, 145, 406, 38), tab_accent, false, 2.0)
	_text(Vector2(33, 170), "OPEN FLIGHT SYSTEMS" if propulsion_page else "OPEN PROPULSION", 16, tab_accent)
	var tab_arrow := PackedVector2Array([Vector2(395, 156), Vector2(404, 164), Vector2(395, 172)])
	draw_polyline(tab_arrow, tab_accent, 2, true)
