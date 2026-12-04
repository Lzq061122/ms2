extends Control

const INK=Color("#11101f")
const DEEP=Color("#191827")
const PLATE=Color("#242034")
const GRID=Color("#3b354f")
const LINE=Color("#625674")
const MUTED=Color("#aba2bd")
const WHITE=Color("#f1e8ef")
const LILAC=Color("#bea3dc")
const MINT=Color("#9ce6d8")
const AMBER=Color("#ffc077")
const RED=Color("#ff797b")
const PART_NAMES={"head":"HEAD ARRAY","torso":"TORSO","pelvis":"HIP SECTION","r_arm":"RIGHT ARM","l_arm":"LEFT ARM","r_leg":"RIGHT LEG","l_leg":"LEFT LEG","pack":"BACKPACK","rifle":"RIFLE","launcher":"LAUNCHER","shield":"SHIELD","fin1":"FIN 01","fin2":"FIN 02","fin3":"FIN 03","fin4":"FIN 04","fin5":"FIN 05","fin6":"FIN 06"}
const BODY=Rect2(220,190,648,552)
const DIAG=Vector2(914,205)
const BOOT=2.4
const PERIOD=5.0
var font:Font
var bold:Font
var readings:Dictionary
var pictures={}
var regions:Dictionary
var id_image:Image
var frame_image:Image
var phase=0.0
var time_in_state=0.0
var boot_time=0.0
var state="A"
var selected="r_arm"
var view="front"
var tactical=false
var automatic=false
var targets:Array=[]
var art_plate:TextureRect
var region_bounds={}
var frame_bounds={}
var glow:TextureRect
var glow_mat:ShaderMaterial
var ink_scale=1.0
var diagnostic_offset=Vector2.ZERO
var stress=false
var clicks=0

func read_json(path):
	var file=FileAccess.open(path,FileAccess.READ)
	if not file: return {}
	return JSON.parse_string(file.get_as_text())

func _ready():
	font=load("res://shared/fonts/Barlow-Regular.ttf") if ResourceLoader.exists("res://shared/fonts/Barlow-Regular.ttf") else ThemeDB.fallback_font
	bold=load("res://shared/fonts/BarlowCondensed-SemiBold.ttf") if ResourceLoader.exists("res://shared/fonts/BarlowCondensed-SemiBold.ttf") else ThemeDB.fallback_font
	readings=read_json("res://shared/fixture.json").get("states",{})
	regions=read_json("res://shared/art/regions.json")
	for n in ["front","frame","back","side","arm","rifle","launcher","shield","fin","front_id","frame_id"]:
		var path="res://shared/art/"+n+".png"
		if ResourceLoader.exists(path): pictures[n]=load(path)
	if pictures.has("front"):
		art_plate=TextureRect.new()
		art_plate.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art_plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var plate_material=ShaderMaterial.new()
		plate_material.shader=preload("res://routes/D/inspection.gdshader")
		art_plate.material=plate_material
		add_child(art_plate)
	if pictures.has("frame_id"):
		frame_image=pictures.frame_id.get_image()
		if frame_image.is_compressed(): frame_image.decompress()
		frame_bounds=map_extents(frame_image)
	if pictures.has("front_id"):
		id_image=pictures.front_id.get_image()
		if id_image.is_compressed(): id_image.decompress()
		region_bounds=map_extents(id_image)
		glow=TextureRect.new()
		glow.texture=pictures.front_id
		glow.mouse_filter=Control.MOUSE_FILTER_IGNORE
		glow.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		glow_mat=ShaderMaterial.new()
		glow_mat.shader=preload("res://routes/D/highlight.gdshader")
		glow_mat.set_shader_parameter("region_ids",pictures.front_id)
		glow.material=glow_mat
		add_child(glow)
	if "--stress" in OS.get_cmdline_user_args():
		stress=true
		ink_scale=1.08
		diagnostic_offset=Vector2(-12,8)

func _process(delta):
	phase+=delta
	boot_time+=delta
	if boot_time>=BOOT:
		time_in_state+=delta
		if automatic and time_in_state>=PERIOD:
			change_state("ABCD"[("ABCD".find(state)+1)%4])
	update_highlight()
	queue_redraw()

func data()->Dictionary: return readings.get(state,{})
func part(id)->Dictionary: return data().get("parts",{}).get(id,{"value":0,"status":"ok","effect":""})
func status_color(status)->Color:
	if status=="failed": return RED
	if status=="limited": return AMBER
	return MINT

