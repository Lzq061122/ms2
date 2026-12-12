extends Node2D

const TYPE = preload("res://integration/avionics/art/BarlowCondensed-SemiBold.ttf")
const RX93_PLATE_PATH := "res://private_rx93/service_plate.png"
var rx93_plate: Texture2D
var rx93_rifle: Texture2D
const PLATE = preload("res://integration/avionics/art/service_plate.png")
const RIFLE = preload("res://integration/avionics/art/rifle.png")
const INK := Color("#101d22")
const BAR := Color("#213b40")
const HAIR := Color("#38595c")
const TEXT := Color("#e6eee1")
const QUIET := Color("#a1b9b6")
const GREEN := Color("#92e3cb")
const AMBER := Color("#ffc886")
const HOT := Color("#ff986b")
const FACE_SIZE := Vector2(600,380)
const PAGE_TAB_Y := 326
const COMPONENT_Y := 63
const COMPONENT_H := 47
const CONTACT_Y := 78
const CONTACT_H := 98
var deck
var slot := 0

func line(a: Vector2,b: Vector2,ink: Color,weight:=2.0) -> void:
	draw_line(a,b,ink,weight,true)

func label(x: float,y: float,value: String,px:=28,ink:=TEXT,width:=-1.0) -> void:
	draw_string(TYPE,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,width,px,ink)

func fill(x: float,y: float,w: float,h: float,ink: Color) -> void:
	draw_rect(Rect2(x,y,w,h),ink)

func portrait(tex: Texture2D, rect: Rect2) -> void:
	var scale_factor := minf(rect.size.x/tex.get_width(),rect.size.y/tex.get_height())
	var pixels := tex.get_size()*scale_factor
	draw_texture_rect(tex,Rect2(rect.position+(rect.size-pixels)*.5,pixels),false)

func key_color(status: String) -> Color:
	if status in ["OFFLINE","LOST","LIMIT"]:
		return HOT
	if status == "PRED":
		return AMBER
	return GREEN

func _draw() -> void:
	if deck == null or deck.state.is_empty():
		return
	var loan: bool = deck.borrowed and slot == 0
	var focused: bool = deck.focus_slot == slot and not deck.borrowed
	fill(0,0,600,380,INK)
	fill(0,0,600,53,BAR)
	fill(0,0,7,53,AMBER if loan else (GREEN if focused else HAIR))
	label(18,36,["L","C","R"][slot],28,AMBER if loan else GREEN)
	line(Vector2(46,12),Vector2(46,41),HAIR)
	label(62,38,("FAULT CHECK" if deck.loan_type == "FAULTS" else "FLIGHT CHECK") if loan else deck.PAGE_NAMES[deck.pages[slot]],34)
	if loan:
		label(446,34,"HOLD   V",24,AMBER)
	else:
		label(481,34,"ACTIVE" if focused else "MON",24,GREEN if focused else QUIET)
	if focused:
		fill(0,49,77,4,GREEN)
		fill(521,49,79,4,GREEN)
	if loan:
		draw_loan()
		return
	match deck.pages[slot]:
		0: draw_airframe()
		1: draw_plot()
		2: draw_beam()
		3: draw_flight()
	for i in 4:
		var x := i*150
		var current: bool = i == deck.pages[slot]
		fill(x+2,PAGE_TAB_Y,146,52,BAR if current else INK.lightened(.025))
		fill(x+2,PAGE_TAB_Y,146,3,GREEN if current else HAIR)
		label(x+13,363,str(i+1)+"  "+deck.TABS[i],28,TEXT if current else QUIET)

func part_value(part: Dictionary) -> String:
	var v = part.get("value")
	if v == null:
		return "—"
	if v is float or v is int:
		return str(roundi(v))+" "+str(part.get("unit",""))
	return str(v)

