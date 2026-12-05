extends Node2D
# All instruments use the same 480 × 360 face, including the physical soft keys.
const BOLD = preload("res://art/BarlowCondensed-SemiBold.ttf")
const LIGHT = preload("res://art/Barlow-Regular.ttf")
const FRONT = preload("res://art/front.png")
const ARM_MASK = preload("res://art/arm-lit.png")
const FIXED = preload("res://art/launcher.png")
const ARM = preload("res://art/arm.png")
const FIN = preload("res://art/fin.png")
const RIFLE = preload("res://art/rifle.png")
const PAPER = Color("#e6e9d5")
const MUTED = Color("#9aaead")
const CYAN = Color("#8cd6c5")
const OCHRE = Color("#eac27a")
const RED = Color("#ff986d")
const INK = Color("#101e20")
const GRID = Color("#344c4b")
const PAGES = ["SYS", "PLOT", "STORES"]
var deck
var slot := 0

func accepts_keyboard():
	return deck.focus_slot==slot and not deck.borrowed and deck.preview=="" and not deck.cursor and not deck.help_open
func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)
func rule(x,y,xx,yy,c,w=1.0):
	draw_line(Vector2(x,y),Vector2(xx,yy),c,w,true)
func label(x,y,s,px=18,c=PAPER,face=BOLD):
	draw_string(face,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)
func plate(tex,x,y,w,h):
	var r = tex.get_size()
	var scale_factor = minf(w/r.x,h/r.y)
	var dest = r*scale_factor
	draw_texture_rect(tex,Rect2(Vector2(x,y)+(Vector2(w,h)-dest)*0.5,dest),false)
func gauge(x,y,title,value,unit,level):
	label(x,y,title,16,MUTED)
	label(x,y+32,"%s%s" % [value,unit],32)
	for i in 12:
		box(x+i*8,y+40,6,4,CYAN if i < roundi(level*12) else GRID)
func draw_system():
	var s = deck.telemetry()
	var power = s.parts.r_arm.value
	var down = s.parts.fin4.status != "ok"
	var selected = deck.row(slot)
	if deck.detail[slot]:
		var arm = selected == 0
		label(18,91,"ACTUATOR  /  R" if arm else "REMOTE  /  04",29)
		plate(ARM if arm else FIN,14,102,176,148)
		var result = ("%d%%" % int(power)) if arm else ("OFFLINE" if down else "ONLINE")
		label(200,146,result,48,RED if ((arm and power < 100) or (not arm and down)) else CYAN)
		label(201,172,"DRIVE OUTPUT" if arm else "LINK STATE",18,MUTED)
		label(201,210,"CAUSE   UNKNOWN" if ((arm and power < 100) or (not arm and down)) else "NO ACTIVE FAULT",19)
		if not arm: label(201,236,"REMOTE DATA   —" if down else "LINK VERIFIED",17,MUTED)
		if accepts_keyboard():label(19,286,"BACKSPACE   Return to overview",20,CYAN)
		return
	if deck.ledger:
		preload("res://ledger.gd").draw(self,s,selected)
		return
	gauge(18,85,"ENERGY",int(s.energy),"%",s.energy/100.)
	gauge(18,160,"PROPELLANT",int(s.propellant),"%",s.propellant/100.)
	label(18,236,"THERMAL",16,MUTED)
	label(18,264,"%d°C" % int(s.temp),30)
	plate(FRONT,130,68,157,203)
	if power<100:
		plate(ARM_MASK,130,68,157,203)
		rule(166,154,147,140,RED,2)
		label(136,135,"R",18,RED)
	for i in 2:
		var yy=84+i*89
		var abnormal=(power<100 if i==0 else down)
		box(285,yy,178,76,Color("#2f3330") if abnormal else Color("#192b2a"))
		if selected==i: box(285,yy,4,76,CYAN)
		label(296,yy+21,"RIGHT ARM" if i==0 else "04  /  REMOTE",19,MUTED)
		var readout=("%d%%" % int(power)) if i==0 else ("OFFLINE" if down else "LINK OK")
		label(296,yy+58,readout,33,RED if abnormal else PAPER)
	label(18,296,"THROTTLE   %d%%" % deck.throttle,19,CYAN)
	if accepts_keyboard():label(287,274,"↑ ↓  Row  /  ↵  Inspect",19,CYAN)

func draw_slip():
	var s=deck.telemetry()
	label(18,92,"INDEPENDENT CHANNELS",26)
	for i in 2:
		var y=106+i*80
		var bad=(s.parts.r_arm.value<100 if i==0 else s.parts.fin4.status!="ok")
		box(16,y,448,73,Color("#293432"))
		box(16,y,4,73,RED if bad else CYAN)
		plate(ARM if i==0 else FIN,28,y+3,65,66)
		label(100,y+25,"R  /  DRIVE OUTPUT" if i==0 else "04  /  REMOTE LINK",18,MUTED)
		var value=("%d%%" % int(s.parts.r_arm.value)) if i==0 else ("OFFLINE" if bad else "ONLINE")
		label(99,y+59,value,33,RED if bad else PAPER)
		label(272,y+33,"CAUSE UNKNOWN" if bad else "WITHIN LIMIT",20)
		label(272,y+55,"REMOTE DATA  —" if i==1 and bad else ("DRIVE SENSOR" if i==0 else "LINK VERIFIED"),16,MUTED)
	label(18,291,"RELEASE V   /   BACK TO "+PAGES[deck.pages[0]],24,CYAN)