func change_state(letter):
	state=letter
	time_in_state=0.0

func key(code):
	if boot_time<BOOT:
		boot_time=BOOT
		return
	match code:
		KEY_1,KEY_2,KEY_3,KEY_4: change_state("ABCD"[code-KEY_1])
		KEY_SPACE: automatic=not automatic; time_in_state=0
		KEY_TAB: tactical=not tactical
		KEY_F: view="front" if view=="frame" else "frame"; tactical=false
		KEY_R: selected="r_arm"; tactical=false
		KEY_HOME: boot_time=0; change_state("A"); automatic=false

func input_action(action):
	clicks+=1
	if action.begins_with("select/"): selected=action.trim_prefix("select/")
	elif action.begins_with("state/"): change_state(action.trim_prefix("state/"))
	elif action.begins_with("view/"): view=action.trim_prefix("view/")
	elif action=="auto": automatic=not automatic; time_in_state=0
	elif action=="status": tactical=false
	elif action=="tactical": tactical=true
	elif action=="boot": boot_time=0; automatic=false; change_state("A")

func press(pos:Vector2):
	if not Rect2(0,0,1280,1024).has_point(pos): return
	if boot_time<BOOT:
		boot_time=BOOT
		return
	for i in range(targets.size()-1,-1,-1):
		if targets[i][0].has_point(pos):
			input_action(targets[i][1])
			return
	var pick_image=frame_image if view=="frame" else id_image
	if not tactical and view in ["front","frame"] and pick_image:
		var region=fit_rect(pictures.front,BODY)
		if region.has_point(pos):
			var pixel=Vector2i((pos-region.position)/region.size*Vector2(pick_image.get_size()))
			var color=pick_image.get_pixelv(pixel)
			if color.a>.65:
				var best=""
				var best_dist=0.04
				for id in regions:
					var d=rgb(id).distance_to(Vector3(color.r,color.g,color.b))
					if d<best_dist: best=id; best_dist=d
				if best!="": input_action("select/"+best)

func rgb(id)->Vector3:
	var v=regions.get(id,[0,0,0])
	return Vector3(v[0],v[1],v[2])/255.0

func map_extents(mask:Image)->Dictionary:
	var extents={}
	var lookup={}
	for key_name in regions:
		var c=regions[key_name]
		lookup[Color8(c[0],c[1],c[2]).to_rgba32()]=key_name
	for y in range(0,mask.get_height(),5):
		for x in range(0,mask.get_width(),5):
			var id=lookup.get(mask.get_pixel(x,y).to_rgba32(),"")
			if id=="": continue
			if extents.has(id): extents[id]=extents[id].expand(Vector2(x,y))
			else: extents[id]=Rect2(x,y,1,1)
	return extents

func update_highlight():
	if art_plate:
		art_plate.visible=not tactical and boot_time>=BOOT
		if art_plate.visible and pictures.has(view):
			var bounds=fit_rect(pictures[view],BODY)
			art_plate.texture=pictures[view]
			art_plate.position=bounds.position
			art_plate.size=bounds.size
	if not glow: return
	var mask_name="frame_id" if view=="frame" else "front_id"
	glow.visible=(not tactical and boot_time>=BOOT and view in ["front","frame"] and pictures.has(mask_name))
	if not glow.visible: return
	glow.texture=pictures[mask_name]
	glow_mat.set_shader_parameter("region_ids",pictures[mask_name])
	var r=fit_rect(pictures.front,BODY)
	glow.position=r.position
	glow.size=r.size
	glow_mat.set_shader_parameter("selected_id",rgb(selected))
	glow_mat.set_shader_parameter("has_selected",regions.has(selected))
	glow_mat.set_shader_parameter("select_color",LILAC)
	glow_mat.set_shader_parameter("arm_id",rgb("r_arm"))
	glow_mat.set_shader_parameter("has_arm",part("r_arm").status!="ok")
	glow_mat.set_shader_parameter("arm_color",status_color(part("r_arm").status))
	var independent=""
	for id in regions:
		if id!="r_arm" and part(id).status!="ok": independent=id
	glow_mat.set_shader_parameter("has_secondary",independent!="")
	glow_mat.set_shader_parameter("secondary_id",rgb(independent))
	glow_mat.set_shader_parameter("secondary_color",status_color(part(independent).status))
	glow_mat.set_shader_parameter("phase",phase)

