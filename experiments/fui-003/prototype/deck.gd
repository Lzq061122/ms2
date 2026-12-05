extends Node2D
const Face = preload("res://instrument.gd")
const RANGE = preload("res://art/range.jpg")
const CAST = preload("res://art/casting.png")
const BOLD = Face.BOLD
const LIGHT = Face.LIGHT
const HUD = Color("#c3f4db")
const MUTE = Color("#a1c3b7")
const DARK = Color("#132321")
const AMBER = Color("#ffd08b")
const CASES = ["A","B","C","D"]
var cases: Dictionary
var config: Dictionary
var tracks: Array = []
var samples := {}
var scenario := "A"
var pages := [1,0,2]
var rows := [[0,0,0],[0,0,0],[0,0,0]]
var detail := [false,false,false]
var focus_slot := 1
var faces := []
var transforms := []
var assisted := true
var ledger := false
var kite_feed := true
var borrowed := false
var preview := ""
var assigned := ""
var cursor := false
var zoom := false
var receiving := true
var yaw := 0.0
var throttle := 30
var preview_at := 0.0
const READBACK_HOLD_S := 0.25
var pilot := Vector2.ZERO
var left := false
var right := false
var clock := 0.0
var last_sample := -1.0
var note := ""
var until := 0.0
var dest := ""
var frame_dir := ""
var next_frame := 0.0
var number := 0
var log_file: FileAccess
var help_open := false
var feedback=preload("res://feedback.gd").new()

func _ready():
	cases=JSON.parse_string(FileAccess.get_file_as_string("res://fixture.json")).states
	config=JSON.parse_string(FileAccess.get_file_as_string("res://signals.json"))
	tracks=config.tracks
	for i in 3:
		var face=Face.new()
		face.deck=self
		face.slot=i
		add_child(face)
		faces.append(face)
	# Parallel glass faces. Side faces have a slight projected roll on the casting.
	transforms=[Transform2D(0.060,Vector2(.823,.823),0,Vector2(32,457)),Transform2D(0,Vector2(1.025,1.025),0,Vector2(474,438)),Transform2D(-0.060,Vector2(.823,.823),0,Vector2(1016,481))]
	layout()
	var overlay=preload("res://overlay.gd").new()
	overlay.z_index=10
	add_child(overlay)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="):dest=arg.trim_prefix("--proof=")
		if arg.begins_with("--frames="):frame_dir=arg.trim_prefix("--frames=")
	if dest!="":
		DirAccess.make_dir_recursive_absolute(dest)
		log_file=FileAccess.open(dest.path_join("inputs.jsonl"),FileAccess.WRITE)
	add_child(feedback)
	if frame_dir!="":
		DirAccess.make_dir_recursive_absolute(frame_dir)
		feedback.start_capture(dest.path_join("mixer.wav"))
	get_window().focus_exited.connect(on_focus_out)
	resample()
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN

func layout():
	for i in faces.size():
		faces[i].visible=not zoom or i==focus_slot
		faces[i].transform=Transform2D(0,Vector2(2.15,2.15),0,Vector2(204,58)) if zoom and i==focus_slot else transforms[i]
func telemetry():return cases[scenario]
func row(i):return rows[i][pages[i]]
func resample():
	for t in tracks:
		if t.id=="KITE-7" and not kite_feed:continue
		samples[t.id]={"point":Vector2(t.x_m+t.vx_mps*clock,t.z_m),"velocity":Vector2(t.vx_mps,0),"time":clock}
	last_sample=clock
func validity(t):
	var age=clock-samples[t.id].time
	if receiving and (t.id!="KITE-7" or kite_feed) and age<=float(config.sample_interval_s)+0.02:return "LIVE"
	return "COAST" if age<float(config.coast_limit_s) else "LOST"
func estimate(t):
	var s=samples[t.id]
	return s.point + s.velocity*minf(clock-s.time,config.coast_limit_s) - pilot
func bearing(t):
	var v=estimate(t)
	return wrapf(rad_to_deg(atan2(v.x,v.y))-yaw,-180,180)
func chosen(id):
	for t in tracks:
		if t.id==id:return t
	return {}
