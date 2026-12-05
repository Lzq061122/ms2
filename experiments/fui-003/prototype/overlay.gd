extends Node2D
const TYPE = preload("res://art/BarlowCondensed-SemiBold.ttf")
const INK = Color("#122321")
const LIGHT = Color("#e4e8d5")
const AQUA = Color("#9bd9c7")
func text_at(x,y,s,px,color=LIGHT):
	draw_string(TYPE,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
func _draw():
	var d=get_parent()
	if d.zoom:
		draw_rect(Rect2(436,845,571,44),INK)
		text_at(546,875,"TAB   RETURN TO PILOT VIEW",24,AQUA)
	if not d.help_open:return
	draw_rect(Rect2(0,0,1440,900),Color("#0b1416dd"))
	draw_rect(Rect2(315,95,810,700),INK)
	draw_rect(Rect2(315,95,8,700),AQUA)
	text_at(365,166,"SIGNAL DECK   /   OPERATING CARD",42)
	var entries=[
		["←  →    /    W  S","Turn the hull   /   change drive by 10%"],
		["Z    X    C","Focus left, centre or right instrument"],
		["1    2    3","Load systems, plot or stores on focused glass"],
		["↑  ↓    /    ENTER","Choose a row   /   inspect or assign"],
		["BACKSPACE    /    DEL","Return from detail   /   clear reference"],
		["HOLD F  +  CLICK","Use physical screen keys and rows"],
		["HOLD V","Borrow left glass for both telemetry channels"],
		["HOLD G","Preview sighted ID. Release to accept if live"],
		["ESC    /    TAB","Cancel temporary action   /   enlarge focused glass"],
		["5    6    7    8","Load normal, limited, failed or restored fixture"],
		["U   /   L","Cut all samples   /   cut only KITE-7"],
		["F5   /   F6","Compare controls   /   compare systems artwork"]
	]
	for i in entries.size():
		var y=222+i*41
		text_at(365,y,entries[i][0],22,AQUA)
		text_at(629,y,entries[i][1],21)
	text_at(365,755,"H   /   CLOSE CARD",22,AQUA)