func draw_airframe() -> void:
	var parts: Array = deck.state.get("components",[])
	if parts.is_empty():
		label(20,148,"WAITING FOR TELEMETRY",32,AMBER)
		return
	var idx: int = deck.selected_index(slot)
	var part: Dictionary = parts[idx]
	var rear: bool = part.id == "thruster"
	var cue := key_color(part.state)
	var rect := Rect2(13,62,178,236)
	var airframe: String = deck.sim.airframe_name
	var plate := PLATE
	if airframe == "RX-93":
		if rx93_plate == null and ResourceLoader.exists(RX93_PLATE_PATH):
			rx93_plate = load(RX93_PLATE_PATH)
		plate = rx93_plate
	if plate:
		draw_texture_rect_region(plate,rect,Rect2(0,360 if rear else 0,272,360),Color("#96bebb"))
	for column in range(1,4):
		var id: String = ["thruster","arm","weapon"][column-1]
		var entry: Dictionary = deck.alert_book.get(id,{})
		if entry.is_empty() and part.id != id:
			continue
		var tint := GREEN if entry.is_empty() else HOT
		if plate:
			draw_texture_rect_region(plate,rect,Rect2(column*272,360 if rear else 0,272,360),tint)
	label(15,317,("AFT   /   " if rear else "FRONT   /   ") + airframe,18,QUIET)
	if deck.detail[slot]:
		label(219,95,str(part.name).to_upper(),36,TEXT,370)
		label(219,151,part_value(part),50,cue,364)
		label(219,197,str(part.state),36,cue)
		var source := {"hull":"BODY VELOCITY","thruster":"PORT MAIN CAPACITY","arm":"REACH FROM CENTER","weapon":"EMITTER DISCHARGES","sensor":"KITE-7 RELAY" }
		if deck.sim.fleet and deck.sim.fleet.active:
			source.hull="CORE INTEGRITY"
			source.sensor="PHYSICAL SHIELD"
		if part.state != "OK":
			var explain: Array = deck.alert_details(part)
			label(219,229,explain[0],23,AMBER)
			label(219,258,explain[1],23,QUIET)
			label(219,284,explain[2],22,GREEN)
		else:
			label(219,243,source.get(part.id,"TELEMETRY"),24,QUIET)
		label(219,313,"‹   BACK",25,GREEN)
		return
	for n in parts.size():
		if n >= 5:
			break
		var p: Dictionary = parts[n]
		var y := COMPONENT_Y+n*COMPONENT_H
		if n == idx:
			if deck.focus_slot==slot and not deck.borrowed:
				fill(207,y,376,COMPONENT_H-3,BAR)
			fill(207,y,4,COMPONENT_H-3,GREEN if deck.focus_slot==slot and not deck.borrowed else HAIR)
		var names := {"hull":"CHASSIS","thruster":"PORT JET","arm":"RIGHT ARM",
			"weapon":p.name.to_upper() if p.id=="weapon" else "","sensor":"RECEIVER"}
		if deck.sim.fleet and deck.sim.fleet.active:
			names.sensor="SHIELD"
			names.hull="CORE"
		label(220,y+31,names.get(p.id,str(p.name).to_upper()),27,TEXT,211)
		var status: String = p.state
		if p.state=="LIMIT":
			status = "%d%% LIM" % roundi(p.value) if p.unit=="%" else "%d° LIM" % roundi(p.value)
		label(440,y+31,status,26,key_color(p.state),142)
	if deck.focus_slot == slot and not deck.borrowed:
		label(219,316,"↑ ↓  PART     ↵  INSPECT",20,GREEN)