func txt(x,y,s,sz,c=WHITE,heavy=false):
	var face:Font=bold if heavy else font
	draw_string(face,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(sz*ink_scale),c)

func rect(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func line(x,y,a,b,c=GRID,w=1.0):
	draw_line(Vector2(x,y),Vector2(a,b),c,w,true)

func arc(p,r,a,b,col,w=1.0):
	draw_arc(p,r,deg_to_rad(a),deg_to_rad(b),maxi(4,ceili(absf(a-b)*r/130)),col,w,true)

func poly(points,color):
	draw_colored_polygon(PackedVector2Array(points),color)

func fit_rect(t:Texture2D,r:Rect2)->Rect2:
	var k=minf(r.size.x/t.get_width(),r.size.y/t.get_height())
	var s=t.get_size()*k
	return Rect2(r.get_center()-s*.5,s)

func pic(id,r,color=Color.WHITE):
	if pictures.has(id): draw_texture_rect(pictures[id],fit_rect(pictures[id],r),false,color)

func register(x,y,w,h,action):
	targets.append([Rect2(x,y,w,h),action])

func tab(x,y,w,h,caption,active,action):
	var c=MINT if active else MUTED
	rect(x,y,w,h,Color("#29333b") if active else PLATE)
	rect(x,y+h-3,w,3,MINT if active else LINE)
	txt(x+9,y+h*.67,caption,18,c,true)
	register(x,y,w,h,action)

func marks(x,y,length,vertical=false):
	var ticks=int(length/12)
	for i in ticks+1:
		var n=8 if i%5==0 else 3
		if vertical: line(x,y+i*12,x+n,y+i*12,LINE)
		else: line(x+i*12,y,x+i*12,y+n,LINE)

func logo(x,y):
	for i in 3:
		poly([Vector2(x+i*9,y+16),Vector2(x+8+i*9,y),Vector2(x+14+i*9,y),Vector2(x+6+i*9,y+16)],MINT)

func _draw():
	targets.clear()
	rect(0,0,1280,1024,INK)
	if boot_time<BOOT:
		boot()
		return
	header()
	if tactical: tactical_view()
	else: status_view()
	bottom_strip()

func header():
	logo(30,26)
	txt(75,42,"FLIGHT TEST DIVISION",20,WHITE,true)
	line(315,33,483,33,LINE)
	txt(497,42,"FT–01   /   CENTRAL DISPLAY",19,MUTED,true)
	tab(884,18,157,40,"01  STATUS",not tactical,"status")
	tab(1049,18,198,40,"02  TACTICAL",tactical,"tactical")
	txt(28,116,"TACTICAL PLOT" if tactical else "AIRFRAME STATUS",59,WHITE,true)
	var affected=[]
	for id in data().get("parts",{}):
		if part(id).status!="ok": affected.append(PART_NAMES.get(id,id))
	var col=MINT if affected.is_empty() else (RED if state=="C" else AMBER)
	var label="ALL SYSTEMS NORMAL" if affected.is_empty() else "  +  ".join(affected)
	var flag="NOMINAL" if affected.is_empty() else ("%02d  FAULT%s"%[affected.size(),"S" if affected.size()>1 else ""])
	var left=684
	rect(left,75,1247-left,47,Color(col,.115))
	if stress: rect(left,75,1247-left,4,col)
	poly([Vector2(left,75),Vector2(left+100,75),Vector2(left+109,84),Vector2(left+109,122),Vector2(left,122)],col)
	txt(left+11,107,flag,23,INK,true)
	txt(left+126,108,label,29,col,true)
	line(30,139,1248,139,LINE)
	rect(30,137,182,4,LILAC)

func status_view():
	left_readouts()
	model()
	detail()
	stores()

func left_readouts():
	txt(31,179,"01   TELEMETRY",18,LILAC,true)
	var row=0
	for spec in [["BUS ENERGY","energy","%"],["CORE TEMP","temp","°C"],["PROPELLANT","propellant","%"]]:
		var y=221+row*119
		var val=float(data().get(spec[1],0))
		var center=Vector2(76,y+34)
		var fraction=clampf(val/100.,0.,1.)
		arc(center,42,117,384,GRID,6)
		arc(center,42,117,117+267*fraction,MINT,3)
		for tick in 13:
			var dir=Vector2.RIGHT.rotated(deg_to_rad(117.+tick*22.25))
			draw_line(center+dir*48,center+dir*(52 if tick%3==0 else 50),LINE,1,true)
		var number="%02d"%roundi(val)
		var number_w=bold.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(43*ink_scale)).x
		txt(center.x-number_w*.5,center.y+13,number,43,WHITE,true)
		txt(131,y+31,spec[0].replace("BUS ","").replace("CORE ",""),20,MUTED,true)
		txt(131,y+59,spec[2],24,WHITE,true)
		if spec[1]=="temp": txt(31,y+95,"SCALE  0–100 °C",14,MUTED,true)
		row+=1
	line(31,578,192,578,LINE)
	txt(31,611,"MODULE INDEX",18,LILAC,true)
	var left=["head","torso","pelvis","pack"]
	var right=["r_arm","l_arm","r_leg","l_leg"]
	var names=["HEAD","TORSO","HIP","PACK","R. ARM","L. ARM","R. LEG","L. LEG"]
	for col in 2:
		for i in 4:
			var id=(left if col==0 else right)[i]
			var x=31+col*97
			var y=625+i*30
			var cc=status_color(part(id).status)
			rect(x,y+4,3,16,cc if (id==selected or part(id).status!="ok") else LINE)
			txt(x+9,y+19,names[col*4+i],17,WHITE if id==selected else MUTED,true)
			register(x,y,90,27,"select/"+id)

