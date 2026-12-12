extends "res://integration/avionics/overlay.gd"

const CYAN := Color("#80e4dd")
const FAULT := Color("#ff9783")
const INK := Color("#0c2129c4")
var advanced := true
var free_look := false
var limit_until := -1.0
var tape_max := 1200.0
var readings := {}
var path_live := false
var glass := Rect2()
var left := Vector2.ZERO
var right := Vector2.ZERO
var reserved: Array[Rect2] = []
var seat_mesh: MeshInstance3D
var seat_triangles := TriangleMesh.new()
var sampled_draw_us := 0
var measure_draw := false

func _ready() -> void:
	seat_mesh = deck.cabin.find_child("SeatStructure",true,false)
	if seat_mesh: seat_triangles.create_from_faces(seat_mesh.mesh.get_faces())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): measure_draw = true

# The crown monitor and the pilot eye have different fields of view.
# Transform a direction, without adding world-space range or muzzle parallax.
func optics_for(ray: Vector3) -> Dictionary:
	var lens: Vector3 = deck.outside.global_basis.transposed() * ray
	var cabin_ray: Vector3 = deck.display_ray(lens)
	var eye_ray: Vector3 = deck.eye.global_basis.transposed() * cabin_ray
	var slope := tan(deg_to_rad(deck.outside.fov) * .5)
	var sensor_size: Vector2 = deck.outside.get_viewport().get_visible_rect().size
	var on_sensor := -lens.z > 0 and absf(lens.y) <= -lens.z * slope and absf(lens.x) <= -lens.z * slope * sensor_size.aspect()
	var pixel := Vector2.INF
	if eye_ray.z < -0.00001:
		pixel = size * .5 + Vector2(eye_ray.x,-eye_ray.y) * (size.y * .5 / tan(deg_to_rad(deck.eye.fov)*.5) / -eye_ray.z)
	return {"point":pixel,"bearing":Vector2(eye_ray.x,-eye_ray.y),"sensor":on_sensor,"back":lens.z >= 0}

func inside_feed(p: Vector2) -> bool:
	var eye_pixel: Vector2 = p * deck.eye.get_viewport().get_visible_rect().size / size
	var ray: Vector3 = deck.sensor_in_cabin.transposed() * deck.eye.project_ray_normal(eye_pixel)
	var tan_y: float = tan(deg_to_rad(deck.outside.fov)*.5) * deck.zoom
	return ray.z < 0 and absf(ray.y) <= -ray.z*tan_y and absf(ray.x) <= -ray.z*tan_y*deck.outside.get_viewport().get_visible_rect().size.aspect()

func windshield_limit() -> float:
	# Keep the whole HUD above the projected top edge of all three bezels.
	var floor_y := size.y * .85
	for panel in deck.panels:
		for u in [-.055,1.055]:
			var point: Vector3 = panel.world_at(Vector2(u,-.11))
			if not deck.eye.is_position_behind(point):
				var p: Vector2 = deck.eye.unproject_position(point) * size / deck.eye.get_viewport().get_visible_rect().size
				if p.x > -size.x * .20 and p.x < size.x * 1.20:
					floor_y = minf(floor_y,p.y - 6)
	return floor_y

func clear_of_seat(p: Vector2) -> bool:
	var eye_pixel: Vector2 = p * deck.eye.get_viewport().get_visible_rect().size / size
	var ray: Vector3 = deck.eye.project_ray_normal(eye_pixel)
	var start: Vector3 = deck.eye.global_position
	if seat_mesh:
		var inverse := seat_mesh.global_transform.affine_inverse()
		if not seat_triangles.intersect_segment(inverse*start,inverse*(start+ray*6.0)).is_empty():
			return false
	for i in 2:
		var wrist: Vector3 = deck.cabin.to_global(deck.cabin.wrist_actual[i])
		var tip: Vector3 = deck.cabin.to_global(deck.cabin.fingers_world[i])
		var closest := Geometry3D.get_closest_points_between_segments(start,start+ray*6.0,wrist,tip)
		if closest[0].distance_squared_to(closest[1]) < .046*.046:
			return false
	return true