func draw_plot():
	var origin=Vector2(131,195)
	for radius in [32,67,102]:
		draw_arc(origin,radius,0,TAU,80,GRID,1.3,true)
	for k in 24:
		var direction=Vector2.from_angle(k*TAU/24)
		draw_line(origin+direction*98,origin+direction*104,MUTED,1.2,true)
	rule(30,195,232,195,GRID)
	rule(131,92,131,295,GRID)
	draw_colored_polygon(PackedVector2Array([origin+Vector2(0,-7),origin+Vector2(-5,6),origin+Vector2(5,6)]),CYAN)
	label(20,82,"NOSE UP",16,MUTED)
	label(162,293,"1 KM",16,MUTED)
	for i in deck.tracks.size():
		var t=deck.tracks[i]
		var status=deck.validity(t)
		var c=CYAN if status=="LIVE" else OCHRE
		var pos=deck.estimate(t)
		if status!="LOST" and pos.length()<=1000.:
			var point=origin+Vector2(pos.x,-pos.y).rotated(-deg_to_rad(deck.yaw))*0.10
			draw_arc(point,6,0,TAU if status=="LIVE" else PI,18,c,2,true)
			label(point.x+8,point.y+5,"%02d" % (i+1),15,c)
		var yy=92+i*81
		box(249,yy,214,72,Color("#233432") if deck.row(slot)==i else INK)
		if deck.row(slot)==i:box(249,yy,4,72,CYAN)
		label(260,yy+29,"%02d  %s" % [i+1,t.id],26)
		label(260,yy+55,status,19,c)
		label(345,yy+55,"—" if status=="LOST" else ("%d m" % roundi(pos.length())),18,MUTED)
		if deck.assigned==t.id:
			box(401,yy+6,60,25,CYAN)
			label(404,yy+25,"◆ REF",18,INK)
	if accepts_keyboard():label(250,277,"↑ ↓  Row  /  ↵  Assign",18,CYAN)
	label(250,298,"REF   "+deck.ref_label(),15,MUTED)

func draw_stores():
	var s=deck.telemetry()
	label(18,83,"HAND  /  RIFLE",19)
	label(260,83,"MOUNT  /  LAUNCHER",19)
	plate(RIFLE,18,87,203,51)
	plate(FIXED,264,87,163,51)
	label(18,160,"OUTPUT   %d%%" % int(s.parts.rifle.value),20,MUTED)
	label(260,160,"OUTPUT   %d%%" % int(s.parts.launcher.value),20,MUTED)
	rule(18,173,462,173,GRID)
	label(18,200,"REMOTE ARRAY",19,MUTED)
	for i in 6:
		var good=s.parts["fin%d"%(i+1)].status=="ok"
		box(19+i*73,210,65,42,Color("#253935") if good else Color("#45342c"))
		label(26+i*73,239,"%02d"%(i+1),24,CYAN if good else RED)
		if not good:rule(54+i*73,221,74+i*73,242,RED,2)
	label(18,284,"◆ REF   "+deck.ref_label(),23,OCHRE if deck.assigned!="" and deck.validity(deck.chosen(deck.assigned))!="LIVE" else CYAN if deck.assigned!="" else MUTED)
	label(19,304,"DISPLAY LINK  /  NO FIRE COMMAND",15,MUTED)

func _draw():
	if deck == null:return
	var pg=deck.pages[slot]
	var slip=deck.borrowed and slot==0
	var active=accepts_keyboard()
	box(-8,-9,496,378,Color("#252b2a"))
	box(-4,-5,488,370,Color("#090f10"))
	box(0,0,480,360,INK)
	box(0,0,480,48,Color("#293d39") if not slip else Color("#55503c"))
	box(0,0,6,48,OCHRE if slip else CYAN if active else GRID)
	label(16,31,["L","C","R"][slot]+"   /",23,MUTED)
	var title="FAULT RECEIPT" if slip else ["SYSTEMS","TRACK PLOT","STORES"][pg]
	label(67,33,title,29)
	label(339,30,"BORROWED" if slip else ("FOCUS" if active else "MONITOR"),17,OCHRE if slip else MUTED)
	rule(15,57,465,57,GRID)
	if active and not slip:
		rule(0,49,0,75,CYAN,4)
		rule(0,49,48,49,CYAN,4)
		rule(430,49,480,49,CYAN,4)
		rule(479,49,479,75,CYAN,4)
	if slip:draw_slip()
	elif pg==0:draw_system()
	elif pg==1:draw_plot()
	else:draw_stores()
	if slip:
		box(2,316,476,42,Color("#373c2f"))
		label(17,344,"HELD   /   L–"+PAGES[pg]+"    •    ORIGINAL PAGE SAVED",20,OCHRE)
		return
	for i in 3:
		var x=i*160
		var on=pg==i
		box(x+2,316,156,42,Color("#30413c") if on else Color("#1b2929"))
		if on:box(x+2,316,156,3,OCHRE if slip else CYAN)
		label(x+13,345,"%d  %s" % [i+1,PAGES[i]],23,PAPER if on else MUTED)


