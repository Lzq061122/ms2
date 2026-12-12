extends Control

const TYPE = preload("res://integration/avionics/art/BarlowCondensed-SemiBold.ttf")
const GREEN := Color("#b5f5d8")
const AMBER := Color("#ffd193")
const PAPER := Color("#e3f1dd")
const SHADOW := Color(.015,.035,.045,.90)
const DIM := Color(.59,.80,.72,.68)
var deck

func text_at(p: Vector2,s: String,px:=18,col:=GREEN) -> void:
	draw_string_outline(TYPE,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,3,SHADOW)
	draw_string(TYPE,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func stroke(a: Vector2,b: Vector2,color: Color,px:=1.7) -> void:
	draw_line(a,b,SHADOW,px+2.1,true)
	draw_line(a,b,color,px,true)

func outline(p: Vector2,r: float,color: Color,from_angle:=0.0,to_angle:=TAU) -> void:
	draw_arc(p,r,from_angle,to_angle,36,SHADOW,3,true)
	draw_arc(p,r,from_angle,to_angle,36,color,1.4,true)

func project(point: Vector3) -> Vector2:
	var cam: Camera3D = deck.outside
	if not deck.inside_optic(point):
		return Vector2.INF
	var lens_ray := cam.global_basis.inverse() * cam.global_position.direction_to(point)
	var glass_point: Vector3 = deck.eye.global_position + deck.sensor_in_cabin * lens_ray * 6.0
	if deck.eye.is_position_behind(glass_point):
		return Vector2.INF
	return deck.eye.unproject_position(glass_point) * size / deck.eye.get_viewport().get_visible_rect().size

func in_glass(p: Vector2,limit: float) -> bool:
	return p.is_finite() and Rect2(10,10,size.x-20,limit-18).has_point(p)

func windshield_limit() -> float:
	var result := size.y*.89
	if deck.panels.size() == 3:
		var top: Vector3 = deck.panels[1].world_at(Vector2(.5,0))
		if not deck.eye.is_position_behind(top):
			var p: Vector2 = deck.eye.unproject_position(top)
			if p.y>size.y*.25 and absf(p.x-size.x*.5)<size.x*.47:
				result = minf(result,p.y-8)
	return result

func trace(p: Vector2,ink: Color,assigned: bool,locked: bool) -> void:
	var gap := 7.0
	var length := 6.0
	for sign_x in [-1,1]:
		for sign_y in [-1,1]:
			var corner := p+Vector2(sign_x*gap,sign_y*gap)
			stroke(corner,corner+Vector2(-sign_x*length,0),ink)
			stroke(corner,corner+Vector2(0,-sign_y*length),ink)
	if assigned:
		var q := p+Vector2(0,-17)
		draw_colored_polygon(PackedVector2Array([q+Vector2(0,-4),q+Vector2(4,0),q+Vector2(0,4),q-Vector2(4,0)]),ink)
	if locked:
		outline(p,13,AMBER)

# Canvas-items stretch keeps the game aspect inside the native window.
# Proof PNGs contain the centered content rectangle, without the window bars.
func capture_scale() -> float:
	var ratio := Vector2(get_window().size) / size
	return minf(ratio.x,ratio.y)

func aim_solution(s: Dictionary) -> Dictionary:
	var actual: Variant = s.get("muzzle_impact_point")
	if actual == null or not is_instance_valid(deck.outside):
		return {}
	var barrel: Vector3 = s.muzzle_position
	var range_m := barrel.distance_to(actual)
	var request: Vector3 = barrel + Vector3(s.pointer_request_world).normalized() * range_m
	var actual_pos := project(actual)
	var request_pos := project(request)
	var bottom := windshield_limit()
	var output_scale := capture_scale()
	var visible_actual := in_glass(actual_pos,bottom)
	var visible_request: bool = s.independent_aim and in_glass(request_pos,bottom)
	return {
		"actual":actual_pos, "request":request_pos, "range_m":range_m,
		"actual_world":actual, "request_world":request,
		"actual_px":actual_pos*output_scale if visible_actual else null,
		"request_px":request_pos*output_scale if visible_request else null,
		"visible":visible_actual, "request_visible":visible_request,
		"limited":s.aim_limited, "mode":"GUN" if s.independent_aim else "FOLLOW",
	}

func draw_gun(s: Dictionary, camera: Camera3D, bottom: float) -> void:
	var sol := aim_solution(s)
	if sol.is_empty():
		return
	var point: Vector2 = sol.actual
	var request: Vector2 = sol.request
	if sol.visible:
		for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN]:
			stroke(point+d*7,point+d*13,PAPER,2.0)
		# The short leader separates the barrel marker from a coincident target bracket.
		stroke(point+Vector2(8,7),point+Vector2(16,15),PAPER,1.2)
	if sol.request_visible:
		var color := AMBER if sol.limited else GREEN
		var radius := 5.0
		for n in 4:
			var a := Vector2.RIGHT.rotated(n*PI/2)*radius
			var b := Vector2.RIGHT.rotated((n+1)*PI/2)*radius
			stroke(request+a,request+b,color,1.6)
	if s.weapon_mode == "AREA":
		var barrel: Vector3 = s.muzzle_position
		var center := project(barrel + Vector3(s.aim_direction)*float(sol.range_m))
		if not in_glass(center,bottom):
			return
		var rim: Vector3 = s.aim_direction.rotated(camera.global_basis.y,s.area_angle)
		var edge := project(barrel + rim * float(sol.range_m))
		if edge.is_finite():
			var radius := center.distance_to(edge)
			for n in 4:
				outline(center,radius,DIM,n*PI*.5+.32,n*PI*.5+.82)