func in_glass(p: Vector2, limit: float) -> bool:
	return p.is_finite() and p.y < limit and Rect2(Vector2(12,10),size-Vector2(24,24)).has_point(p) and inside_feed(p) and clear_of_seat(p)

func layout() -> void:
	var bottom := windshield_limit()
	# Find a rectangle whose corners all lie inside the convex optical aperture.
	var field := Rect2(Vector2(size.x*.10,35),Vector2(size.x*.80,bottom-41))
	if field.size.y < 32:
		glass = Rect2()
		return
	for tries in 16:
		var a := field.position
		var b := field.end
		if inside_feed(a) and inside_feed(b) and inside_feed(Vector2(a.x,b.y)) and inside_feed(Vector2(b.x,a.y)) and clear_of_seat(a) and clear_of_seat(b) and clear_of_seat(Vector2(a.x,b.y)) and clear_of_seat(Vector2(b.x,a.y)):
			glass = field
			return
		var x := 0.0
		var y := 0.0
		if not inside_feed(Vector2(a.x,field.get_center().y)): x += 1
		if not inside_feed(Vector2(b.x,field.get_center().y)): x -= 1
		if not inside_feed(Vector2(field.get_center().x,a.y)): y += 1
		if not inside_feed(Vector2(field.get_center().x,b.y)): y -= 1
		var inset := field.size * .055
		field = Rect2(field.position+inset+Vector2(x,y)*inset, field.size-inset*2)
	glass = Rect2()

func _draw() -> void:
	if deck == null or deck.state.is_empty() or not is_instance_valid(deck.outside):
		return
	var started := Time.get_ticks_usec() if measure_draw else 0
	layout()
	reserved.clear()
	var mid := glass.get_center()
	var spread := minf(244.0+110.0*(float(deck.zoom)-1.0),glass.size.x*.36)
	left = Vector2(mid.x-spread,mid.y-10)
	right = Vector2(mid.x+spread,mid.y-10)
	if detailed():
		reserved.append(Rect2(left-Vector2(132,91),Vector2(216,196)))
		reserved.append(Rect2(right-Vector2(44,91),Vector2(134,196)))
	var sol := aim_solution(deck.state)
	if sol.get("visible",false):
		reserved.append(Rect2(Vector2(sol.actual)-Vector2(16,16),Vector2(32,32)))
	super._draw()
	if deck.sim.fleet and deck.sim.fleet.active:
		var battle=deck.sim.fleet
		var inbound:bool=battle.d.returning
		if inbound or battle.stage<2:
			var waypoint:Vector3=battle.d.GATE if inbound else battle.SEARCH
			var ray:Vector3=deck.outside.global_position.direction_to(waypoint)
			var projection:=optics_for(ray)
			var point:Vector2=projection.point
			var color:=CYAN if inbound else AMBER
			if not projection.sensor or not in_glass(point,windshield_limit()-14):
				var bearing:Vector2=projection.bearing.normalized()
				if bearing.length()<.01:bearing=Vector2.DOWN
				point=mid+bearing*Vector2(157,79)
				chevron(point,bearing,color)
			else:outline(point,21,color,PI*.16,PI*.84)
			text_at(point+Vector2(-25,39),"A1 DOCK" if inbound else "SEARCH",14,color)
	if measure_draw: sampled_draw_us = Time.get_ticks_usec()-started

func detailed() -> bool:
	return advanced and glass.size.x >= 530 and glass.size.y >= 220

func track_label(p: Vector2, x: float, width: float) -> Vector2:
	for pos in [Vector2(x,p.y-13),p+Vector2(-width-17,-13),p+Vector2(16,24),p+Vector2(-width-17,24),p+Vector2(18,-32)]:
		var box := Rect2(Vector2(pos)-Vector2(0,16),Vector2(width,20))
		if not in_glass(box.position,windshield_limit()) or not in_glass(box.end,windshield_limit()):
			continue
		if reserved.any(func(r): return r.intersects(box)):
			continue
		reserved.append(box)
		return pos
	return Vector2.INF