func model():
	var origin=Vector2(537,466)
	var bp=[Vector2(242,192),Vector2(275,161),Vector2(812,161),Vector2(879,222),Vector2(879,695),Vector2(819,754),Vector2(277,754),Vector2(232,713)]
	poly(bp,Color("#211d31"))
	# The lower brackets follow the shoulder-to-heel envelope.
	var carrier=[Vector2(243,225),Vector2(274,191),Vector2(327,191),Vector2(309,200),Vector2(281,200),Vector2(252,234)]
	poly(carrier,Color("#564660"))
	var lower=[Vector2(236,688),Vector2(274,721),Vector2(365,721),Vector2(387,747),Vector2(349,747),Vector2(331,734),Vector2(267,734),Vector2(235,705)]
	poly(lower,Color("#54445e"))
	var mirrored=[]
	for point in lower: mirrored.append(Vector2(1107-point.x,point.y))
	poly(mirrored,Color("#54445e"))
	for rad in [201,224,248]:
		arc(origin,rad,219,321,GRID)
		arc(origin,rad,38,142,GRID)
	for y in range(230,726,32): line(249,y,865,y,Color("#2b263b"))
	for x in range(265,867,32): line(x,212,x,723,Color("#2b263b"))
	arc(origin,243,-55,55,LINE,1.5)
	arc(origin,243,125,235,LINE,1.5)
	for i in 97:
		var a=deg_to_rad(i*3.75)
		var span=9 if i%4==0 else 4
		var dir=Vector2(cos(a),sin(a))
		var p=origin+dir*243
		line(p.x,p.y,p.x+dir.x*span,p.y+dir.y*span,LINE)
	for i in range(1,bp.size()):
		line(bp[i-1].x,bp[i-1].y,bp[i].x,bp[i].y,LINE,1.5)
	line(242,192,232,713,LINE,1.5)
	line(278,161,456,161,LILAC,3)
	marks(254,254,93,true)
	marks(856,570,93,true)
	var extents=frame_bounds if view=="frame" else region_bounds
	if view in ["front","frame"] and extents.has(selected):
		var rr=fit_rect(pictures.front,BODY)
		var pos=rr.position+(extents[selected].get_center()/pictures.front.get_size())*rr.size
		var left=pos.x<origin.x
		var elbow=Vector2(300 if left else 789,pos.y-26)
		var end=Vector2(255 if left else 851,elbow.y)
		var c=status_color(part(selected).status)
		draw_line(pos,elbow,c,1.5,true)
		draw_line(elbow,end,c,1.5,true)
		draw_circle(end,3.5,c)
		txt(end.x-6 if left else end.x-63,end.y-9,selected.to_upper().replace("_","."),16,c,true)
	txt(280,190,{"front":"ANTERIOR","frame":"FRAME STUDY","side":"LATERAL","back":"POSTERIOR"}[view],21,WHITE,true)
	txt(782,709,"FT–01",22,LILAC,true)
	for i in 4:
		var v=["front","frame","side","back"][i]
		tab(239+i*159,774,151,35,["ARMOR","STRUCTURE","SIDE","BACK"][i],view==v,"view/"+v)