func gated():
	var closest=""
	var distance=float(config.gate_deg)
	for t in tracks:
		var deg=absf(bearing(t))
		if validity(t)=="LIVE" and deg<distance:
			closest=t.id
			distance=deg
	return closest
func ref_label():
	if assigned=="":return "UNASSIGNED"
	return assigned+"   "+validity(chosen(assigned))
func say(s):
	note=s
	until=clock+2.3
	if s.begins_with("REFERENCE ACCEPTED"):feedback.play_cue("accept")
	elif s.begins_with("CANCELLED") or s.begins_with("REFERENCE REJECTED"):feedback.play_cue("reject")
func cancel_modes():
	borrowed=false
	preview=""
	cursor=false
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
func on_focus_out():
	cancel_modes()
	left=false
	right=false
	if log_file:record("focus out")
func page(slot,p):
	focus_slot=slot
	pages[slot]=p
	detail[slot]=false
	layout()
func select_row(i):
	if row(focus_slot)!=i and note.begins_with("REFERENCE REJECTED"):
		note=""
	rows[focus_slot][pages[focus_slot]]=i
func activate():
	var p=pages[focus_slot]
	if p==0:detail[focus_slot]=true
	elif p==1:
		var t=tracks[row(focus_slot)]
		if validity(t)=="LIVE":
			assigned=t.id
			say("REFERENCE ACCEPTED   /   "+assigned)
		else:say("REFERENCE REJECTED   /   "+t.id+"   "+validity(t))
func reset_case(c):
	scenario=c
	if c=="D":
		cancel_modes()
		note=""
func pointer(pos):
	for i in 3:
		if not faces[i].visible:continue
		var uv=faces[i].to_local(pos)
		if not Rect2(0,0,480,360).has_point(uv):continue
		focus_slot=i
		if uv.y>=316:page(i,clampi(int(uv.x/160),0,2))
		elif pages[i]==1 and uv.x>=248 and uv.y>=92 and uv.y<245:
			select_row(clampi(int((uv.y-92)/81),0,1))
			activate()
		elif pages[i]==0:
			if detail[i] and uv.y>250:detail[i]=false
			elif uv.x>=285 and uv.y>=84 and uv.y<250:
				select_row(clampi(int((uv.y-84)/89),0,1))
				activate()
		return

func _input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if cursor and not help_open:pointer(event.position)
		record("mouse")
		return
	if not event is InputEventKey or event.echo:return
	var k=event.keycode
	if k==KEY_F11 and event.pressed and frame_dir!="":
		feedback.finish_capture()
		return
	if k==KEY_F12 and event.pressed:
		if dest!="":capture.call_deferred()
		return
	if not event.pressed:
		if k==KEY_LEFT:left=false
		if k==KEY_RIGHT:right=false
		if k==KEY_F:
			cursor=false
			Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
		if k==KEY_V and borrowed:
			borrowed=false
			feedback.play_cue("return")
		if k==KEY_G and preview!="":
			if gated()==preview and clock-preview_at>=READBACK_HOLD_S and get_window().has_focus():
				assigned=preview
				say("REFERENCE ACCEPTED   /   "+assigned)
			else:say("CANCELLED   /   REFERENCE KEPT")
			preview=""
		record(OS.get_keycode_string(k)+" up")
		return
	if k==KEY_H:
		cancel_modes()
		left=false
		right=false
		help_open=not help_open
	elif help_open:
		if k==KEY_ESCAPE:help_open=false
	elif k==KEY_ESCAPE:
		if borrowed or preview!="" or cursor: cancel_modes()
		elif zoom:zoom=false;layout()
		else:detail[focus_slot]=false
	elif k in [KEY_5,KEY_6,KEY_7,KEY_8]:reset_case(CASES[k-KEY_5])
	elif k==KEY_U:
		receiving=not receiving
		if receiving:resample()
		elif preview!="":preview="";say("CANCELLED   /   SIGNAL INTERRUPTED")
	elif k==KEY_L:
		kite_feed=not kite_feed
		if receiving:resample()
		if preview=="KITE-7" and not kite_feed:
			preview=""
			say("CANCELLED   /   SIGNAL INTERRUPTED")
	elif k==KEY_F6:ledger=not ledger
	elif k==KEY_F5:
		cancel_modes()
		assisted=not assisted
	elif k==KEY_LEFT:left=true
	elif k==KEY_RIGHT:right=true
	elif k==KEY_W:throttle=mini(100,throttle+10)
	elif k==KEY_S:throttle=maxi(0,throttle-10)
	elif k==KEY_F and not borrowed and preview=="":
		cursor=true
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif borrowed or preview!="" or cursor:pass
	elif k==KEY_V and assisted and not zoom:
		borrowed=true
		feedback.play_cue("borrow")
	elif k==KEY_G and assisted and not zoom:
		preview=gated()
		preview_at=clock
		if preview=="":say("NO LIVE CONTACT IN GATE")
	elif k in [KEY_Z,KEY_X,KEY_C]:
		focus_slot=[KEY_Z,KEY_X,KEY_C].find(k)
		layout()
	elif k in [KEY_1,KEY_2,KEY_3]:page(focus_slot,k-KEY_1)
	elif k in [KEY_UP,KEY_DOWN] and pages[focus_slot]!=2 and not detail[focus_slot]:
		select_row(1-row(focus_slot))
	elif k==KEY_ENTER:activate()
	elif k==KEY_BACKSPACE:detail[focus_slot]=false
	elif k==KEY_DELETE:assigned=""
	elif k==KEY_TAB:zoom=not zoom;layout()
	record(OS.get_keycode_string(k)+" down")