func tick(a: Vector2, b: Vector2, ink:=DIM, width:=1.25) -> void:
	stroke(a,b,ink,width)

func chevron(p: Vector2, d: Vector2, col: Color) -> void:
	var side := d.orthogonal()
	tick(p-d*8+side*4,p,col,2)
	tick(p,p-d*8-side*4,col,2)

func speed_y(value: float) -> float:
	# Expand the docking and training ranges, retaining one common scale.
	var v := clampf(value,0,tape_max)
	var position_y := v/60.0 if v<60 else (1.0+(v-60)/240.0 if v<300 else 2.0+(v-300)/450.0)
	return left.y+61-position_y*29.0

# Cut-corner readout, with a single registration mark on its leading edge.
func plaque(p: Vector2, w: float, h: float, accent: Color) -> void:
	var points := PackedVector2Array([p,p+Vector2(w-5,0),p+Vector2(w,5),p+Vector2(w,h),p+Vector2(0,h)])
	draw_colored_polygon(points,INK)
	tick(p,p+Vector2(15,0),accent,1.6)
	tick(p,p+Vector2(0,h),accent,1.6)

func speed_tape(s: Dictionary) -> void:
	tape_max = s.max_speed
	var x := left.x
	plaque(left+Vector2(-99,-88),100,20,GREEN)
	text_at(left+Vector2(-93,-73),"VELOCITY    M/S",14,GREEN)
	var base := Vector2(x,speed_y(0))
	var top := Vector2(x,speed_y(tape_max))
	tick(base,top,DIM)
	for i in 13:
		var v: int = [0,20,40,60,140,220,300,450,600,750,900,1050,1200][i]
		var y := speed_y(v)
		var major := i%3==0
		tick(Vector2(x-(10 if major else 5),y),Vector2(x,y))
		if major: text_at(Vector2(x-36,y+4),str(v),12,DIM)
	var actual := speed_y(s.speed)
	readings.tape_y = [actual,speed_y(s.speed_limit),speed_y(0),speed_y(tape_max)]
	tick(base,Vector2(x,actual),CYAN,3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(x+1,actual),Vector2(x+8,actual-4),Vector2(x+8,actual+4)]),PAPER)
	plaque(left+Vector2(-132,-21),91,38,CYAN)
	text_at(left+Vector2(-125,9),"%04.1f"%s.speed,30,PAPER)
	var lim := Vector2(x+10,speed_y(s.speed_limit))
	var hot: bool = s.sim_time<limit_until or s.speed>s.speed_limit+.18
	tick(lim,lim+Vector2(10,0),AMBER,2.0)
	tick(lim,lim+Vector2(0,5),AMBER,2.0)
	text_at(lim+Vector2(14,4),"LIM %d"%roundi(s.speed_limit),16 if hot else 13,AMBER)
	if s.coupled:
		var target := Vector2(x-2,speed_y(Vector3(s.requested_velocity_world).length()))
		chevron(target,Vector2.RIGHT,CYAN)
		text_at(left+Vector2(-106,36),"CMD %02d"%roundi(Vector3(s.requested_velocity_world).length()),14,CYAN)
	if s.speed>tape_max+.01: text_at(top+Vector2(0,-3),"OVR",15,AMBER)
	var o := left+Vector2(-8,87)
	var move: Vector3 = s.move_command
	for d in [Vector2.RIGHT,Vector2.DOWN]:
		tick(o-d*12,o+d*12,DIM)
	var dot := o+Vector2(move.x,-move.y)*12
	draw_circle(dot,3.2,CYAN,true,-1,true)
	text_at(o+Vector2(22,5),"FWD" if move.z<-.01 else ("REV" if move.z>.01 else "AXES"),13,DIM)