func _draw() -> void:
	if deck == null or deck.state.is_empty() or not is_instance_valid(deck.outside):
		return
	var s: Dictionary = deck.state
	var camera: Camera3D = deck.outside
	var mid := size*.5
	var bottom := windshield_limit()
	var sight := mid
	if deck.looking_at_signal() and in_glass(sight,bottom):
		stroke(sight+Vector2(-11,0),sight+Vector2(-6,0),DIM)
		stroke(sight+Vector2(6,0),sight+Vector2(11,0),DIM)
		draw_circle(sight,1.3,GREEN)
		var eye_contact: String = deck.sight_id()
		if not deck.pointer_active and not deck.borrowed and not deck.id_held:
			if deck.assists_enabled and not eye_contact.is_empty():
				text_at(sight+Vector2(-75,40),"Y  /  CHECK ID",15,GREEN)
			else:
				text_at(sight+Vector2(16,19),"VIEW",13,DIM)
	var body_direction: Vector3 = s.hull_forward
	var nose := project(camera.global_position+body_direction*500)
	if in_glass(nose,bottom):
		stroke(nose+Vector2(-12,-4),nose+Vector2(-5,2),GREEN)
		stroke(nose+Vector2(-5,2),nose+Vector2(5,2),GREEN)
		stroke(nose+Vector2(5,2),nose+Vector2(12,-4),GREEN)
	if s.get("assist_point") != null:
		var guide := project(s.assist_point)
		if in_glass(guide,bottom):
			outline(guide,9,AMBER)
			stroke(guide-Vector2(3,0),guide+Vector2(3,0),AMBER)
	var ref: String = s.get("reference_id","")
	var visible_tracks: Array = []
	for c in s.get("contacts",[]):
		if c.position == null:
			continue
		var p := project(c.position)
		if not in_glass(p,bottom-12):
			continue
		visible_tracks.append({"track":c,"screen":p})
	visible_tracks.sort_custom(func(a,b): return a.screen.x<b.screen.x)
	for i in visible_tracks.size():
		var c: Dictionary = visible_tracks[i].track
		var p: Vector2 = visible_tracks[i].screen
		var col := AMBER if c.state=="PRED" else GREEN
		trace(p,col,c.id==ref,c.id==s.get("lock_id",""))
		var tag: String = c.id
		if c.state=="PRED":
			tag += "  COAST"
		if c.id==s.get("lock_id",""):
			tag += "  LOCK"
		var width := TYPE.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		var label_x := p.x+14
		if i+1<visible_tracks.size() and visible_tracks[i+1].screen.x-label_x<width+28:
			label_x=p.x-width-15
		var label := track_label(p, label_x, width)
		if label.is_finite():
			text_at(label,tag,18,col)
	# The barrel marks stay visible when sensor, aim assist, lock and impact share one point.
	draw_gun(s,camera,bottom)
	draw_instruments(s, body_direction, bottom, mid, ref)