func snapshot():
	var contact_states={}
	for t in tracks:contact_states[t.id]=validity(t)
	return {"fixture":scenario,"pages":pages,"rows":rows,"detail":detail,"focus":focus_slot,"borrow":borrowed,"preview":preview,"assigned":assigned,"contacts":contact_states,"reference_text":ref_label(),"ledger":ledger,"assist":assisted,"pointer":cursor,"zoom":zoom,"yaw":yaw,"drive":throttle,"position_m":[pilot.x,pilot.y],"right_arm_pct":telemetry().parts.r_arm.value,"fin04":telemetry().parts.fin4.status,"resources":[telemetry().energy,telemetry().propellant,telemetry().temp],"t":clock}
func record(action):
	if log_file:
		var data=snapshot()
		data.input=action
		log_file.store_line(JSON.stringify(data))
		log_file.flush()
func capture():
	await RenderingServer.frame_post_draw
	number+=1
	var basename=dest.path_join("%02d" % number)
	get_viewport().get_texture().get_image().save_png(basename+".png")
	var file=FileAccess.open(basename+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(snapshot()))
func _process(delta):
	if (borrowed or preview!="" or cursor or left or right) and get_window().mode==Window.MODE_MINIMIZED:
		cancel_modes()
		left=false
		right=false
		if log_file:record("window minimized")
	clock+=delta
	yaw=clampf(yaw+(int(right)-int(left))*delta*28.,-32.,32.)
	pilot+=Vector2(sin(deg_to_rad(yaw)),cos(deg_to_rad(yaw)))*throttle*0.08*delta
	if receiving and clock-last_sample>=float(config.sample_interval_s):resample()
	if preview!="" and gated()!=preview:
		preview=""
		say("CANCELLED   /   REFERENCE KEPT")
	queue_redraw()
	for child in get_children():
		if child is CanvasItem:child.queue_redraw()
	if frame_dir!="" and clock>=next_frame:
		next_frame=clock+1./30.
		save_frame.call_deferred(clock)
func save_frame(at):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(frame_dir.path_join("%09d.jpg" % int(at*1000)),.90)

func txt(x,y,s,px=20,c=HUD,font=BOLD):
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)
func line(x,y,xx,yy,c,w=1.5):
	draw_line(Vector2(x,y),Vector2(xx,yy),c,w,true)
func chip(x,y,s,w,col=HUD):
	draw_rect(Rect2(x,y-22,w,29),Color("#142321dd"))
	txt(x+8,y,s,20,col)