func propulsion(s: Dictionary) -> void:
	var delivered := 0.0
	var capacity := 0.0
	var rated := 0.0
	for jet in s.thrusters:
		delivered += float(jet.actual_force)
		capacity += float(jet.rated_force)*float(jet.health)
		rated += float(jet.rated_force)
	var load_fraction := delivered/rated if rated>0 else 0.0
	readings.load_fraction = load_fraction if capacity>0 else null
	var g := Vector3(s.acceleration).length()/9.80665
	var o := right+Vector2(0,-21)
	plaque(right+Vector2(-33,-88),102,20,GREEN)
	text_at(right+Vector2(-27,-73),"PROPULSION",14,GREEN)
	for n in 18:
		var a := deg_to_rad(135+n*15)
		var d := Vector2.from_angle(a)
		tick(o+d*23,o+d*(31 if n%3==0 else 28),CYAN if n < ceili(load_fraction*18) else DIM,2.4)
	var pointer := Vector2.from_angle(deg_to_rad(135+255*load_fraction))
	tick(o+pointer*15,o+pointer*22,CYAN,2)
	text_at(o+Vector2(-17,7),"%02d"%roundi(load_fraction*100) if capacity>0 else "—",22,PAPER)
	text_at(o+Vector2(36,-5),"LOAD %",13,GREEN)
	text_at(o+Vector2(36,12),"AVL %d%%"%roundi(100*capacity/rated),13,AMBER if s.thruster_fault else DIM)
	text_at(right+Vector2(38,32),"%.0f kN"%(Vector3(s.actual_force_world).length()*.001),14,PAPER)
	text_at(right+Vector2(-27,32),"%.2f"%g,24,PAPER)
	text_at(right+Vector2(18,32),"G",14,DIM)
	var authority: float = s.translation_authority
	var caption := drive_label(s)
	if caption=="" and authority<.98: caption="SAT"
	if caption!="":
		tick(right+Vector2(-24,42),right+Vector2(20,42),AMBER,2)
		text_at(right+Vector2(-23,60),caption,16,AMBER)
	if s.stop_estimate and (s.braking or s.speed > 60):
		var distance: float = s.speed*s.speed/(2*s.brake_capacity)
		var label := "%.1f km"%(distance/1000) if distance>=1000 else "%.0f m"%distance
		text_at(right+Vector2(-23,78),"X   %.1f s   %s"%[s.speed/s.brake_capacity,label],14,PAPER)
	elif s.speed>60:
		text_at(right+Vector2(-23,78),"X   EST  —",14,AMBER)

func drive_label(s: Dictionary) -> String:
	if s.braking: return "AUTO BRK" if s.auto_braking else "X  BRAKE"
	if s.boost_limited: return "BOOST  LIM" if s.boost_active else "REQ  LIM"
	if s.boost_input: return "BOOST" if s.boost_active else "BOOST  REQ"
	return ""

func attitude(s: Dictionary, mid: Vector2) -> void:
	var nose: Vector3 = s.hull_forward
	var flat := Vector2(nose.x,-nose.z).length()
	var p := Vector2(mid.x,glass.position.y+27)
	var caption := "TRN   —"
	if flat>.015:
		var heading := wrapf(rad_to_deg(atan2(nose.x,-nose.z)),0,360)
		caption = "TRN   %03d°"%posmod(roundi(heading),360)
		for offset in range(-3,4):
			var rel := offset*5.0-fmod(heading,5.0)
			var q := p+Vector2(rel*3,12)
			tick(q,q+Vector2(0,5 if offset%2==0 else 3))
	text_at(p-Vector2(31,0),caption,16,PAPER)
	var roll_axis := nose.cross(Vector3.UP)
	if flat>.015:
		var bank := Vector3(s.hull_up).signed_angle_to(roll_axis.normalized().cross(nose),nose)
		var dial := p+Vector2(110,-3)
		var arm := Vector2.RIGHT.rotated(bank)*12
		outline(dial,14,DIM,.16,PI-.16)
		tick(dial-arm,dial+arm,GREEN,2)
		draw_circle(dial-arm,2.4,PAPER)
	text_at(p+Vector2(136,0),"P %+.0f°"%rad_to_deg(asin(clampf(nose.y,-1,1))),14,DIM)