func detail():
	draw_set_transform(DIAG+diagnostic_offset,0,Vector2.ONE)
	var p=part(selected)
	var c=status_color(p.status)
	txt(0,-27,"02   COMPONENT DIAGNOSIS",18,LILAC,true)
	txt(0,23,PART_NAMES.get(selected,selected),42,WHITE,true)
	line(0,40,332,40,LINE)
	var id=selected
	if id=="r_arm" or id=="l_arm": id="arm" if id=="r_arm" else "front"
	elif id.begins_with("fin"): id="fin"
	elif id not in ["rifle","launcher","shield"]: id="back" if selected=="pack" else "front"
	var center=Vector2(155,157)
	for r in [80,94]:
		arc(center,r,8,84,LINE)
		arc(center,r,102,178,LINE)
		arc(center,r,192,267,LINE)
		arc(center,r,282,356,LINE)
	line(4,157,43,157,LINE)
	line(267,157,303,157,LINE)
	if selected in ["head","torso","pelvis","l_arm","r_leg","l_leg"] and region_bounds.has(selected):
		var region=region_bounds[selected].grow(9)
		var factor=minf(263./region.size.x,184./region.size.y)
		var dest=Rect2(center-region.size*factor*.5,region.size*factor)
		draw_texture_rect_region(pictures.front,dest,region)
	else:
		pic(id,Rect2(67,50,229,206))
		if selected=="r_arm":
			# Index the visually distinct shoulder housing and elbow pivot on the true crop.
			line(15,86,79,86,LINE)
			line(79,86,145,103,LINE)
			txt(12,78,"SHOULDER",15,MUTED,true)
			line(15,190,92,190,LINE)
			line(92,190,153,164,LINE)
			txt(12,213,"ELBOW",15,MUTED,true)
	txt(0,290,"ACTUATOR RETURN" if selected=="r_arm" else "COMPONENT HEALTH",20,MUTED,true)
	var number="%02d"%int(p.value)
	txt(-2,363,number,83,c,true)
	var number_w=bold.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(83*ink_scale)).x
	txt(number_w+5,359,"%",30,c,true)
	txt(190,351,"OF NOMINAL",20,MUTED,true)
	for j in 32: rect(j*10.2,380,7.5,11,c if j<roundi(float(p.value)*.32) else GRID)
	txt(0,425,"OUTPUT REPORT",18,LILAC,true)
	rect(0,439,4,28,c)
	draw_multiline_string(font,Vector2(13,462),str(p.effect),HORIZONTAL_ALIGNMENT_LEFT,305,24,2,WHITE)
	line(0,504,330,504,GRID)
	txt(0,529,"COMPONENT RETURN  /  TEST POINTS",18,MUTED,true)
	var last=Vector2.ZERO
	for n in 4:
		var letter="ABCD"[n]
		var fixture_part=readings[letter].parts[selected]
		var pos=Vector2(12+n*96,576.-float(fixture_part.value)*.31)
		line(pos.x,540,pos.x,578,GRID)
		if n: draw_line(last,pos,LINE,1.5,true)
		var tone=status_color(fixture_part.status)
		var now=letter==state
		draw_circle(pos,5.5 if now else 3.3,tone)
		if now: arc(pos,9,0,360,tone)
		txt(pos.x-5,602,letter,19,WHITE if now else MUTED,true)
		last=pos
	if stress:
		draw_circle(Vector2(308,287),5,AMBER)
		txt(239,300,"TEST",15,AMBER,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func stores():
	line(30,828,1248,828,LINE)
	txt(31,854,"03   EXTERNAL STORES",18,LILAC,true)
	txt(670,854,"REMOTE UNITS   /   INDIVIDUAL LINKS",18,LILAC,true)
	for i in 3:
		var id=["rifle","launcher","shield"][i]
		var x=30+i*208
		var c=status_color(part(id).status)
		rect(x,866,200,67,PLATE if selected!=id else Color("#3e3551"))
		pic(id,Rect2(x+4,871,102,54))
		txt(x+113,895,PART_NAMES[id],21,WHITE,true)
		txt(x+113,918,str(part(id).status).to_upper(),17,c,true)
		register(x,863,198,76,"select/"+id)
	for i in 6:
		var id="fin"+str(i+1)
		var x=671+i*97
		var c=status_color(part(id).status)
		rect(x,866,87,67,PLATE if selected!=id else Color("#3e3551"))
		pic("fin",Rect2(x+4,871,35,55))
		txt(x+43,895,"%02d"%(i+1),26,WHITE,true)
		txt(x+43,916,"OK" if part(id).status=="ok" else "FAIL",17,c,true)
		register(x,865,87,73,"select/"+id)

func bottom_strip():
	line(30,950,1248,950,LINE)
	txt(30,989,"TEST SEQUENCE",20,MUTED,true)
	for i in 4:
		var k="ABCD"[i]
		tab(192+i*51,963,44,38,k,state==k,"state/"+k)
	tab(410,963,128,38,"AUTO   "+("ON" if automatic else "OFF"),automatic,"auto")
	if automatic: rect(411,1000,126*minf(1,time_in_state/PERIOD),3,MINT)
	txt(596,989,"F3  /  BENCH VIEW",19,MUTED,true)
	tab(1110,963,137,38,"SELF TEST",false,"boot")

func tactical_view():
	txt(31,181,"04   LOCAL TELEMETRY PLOT",20,LILAC,true)
	var center=Vector2(391,493)
	for radius in [70,140,210,280]: arc(center,radius,0,360,LINE,1.4)
	for i in 72:
		var dir=Vector2.RIGHT.rotated(TAU*i/72.)
		var a=center+dir*280
		var b=center+dir*(269 if i%6==0 else 275)
		draw_line(a,b,MUTED,1,true)
	for i in 8:
		var v=Vector2.RIGHT.rotated(i*TAU/8)
		draw_line(center+v*15,center+v*273,GRID,1,true)
	var sweep=fmod(phase*.55,TAU)
	for i in 18:
		var v=Vector2.RIGHT.rotated(sweep-i*.012)
		draw_line(center,center+v*275,Color(MINT,.25*(1.-i/18.)),3,true)
	for i in 6:
		var v=Vector2.RIGHT.rotated(i*TAU/6.-.8)
		var loc=center+v*(143+(i%3)*31)
		var id="fin"+str(i+1)
		var c=status_color(part(id).status)
		draw_circle(loc,6,c)
		if id==selected: arc(loc,13,0,360,c,2)
		txt(loc.x+11,loc.y-4,"%02d"%(i+1),20,c,true)
		register(loc.x-15,loc.y-17,59,35,"select/"+id)
	txt(31,803,"SIMULATED RELATIVE POSITIONS",18,MUTED,true)
	txt(764,224,"REMOTE ARRAY",44,WHITE,true)
	line(763,245,1248,245,LINE)
	for i in 6:
		var id="fin"+str(i+1)
		var y=272+i*72
		var p=part(id)
		if id==selected: rect(762,y-7,483,57,PLATE)
		pic("fin",Rect2(772,y-4,45,49))
		txt(831,y+27,"UNIT   %02d"%(i+1),26,WHITE,true)
		txt(1035,y+27,str(p.status).to_upper(),24,status_color(p.status),true)
		txt(1158,y+27,str(int(p.value))+"%",23,MUTED,true)
		line(762,y+53,1248,y+53,GRID)
		register(763,y-7,486,58,"select/"+id)
	stores()

func boot():
	var k=clampf(boot_time/BOOT,0,1)
	var center=Vector2(640,397)
	var has_part_map=id_image!=null
	var channel_names=["DISPLAY BUS","REGION MAP","ACTUATOR CHANNELS","TELEMETRY READY"]
	var online=[get_viewport()!=null,has_part_map,pictures.has("arm"),readings.size()==4]
	pic("frame",Rect2(214,179,276,420),Color(.58,.5,.77,.45))
	pic("front",Rect2(802,179,276,420),Color(.58,.5,.77,clampf(k*1.8-.3,0,.45)))
	for i in 72:
		var v=Vector2.RIGHT.rotated(i*TAU/72.)
		draw_line(center+v*121,center+v*(136 if i%6==0 else 130),MINT if i/72.<=k else GRID,2,true)
	arc(center,106,-90,-90+k*359.8,MINT,3)
	txt(593,414,"%03d%%"%roundi(k*100),51,WHITE,true)
	txt(496,609,"SYSTEM SELF TEST",48,WHITE,true)
	for i in 4:
		var y=646+i*27
		var active=k>=(i+1)/4.
		var col=MINT if active and online[i] else MUTED
		txt(498,y,channel_names[i],20,col,true)
		txt(721,y,("READY" if online[i] else "CHECK") if active else "…",18,col,true)
	txt(498,791,"CLICK OR PRESS A KEY TO SKIP",18,MUTED,true)