func draw_instruments(s: Dictionary, body_direction: Vector3, bottom: float, mid: Vector2, ref: String) -> void:
	var pad := Vector2(size.x*.044,maxf(30,size.y*.072))
	var speed := float(s.get("speed",0))
	text_at(pad,"%03d" % roundi(speed),28)
	text_at(pad+Vector2(44,0),"m/s",16)
	var mode := "CPL" if s.get("coupled",false) else "DRIFT"
	text_at(pad+Vector2(0,21),mode,17,GREEN if mode=="CPL" else AMBER)
	var hdg := posmod(roundi(rad_to_deg(atan2(body_direction.x,-body_direction.z))),360)
	var roll := roundi(rad_to_deg(s.get("attitude",Vector3.ZERO).z))
	var pitch := roundi(rad_to_deg(asin(clampf(body_direction.y,-1,1))))
	text_at(Vector2(size.x*.48,pad.y),"%03d°" % hdg,21)
	text_at(Vector2(size.x*.68,pad.y),"P %+.0f°   R %+.0f°" % [pitch,roll],16,DIM)
	var status_xy := Vector2(size.x*.82,pad.y)
	var independent: bool = s.get("independent_aim",false)
	if independent:
		var reach := roundi(rad_to_deg(float(s.aim_limit)))
		if s.get("aim_limited",false):
			var message := "DAMAGED ARM" if s.get("arm_fault",false) else "ARM LIMIT"
			text_at(status_xy,"%s   %d°" % [message,reach],17,AMBER)
		else:
			text_at(status_xy,"ARM ARC   %d°" % reach,15,DIM)
	var faults: Array = deck.active_faults()
	if faults.size()>0:
		var alert: Dictionary = faults[0]
		for entry in faults:
			if not entry.acknowledged:
				alert = entry
				break
		var status := "ACK" if alert.acknowledged else "B ACK"
		text_at(pad+Vector2(0,54),"%s   %s   ·   %s" % [str(alert.name).to_upper(),alert.state,status],19,AMBER)
		var more := "   +%d" % (faults.size()-1) if faults.size()>1 else ""
		var hint := "   /   V DETAILS" if deck.assists_enabled and not deck.borrowed else ""
		text_at(pad+Vector2(0,73),str(deck.alert_details(alert)[1])+more+hint,15,AMBER)
	var ref_state: Dictionary = deck.contact_by_id(ref)
	if ref_state.get("state","") == "LOST":
		var prompt: String = "Z  ·  FOCUS LEFT"
		if deck.focus_slot==0:
			if deck.pages[0] != 1:
				prompt = "2  ·  OPEN PLOT"
			else:
				var index: int = deck.selected_index(0)
				if deck.option_count(0) and s.contacts[index].state=="LIVE":
					prompt = "ENTER  ·  ASSIGN " + str(s.contacts[index].id)
				else:
					prompt = "↑ ↓  ·  SELECT LIVE ROW"
		text_at(pad+Vector2(0,86),"REF  "+ref+"  LOST",20,AMBER)
		text_at(pad+Vector2(0,108),prompt,18,AMBER)
	var cue := ""
	if deck.pointer_active:
		cue = "TOUCH PENDING" if not deck.pending_touch.is_empty() else "PANEL CONTROL   /   FIRE SAFE"
	elif not deck.preview.is_empty():
		cue = ("RELEASE Y   /   ASSIGN " if deck.preview_age>=deck.PREVIEW_SECONDS else "HOLD Y   /   VERIFY ")+deck.preview
	elif deck.message_age>0:
		cue = deck.message
	if not cue.is_empty():
		var w := TYPE.get_string_size(cue,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
		text_at(Vector2((size.x-w)*.5,minf(bottom-22,mid.y+84)),cue,19,AMBER if deck.borrowed or not deck.preview.is_empty() else PAPER)

func track_label(p: Vector2, x: float, width: float) -> Vector2:
	return Vector2(clampf(x,10,size.x-width-10),maxf(28,p.y-8))