func draw_plot() -> void:
	var s: Dictionary = deck.state
	var center := Vector2(127,180)
	var r := 99.0
	for size_factor in [.5,1.0]:
		draw_arc(center,r*size_factor,0,TAU,64,HAIR,2,true)
	for i in 4:
		var d := Vector2.UP.rotated(PI*.5*i)
		line(center+d*8,center+d*r,HAIR,1)
	draw_colored_polygon(PackedVector2Array([center+Vector2(0,-8),center+Vector2(6,5),center+Vector2(-6,5)]),GREEN)
	var basis := Basis.from_euler(s.get("attitude",Vector3.ZERO))
	var contacts: Array = s.get("contacts",[])
	var scope := 300.0
	for c in contacts:
		if c.position != null:
			scope = maxf(scope,ceilf(float(c.distance)/100.0)*100.0)
	for i in contacts.size():
		var c: Dictionary = contacts[i]
		var ink := key_color(c.state)
		if c.position != null:
			var local: Vector3 = basis.inverse() * (c.position-s.position)
			var p := center+Vector2(local.x,local.z)*r/scope
			draw_circle(p,4,ink)
			label(p.x+7,p.y-3,str(i+1),18,ink)
			if c.velocity != null:
				var v: Vector3 = basis.inverse()*(c.velocity-s.velocity)
				var v2 := Vector2(v.x,v.z).limit_length(24)
				line(p,p+v2,ink,2)
		var compact:=contacts.size()>2
		var y := CONTACT_Y+i*(55 if compact else CONTACT_H)
		if compact:
			if i==deck.selected_index(slot):fill(248,y-7,336,51,BAR)
			label(258,y+15,c.id,23,GREEN if c.id==s.reference_id else TEXT)
			label(365,y+15,c.state,20,ink)
			if c.distance!=null:label(440,y+15,"%d m" % c.distance,21,QUIET)
			if c.height!=null:label(365,y+37,"ΔH %+.0f" % c.height,17,QUIET)
			continue
		if i == deck.selected_index(slot):
			if deck.focus_slot==slot and not deck.borrowed:
				fill(248,y-9,336,89,BAR)
			fill(248,y-9,4,89,GREEN if deck.focus_slot==slot and not deck.borrowed else HAIR)
		label(262,y+22,c.id,33)
		if c.id == s.get("reference_id",""):
			label(480,y+20,"◆  REF",22,GREEN)
		label(262,y+54,c.state,23,ink)
		if c.distance != null:
			label(335,y+54,"%d m   ΔH %+.0f" % [c.distance,c.height],22,QUIET)
	label(26,300,"NOSE UP   /   %d m" % int(scope),19,QUIET)
	if deck.focus_slot == slot and not deck.borrowed:
		label(252,312,"↑ ↓   ROW      ↵   ASSIGN",22,GREEN)

func draw_beam() -> void:
	var s: Dictionary = deck.state
	var rx93: bool = deck.sim.airframe_name == "RX-93"
	if not s.get("remote_units",[]).is_empty():
		label(17,92,"FIN   /   "+str(deck.sim.kit.ready_count())+" READY",24,GREEN)
		for j in 6:
			var phase:int=deck.sim.kit.units[j].state
			label(17+(j%3)*80,120+int(j/3)*23,"%d "%(j+1)+["RDY","OUT","FLY","ATK","RTN","CHG","OUT","DMG"][phase],18,AMBER if phase else GREEN)
	elif rx93:
		if rx93_rifle == null and ResourceLoader.exists("res://private_rx93/rifle.png"):
			rx93_rifle = load("res://private_rx93/rifle.png")
		if rx93_rifle:
			portrait(rx93_rifle,Rect2(13,61,251,95))
	else:
		portrait(RIFLE,Rect2(13,61,251,95))
	label(17,185,s.hand if s.get("hand","")!="" else ("BEAM RIFLE" if rx93 else "HAND BEAM"),27)
	label(19,228,"%d  SHOTS" % int(s.get("shots",0)),28,QUIET)
	label(19,268,"%d  HITS" % int(s.get("hits",0)),28,GREEN)
	line(Vector2(268,70),Vector2(268,296),HAIR)
	label(286,89,"GUIDANCE MODE",22,QUIET)
	label(286,128,s.get("weapon_mode","—"),37,GREEN)
	label(286,165,"ASSIGNED  /  ID",22,QUIET)
	label(286,199,s.get("reference_id","") if s.get("reference_id","")!="" else "NONE",32)
	label(286,234,"TRACK LOCK",22,QUIET)
	label(286,267,s.get("lock_id","") if s.get("lock_id","")!="" else "OPEN",32)
	if deck.focus_slot == slot and not deck.borrowed:
		label(285,312,"↵   CHANGE MODE",22,GREEN)