func _draw():
	if faces.is_empty():return
	var fov=float(config.field_of_view_deg)
	var offset=720.+yaw*12.
	draw_texture_rect_region(RANGE,Rect2(0,0,1440,520),Rect2(offset,0,1440,520))
	# Heading tape and object marker are drawn on separate screen/world conventions.
	for i in range(-50,51,5):
		var xx=720+(i-yaw)*10.
		if xx<465 or xx>975:continue
		line(xx,52,xx,61 if i%10==0 else 57,MUTE)
		if i%10==0:txt(xx-13,45,"%03d"%posmod(i,360),16,MUTE)
	chip(686,83,"%03d°"%posmod(roundi(yaw),360),67)
	for t in tracks:
		var angle=bearing(t)
		var state=validity(t)
		if state=="LOST" or absf(angle)>fov/2.-2:continue
		var fx=720+tan(deg_to_rad(angle))*720./tan(deg_to_rad(fov/2.))
		var fy=205.
		var selected=assigned==t.id
		var color=AMBER if state=="COAST" else HUD
		var a=19. if preview==t.id else 14.
		for side in [-1,1]:
			line(fx+side*a,fy-12,fx+side*a,fy+12,color,2)
			line(fx+side*a,fy-12,fx+side*(a-5),fy-12,color,2)
			if state=="LIVE":line(fx+side*a,fy+12,fx+side*(a-5),fy+12,color,2)
		if selected:draw_colored_polygon(PackedVector2Array([Vector2(fx,fy-30),Vector2(fx+6,fy-24),Vector2(fx,fy-18),Vector2(fx-6,fy-24)]),color)
		chip(fx+24,fy-11,t.id+("  /  EST" if state=="COAST" else ""),118 if state=="COAST" else 80,color)
	line(696,205,708,205,HUD,2)
	line(732,205,744,205,HUD,2)
	line(720,210,720,216,HUD,2)
	if preview!="":
		var ready=clock-preview_at>=READBACK_HOLD_S
		chip(550,261,("RELEASE G   /   ASSIGN " if ready else "HOLD G   /   PREVIEW ")+preview,316,AMBER)
		line(550,270,550+316*minf(1.,(clock-preview_at)/READBACK_HOLD_S),270,AMBER,2)
	elif assisted and not borrowed and not cursor and not zoom and not help_open and gated()!="" and assigned!=gated():chip(613,260,"HOLD G   /   PREVIEW ID",214)
	if assigned!="":
		var lost=validity(chosen(assigned))=="LOST"
		chip(65,112,"◆ REF   "+ref_label(),228,AMBER if lost else HUD)
		if lost:
			var available=false
			for t in tracks:
				if validity(t)=="LIVE":available=true
			var instruction="WAITING FOR LIVE SAMPLE"
			if available:
				if pages[focus_slot]==1:
					var current=tracks[row(focus_slot)]
					instruction="ENTER   ASSIGN "+current.id if validity(current)=="LIVE" else "↑ ↓   SELECT A LIVE ROW"
				elif pages[0]==1:instruction="Z   FOCUS LEFT PLOT"
				else:instruction="2   OPEN TRACK PLOT"
			chip(65,146,instruction,243,AMBER)
	if scenario in ["B","C"]:chip(63,183,"!   %d ACTIVE" % (2 if scenario=="C" else 1),137,AMBER)
	var old_accept=note.begins_with("REFERENCE ACCEPTED") and (assigned=="" or validity(chosen(assigned))!="LIVE")
	if clock<until and note!="" and preview=="" and not old_accept:chip(539,317,note,373)
	draw_texture(CAST,Vector2.ZERO)
	txt(510,422,"REGZ    /    SIGNAL DECK",23,Color("#d7d3b7"))
	txt(839,422,"FT–01   •   03",19,Color("#b6b69b"))
	draw_rect(Rect2(433,849,574,35),DARK)
	var hint="HOLD V   ◀   FAULTS ON LEFT" if assisted else "DIRECT     /     PANEL CONTROL"
	if borrowed:hint="RELEASE V   /   RESTORE LEFT"
	elif preview!="":hint="G    /    ID CHECK IN PROGRESS"
	elif cursor:hint="POINTER   /   RELEASE F TO FLY"
	txt(448,873,hint,21)
	txt(787,873,"H   KEYS      F5   A/B",18,MUTE)