func flight_path(s: Dictionary) -> void:
	path_live = s.speed > (.15 if path_live else .35)
	readings.path_state = "STILL"
	if not path_live: return
	var ray := Vector3(s.velocity).normalized()
	var projected := optics_for(ray)
	var drift := rad_to_deg(ray.angle_to(s.hull_forward))
	var p: Vector2 = projected.point
	if projected.sensor and in_glass(p,windshield_limit()-10):
		var barrel := project(s.muzzle_impact_point)
		var radius := 18.0 if barrel.is_finite() and barrel.distance_to(p)<20 else 6.0
		readings.path_radius = radius
		outline(p,radius,CYAN)
		for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
			tick(p+d*radius,p+d*(radius+(6 if d==Vector2.UP else 10)),CYAN,2)
		readings.path_state = "VISIBLE"
		readings.path_px = p * capture_scale()
	else:
		var d := Vector2(projected.bearing).normalized()
		if d.length_squared()<.01: d=Vector2.DOWN
		var name_ := "BACK" if projected.back else ("MASK" if projected.sensor and p.is_finite() and Rect2(Vector2.ZERO,size).has_point(p) else "EDGE")
		readings.path_state = name_
		# Use the central open space between the tapes, outside the fire-control marks.
		var half_span := Vector2(minf(glass.size.x*.19,190),minf(glass.size.y*.28,78))
		var travel := minf(half_span.x/maxf(absf(d.x),.001),half_span.y/maxf(absf(d.y),.001))
		var marker := glass.get_center()+d*travel
		chevron(marker,d,CYAN)
		text_at(marker+Vector2(9,7),"V / "+name_,14,CYAN)
	text_at(left+Vector2(-107,91),"DRIFT %03d°"%roundi(drift),14,CYAN)