func draw_flight() -> void:
	var s: Dictionary = deck.state
	label(19,92,"VELOCITY",24,QUIET)
	label(19,153,"%.1f" % float(s.get("speed",0)),61)
	label(175,151,"m/s",28,QUIET)
	label(19,202,"ACCELERATION",23,QUIET)
	var acc: Vector3 = s.get("local_acceleration",Vector3.ZERO)
	label(19,242,"%.1f m/s²" % acc.length(),37)
	label(19,291,"COUPLED" if s.get("coupled",false) else "DECOUPLED",26,GREEN)
	var v: Vector3 = s.get("local_velocity",Vector3.ZERO)
	var cmd: Vector3 = s.get("thrust",Vector3.ZERO)
	label(290,91,"LOCAL VELOCITY",24,QUIET)
	var vals := [v.x,v.y,-v.z]
	for i in 3:
		var y := 137+i*43
		label(290,y,["RIGHT","UP","FWD"][i],22,QUIET)
		label(435,y,"%+.1f" % (0.0 if absf(vals[i])<.05 else vals[i]),29)
	label(290,290,"THRUST   %d%%" % roundi(minf(1,cmd.length())*100),25,GREEN)
	if s.get("braking",false) or s.get("auto_braking",false):
		label(290,312,"MANUAL BRAKE" if s.get("braking",false) else "AUTO BRAKE",20,AMBER)

func draw_loan() -> void:
	var faults: Array = deck.active_faults()
	if deck.loan_type == "FAULTS" and faults.size() > 0:
		var count := mini(faults.size(),3)
		for i in count:
			var p: Dictionary = faults[i]
			var y := 74+i*70
			fill(14,y,5,52,HOT)
			label(30,y+23,str(p.name).to_upper(),28)
			var explain: Array = deck.alert_details(p)
			label(30,y+50,str(explain[1])+"  /  "+str(explain[2]),22,QUIET)
			label(407,y+24,str(p.state)+"  "+part_value(p),24,HOT,183)
			label(453,y+50,"ACK" if p.acknowledged else "B ACK",20,AMBER)
	else:
		label(20,95,"SPEED",26,QUIET)
		label(270,106,"%.1f m/s" % float(deck.state.get("speed",0)),43)
		label(20,164,"CONTROL",26,QUIET)
		label(270,172,"COUPLED" if deck.state.get("coupled",false) else "DECOUPLED",36,GREEN)
		label(20,234,"LIVE CONTACTS",26,QUIET)
		var live := 0
		for c in deck.state.get("contacts",[]):
			if c.state == "LIVE":
				live += 1
		label(270,243,str(live),40)
	fill(0,303,600,77,BAR)
	label(19,352,"RELEASE V   /   RETURN TO "+deck.TABS[deck.pages[0]],29,AMBER)

func hit_command(uv: Vector2) -> Dictionary:
	var p := uv*FACE_SIZE
	if p.y >= PAGE_TAB_Y:
		return {"kind":"page","index":clampi(int(p.x/150.0),0,3)}
	if p.y < 53:
		return {"kind":"focus"}
	match deck.pages[slot]:
		0:
			if deck.detail[slot]:
				return {"kind":"back"} if p.y >= 272 else {"kind":"focus"}
			if p.x >= 205 and p.y >= COMPONENT_Y:
				var i := int((p.y-COMPONENT_Y)/COMPONENT_H)
				if i < deck.option_count(slot):
					return {"kind":"row","index":i}
		1:
			if p.x >= 245 and p.y >= CONTACT_Y-9:
				var i := int((p.y-CONTACT_Y+9)/(55 if deck.state.contacts.size()>2 else CONTACT_H))
				if i < deck.option_count(slot):
					return {"kind":"row","index":i,"id":deck.state.contacts[i].id}
		2:
			if p.x >= 275 and (p.y <= 144 or p.y>=280):
				return {"kind":"row","index":0}
	return {"kind":"focus"}