func draw_instruments(s: Dictionary, _direction: Vector3, _bottom: float, _mid: Vector2, ref: String) -> void:
	readings = {"advanced":advanced,"path_state":"HIDDEN","draw_us_previous":sampled_draw_us,"safe_xy":glass.position,"safe_size":glass.size}
	if glass.size.x<250 or glass.size.y<65:
		var status := "CPL" if s.coupled else "DCPL"
		var path := "OPTIC MASK"
		status+="   "+drive_label(s)
		if advanced and s.speed>.35:
			var v := optics_for(Vector3(s.velocity).normalized())
			readings.path_state = "BACK" if v.back else "MASK"
			path += "   /   V "+str(readings.path_state)
		text_at(Vector2(18,80),"%04.1f m/s   LIM %d   %s   %s   ·   %s"%[s.speed,s.speed_limit,status,"GUN" if s.independent_aim else "FOLLOW",path],16,AMBER)
		alert_strip(s,Vector2(18,104),ref)
		return
	var mid := glass.get_center()
	var top := Vector2(mid.x,glass.position.y+27)
	var mode := "CPL" if s.coupled else "DCPL"
	var grip := "GUN" if s.independent_aim else "FOLLOW"
	var status := "%s   /   %s"%[mode,grip]
	var handling := "2H" if s.two_handed else "1H"
	if not s.weapon_raised: handling = "CARRY"
	elif not s.ready: handling += "  SET"
	var handle_at := top+Vector2(212,0) if detailed() else top+Vector2(-155,24)
	text_at(handle_at,handling+"   %02d°"%roundi(rad_to_deg(s.aim_limit)),16,GREEN if s.ready else AMBER)
	if deck.zoom > 1.001:
		var zoom_at := top+Vector2(-350,0) if detailed() else handle_at+Vector2(100,0)
		plaque(zoom_at-Vector2(5,16),101,22,CYAN)
		text_at(zoom_at,"FOCUS  %.2f×"%deck.zoom,16,CYAN)
		var sol := aim_solution(s)
		if not sol.get("visible",false):
			var ray: Vector3 = deck.outside.global_position.direction_to(s.muzzle_impact_point)
			var edge := Vector2(optics_for(ray).bearing).normalized()
			var tip := mid + edge * Vector2(138,64)
			chevron(tip,edge,AMBER)
			text_at(tip+Vector2(10,6),"GUN",13,AMBER)
		elif s.independent_aim and not sol.get("request_visible",false):
			var ray: Vector3 = deck.outside.global_position.direction_to(sol.request_world)
			var edge := Vector2(optics_for(ray).bearing).normalized()
			var tip := mid + edge * Vector2(140,64)
			chevron(tip,edge,AMBER)
			text_at(tip+Vector2(10,6),"REQ",13,AMBER)
	if not detailed(): status+="    "+drive_label(s)
	if free_look: status+="   LOOK"
	elif deck.pointer_active: status+="   SAFE"
	if detailed():
		var axis := optics_for(-deck.outside.global_basis.z)
		var nose_mark := optics_for(s.hull_forward)
		if in_glass(axis.point,windshield_limit()) and (not Vector2(nose_mark.point).is_finite() or Vector2(axis.point).distance_to(nose_mark.point)>18):
			var crosshair: Vector2 = axis.point
			tick(crosshair+Vector2(-7,-5),crosshair+Vector2(-7,0),DIM)
			tick(crosshair+Vector2(7,-5),crosshair+Vector2(7,0),DIM)
		speed_tape(s)
		propulsion(s)
		attitude(s,mid)
		plaque(top+Vector2(-227,-17),146 if free_look or deck.pointer_active else 110,23,CYAN)
		text_at(top+Vector2(-219,0),status,16,GREEN if s.coupled else CYAN)
		flight_path(s)
	else:
		text_at(top+Vector2(-155,0),"%04.1f m/s    LIM %d    %s"%[s.speed,s.speed_limit,status],20,PAPER)
	var selected: Dictionary = deck.contact_by_id(ref)
	if selected.get("position") != null and not in_glass(project(selected.position),windshield_limit()):
		var dir: Vector3 = deck.outside.global_position.direction_to(selected.position)
		var side := optics_for(dir)
		var cue := Vector2(side.bearing).normalized()
		if cue.is_zero_approx(): cue = Vector2.DOWN
		var at := glass.get_center()+Vector2(cue.x*glass.size.x*.39,cue.y*glass.size.y*.30)
		chevron(at,cue,AMBER)
		text_at(at+Vector2(-24,16),ref+"  AFT" if side.back else ref,13,AMBER)
	if s.independent_aim and s.aim_limited:
		text_at(mid+Vector2(-66,68),"ARM LIMIT   %02d°"%roundi(rad_to_deg(s.aim_limit)),16,AMBER)
	alert_strip(s,Vector2(mid.x-150,glass.end.y-8),ref)

func alert_strip(s: Dictionary, p: Vector2, ref: String) -> void:
	var alerts: Array = deck.active_faults()
	var msg := ""
	var ink := PAPER
	if not alerts.is_empty():
		var a: Dictionary = alerts[0]
		var names := {"arm":"R ARM  /  ARC 7°","thruster":"PORT JET  /  THRUST 18%","sensor":"RECEIVER  /  LINK LOST"}
		if deck.sim.fleet and deck.sim.fleet.active:names.sensor="SHIELD  /  OPEN"
		msg = str(names.get(a.id,a.name))+"    "+("ACK" if a.acknowledged else "B ACK")+"   ·   V"
		if alerts.size()>1: msg += "   +%d"%(alerts.size()-1)
		ink = FAULT if a.priority>=3 else AMBER
	elif not ref.is_empty() and deck.contact_by_id(ref).get("state","")=="LOST":
		msg = ref+"   /   TRACK LOST"
		ink = AMBER
	elif deck.pointer_active:
		msg = "PANEL CONTROL   /   FIRE SAFE"
	elif deck.id_held and not deck.preview.is_empty():
		msg = ("RELEASE Y   /   " if deck.preview_age>=deck.PREVIEW_SECONDS else "HOLD Y   /   ")+deck.preview
	elif deck.message_age>0:
		msg = deck.message
	if not get_window().has_focus(): msg = "INPUT SUSPENDED" + ("   /   "+msg if msg!="" else "")
	if msg!="":
		tick(p-Vector2(9,12),p-Vector2(9,-2),ink,3)
		text_at(p,msg,16,ink)
