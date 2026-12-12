extends RefCounted

const BAY = Vector3(0,0,112)
const PARTS = ["Torso","Helmet","Arm","Fore","Thigh","Leg"]
var d
var g
var s
var a
var set_root:Node3D
var bay:Node3D
var rooms:Node3D
var hull:Node3D
var turntable=Node3D.new()
var crew=[]
var rig={}
var hero:Node3D
var lights=[]
var outside=[]
var lamps=[]
var arm=[]
var gate=[]
var bridge:=Node3D.new()
var hatch:=Node3D.new()
var entry:=Node3D.new()
var dolly:=Node3D.new()
var board:=Node3D.new()
var manifest:=Label3D.new()
var camera:Camera3D
var elapsed:=0.
var previous:Transform3D
var previous_fov:=55.
var foot:=0
var chime:=-1
var tripped:=false
var nav_mark:Node3D
var env:Environment
var badge:Label3D
var window:=Node3D.new()

func build(director):
	d=director
	g=d.g
	s=g.sim
	a=s.arena
	camera=g.optics.sensor
	var db={"servo":-9.,"latch":-10.,"rail":-5.,"transit":-5.,"fin":-12.,"thump":-4.,"steps":-17.,"incoming":-14.,"slash":-7.,"arc":-9.,"breach":-5.,"shards":-10.}
	for cue in db:
		g.sound._add_sound(cue,load("res://private_rx93/"+cue+".wav"),g.sound.HULL,db[cue],3)
	var pack:PackedScene=ResourceLoader.load_threaded_get("res://private_rx93/deck.glb")
	set_root=pack.instantiate()
	s.add_child(set_root)
	set_root.position=BAY
	bay=set_root.find_child("Hangar",true,false)
	rooms=set_root.find_child("Habitat",true,false)
	rooms.position.x+=10.
	hull=set_root.find_child("Hull",true,false)
	for part in PARTS:
		var node=set_root.find_child(part,true,false)
		node.hide()
		rig[part]=node.mesh
	for node in a.find_children("*","DirectionalLight3D",true,false):outside.append(node)
	env=a.find_children("*","WorldEnvironment",true,false)[0].environment
	for x in [44.,33.,22.]:
		light(Vector3(x,5.87,-21.8),Color("fff0d8"),2.1,8.)
		light(Vector3(x-2.9,5.15,-24.),Color("84dcff"),1.3,6.)
	for j in 3:
		var pair=[]
		for side in [-1.,1.]:
			var p=Vector3(side*8.,-6+j*9.,-9.)
			var ray=light(p,Color("c9eaff") if side<0 else Color("ffdfb7"),2.25,25.)
			pair.append(ray)
		lamps.append(pair)
	set_root.add_child(window)
	window.position=Vector3(14.75,4.45,-14.59)
	window.rotation.y=-.78
	for side in [-1,1]:
		a.box(window,"GlassFrame",Vector3(side*2.42,0,0),Vector3(.21,4.5,.11),a.face)
		a.box(window,"Trim",Vector3(side*2.29,0,-.092),Vector3(.035,4.5,.056),a.lamp)
		a.box(window,"Sill",Vector3(0,side*1.71,0),Vector3(5.35,.24,.23),a.recess)
	build_briefing()
	build_arms()
	s.add_child(nav_mark_init())
	build_board()
	for i in 6:
		var p=person()
		set_root.add_child(p)
		crew.append(p)
	hero=crew[0]
	crew[1].position=Vector3(25.7,3,-24.31)
	crew[2].position=Vector3(19.84,3,-24.39)
	crew[3].position=Vector3(15.55,3,-23.65)
	crew[4].position=Vector3(8.45,3,-25.32)
	crew[5].position=Vector3(-8.,-11.98,-6.)
	for i in range(1,6):
		dye(crew[i],i%2,(i+1)%2)
		if i<5:crew[i].position.x+=10.
		crew[i].rotation.y=[0.,.48,2.93,PI*.5,-PI*.5,0.][i]
	for i in 2:
		sign3(rooms,"0%d    /    BERTH"%(i+1),Vector3(32.23+i*3.54,5.22,-22.78),.0028)
	sign3(rooms,"02     /     SUIT  ROOM",Vector3(23,5.99,-24.55),.0042)
	sign3(rooms,"ORBITAL    •    07",Vector3(12,4.81,-26.39),.006)
	sign3(bay,"A1     /     FORWARD",Vector3(0,12.,14.4),.071)
	for i in 11:sign3(rooms,"%02d"%(i+1),Vector3(23+(i-5)*.91,5.53,-24.744),.003)
	for x in [-1.8,1.8]:
		light(Vector3(44.+x,4.46,-23.55),Color("ffe0bd"),.73,3.8)
	var beacon=sign3(bay,"A   /   01",Vector3(0,14.,-51),.04)
	beacon.rotation.y=PI
	dress()

func light(p:Vector3,tone:Color,energy:float,radius:float):
	var l=OmniLight3D.new()
	set_root.add_child(l)
	l.position=p
	l.light_color=tone
	l.light_energy=energy
	l.omni_range=radius
	l.omni_attenuation=.84
	lights.append(l)
	return l

func sign3d(label:Label3D,words:String,pos:Vector3,px:float):
	label.font=g.guide.font
	label.text=words
	label.position=pos
	label.font_size=48
	label.pixel_size=px
	label.modulate=Color("c8f9ff")
	label.outline_size=4
	label.outline_modulate=Color("0a1d26")
	label.double_sided=false

func sign3(parent,text,pos,px):
	var l=Label3D.new()
	parent.add_child(l)
	sign3d(l,text,pos,px)
	return l

func build_briefing():
	rooms.add_child(turntable)
	turntable.position=Vector3(12,4.08,-23)
	var earth=SphereMesh.new()
	earth.radius=.414
	earth.height=.828
	var globe=MeshInstance3D.new()
	globe.mesh=earth
	globe.material_override=a.make_material(Color("175883"),.3,.32,.41)
	turntable.add_child(globe)
	globe.position.y=.53
	for j in 4:
		var ring:=MeshInstance3D.new()
		ring.mesh=TorusMesh.new()
		ring.mesh.inner_radius=.47+j*.264
		ring.mesh.outer_radius=ring.mesh.inner_radius+.009
		ring.material_override=a.lamp if j!=2 else a.hot
		ring.rotation.x=.13*j
		ring.rotation.z=-.12+.052*j
		ring.position.y=.54
		turntable.add_child(ring)
		var dot=a.box(ring,"Beacon",Vector3(.474+j*.264,0,0),Vector3.ONE*.066,a.hot)
		dot.rotation.z=PI/4
	for i in 52:
		var t:=i*2.4
		a.box(turntable,"Star",Vector3(cos(t)*.98,.46+sin(i*.86)*.4,sin(t)*.98),Vector3.ONE*.016,a.lamp)
	badge=sign3(rooms,"",Vector3(12,5.24,-22.86),.0025)

func build_arms():
	for i in 2:
		var segment=a.box(set_root,"Hydraulic",Vector3.ZERO,Vector3(1.,1.,1.),a.amber)
		a.box(segment,"Rail",Vector3(.49,0,0),Vector3(.14,.36,.92),a.enamel)
		a.box(segment,"Shine",Vector3(0,.49,0),Vector3(.37,.12,.94),a.lamp)
		arm.append(segment)
	for i in 3:arm.append(a.cylinder(set_root,"Pivot",Vector3.ZERO,1.03,1.8,a.face))
	for i in 2:
		arm.append(a.box(set_root,"Jaw",Vector3.ZERO,Vector3(.44,.35,2.4),a.amber))
	set_root.add_child(bridge)
	a.box(bridge,"Grating",Vector3(7.42,2.91,-4.26),Vector3(16.4,.28,2.15),a.face)
	for side in [-1,1]:
		var z=-4.26+side*.99
		a.box(bridge,"Rail",Vector3(7.97,4,z),Vector3(14.72,.063,.06),a.amber)
		for i in range(1,16):
			a.box(bridge,"Post",Vector3(i,3.5,z),Vector3(.07,1,.07),a.recess)
			a.box(bridge,"Lights",Vector3(i,3.12,z),Vector3(.66,.056,.1),a.lamp)
	set_root.add_child(entry)
	entry.position=Vector3(0,4.19,-3.32)
	entry.add_child(hatch)
	a.box(entry,"Cavity",Vector3.ZERO,Vector3(1.87,2.24,.18),a.recess)
	for side in [-1,1]:
		a.box(entry,"Strip",Vector3(.845*side,0,-.119),Vector3(.038,2.1,.022),a.lamp)
		a.box(entry,"Lintel",Vector3(0,side*1.085,-.13),Vector3(1.84,.096,.07),a.amber)
	hatch.position=Vector3(0,.96,-.21)
	a.box(hatch,"Door",Vector3(0,-.96,0),Vector3(1.68,1.98,.19),a.enamel)
	a.box(hatch,"Seal",Vector3(0,-1.7,-.11),Vector3(1.54,.16,.04),a.amber)
	s.add_child(dolly)
	a.box(dolly,"Car",Vector3(0,-12.2,0),Vector3(10.,.57,8.6),a.enamel)
	for side in [-1,1]:
		a.box(dolly,"Grip",Vector3(side*3.5,-11,0),Vector3(.61,2.4,6),a.amber)
		var door=a.box(set_root,"LaunchDoors",Vector3(side*6.6,3,-95),Vector3(13.14,31.,.82),a.enamel)
		for k in 6:
			a.box(door,"Arrow",Vector3(0,k*4.-10,.54),Vector3(9,.69,.12),a.hot).rotation.z=side*-.26
		gate.append(door)
	for side in [-1,1]:
		for z in range(-80,-19,12):
			a.box(set_root,"Strut",Vector3(12.5*side,1,z),Vector3(.53,27.,.8),a.face)
	# Broad collision faces outline the rail and the two hulls. The mouth is open.
	for spec in [[Vector3(39,1,180),Vector3(44,44,315)],[Vector3(-22,2,185),Vector3(11,36,255)],[Vector3(0,2,296),Vector3(40,38,306)],[Vector3(0,-14,103),Vector3(32,3,178)],[Vector3(0,22,103),Vector3(32,3,178)]]:
		var body:=StaticBody3D.new()
		var c:=CollisionShape3D.new()
		c.shape=BoxShape3D.new()
		c.shape.size=spec[1]
		body.add_child(c)
		s.add_child(body)
		body.position=spec[0]

func nav_mark_init():
	nav_mark=Node3D.new()
	nav_mark.position=d.GATE
	for i in 16:
		var t=i*TAU/16.
		var marker=a.box(nav_mark,"Gate",Vector3(12.6*cos(t),14.6*sin(t)+2,0),Vector3(.36,1.77,.39),a.lamp)
		marker.rotation.z=t
	return nav_mark

func build_board():
	g.optics.eye.add_child(board)
	a.box(board,"Plaque",Vector3.ZERO,Vector3(.64,.277,.023),a.recess)
	for side in [-1,1]:
		a.box(board,"Blade",Vector3(side*.306,0,.012),Vector3(.008,.255,.003),a.hot)
		a.box(board,"Rail",Vector3(side*.26,.31,-.024),Vector3(.022,.4,.029),a.enamel)
	board.add_child(manifest)
	sign3d(manifest,"",Vector3(0,0,.014),.00043)
	manifest.font_size=47
	manifest.line_spacing=9

func person()->Node3D:
	var root=Node3D.new()
	for name in PARTS:
		for side in ([""] if name in ["Torso","Helmet"] else ["L","R"]):
			var mesh=MeshInstance3D.new()
			mesh.name=name+side
			mesh.mesh=rig[name]
			root.add_child(mesh)
	return root

func dye(who:Node3D,pilot:int,suit:int):
	for mesh in who.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:continue
		for i in mesh.mesh.get_surface_count():
			var mat=mesh.mesh.surface_get_material(i)
			if not mat:continue
			var color=""
			match mat.resource_name:
				"suit","Pressure suit sage":color=["c0d5df","e87839"][suit]
				"stripe","Fabric binding","Equipment ivory":color=["e6a94a","46daba"][pilot]
				"glass","Smoked visor":color=["142738","4c2021"][pilot]
			if color!="":
				var fresh=mat.duplicate()
				fresh.albedo_color=Color(color)
				mesh.set_surface_override_material(i,fresh)

func dress():
	hero.scale=Vector3.ONE if d.person.pilot==0 else Vector3(.94,.961,.94)
	dye(hero,d.person.pilot,d.person.suit)
	for part in ["PressureSuit","HeadGear"]:
		var who=g.cabin.find_child(part,true,false)
		if who:
			var parent=who.get_parent()
			dye(parent,d.person.pilot,d.person.suit)
			break

func pose(body:Node3D,t:float,stride:float,sit:bool):
	var bounce:=absf(sin(t))*stride*.044+sin(elapsed*2.3+t*.11)*.006
	var offset=Vector3(0,bounce-(.39 if sit else 0.),0)
	body.get_node("Torso").position=offset
	body.get_node("Helmet").position=offset+Vector3(0,1.47,0)
	body.get_node("Helmet").rotation=Vector3(-.08+sin(t*.29)*.07,.24*sin(.58*t),0)
	for side in [-1.,1.]:
		var tag="L" if side<0 else "R"
		var leg=body.get_node("Thigh"+tag)
		var shin=body.get_node("Leg"+tag)
		var upper=body.get_node("Arm"+tag)
		var hand=body.get_node("Fore"+tag)
		var swing:=float(side)*sin(t)*stride
		leg.position=offset+Vector3(side*.098,.92,0)
		leg.rotation.x=1.49 if sit else swing*.58+.10*stride
		shin.position=leg.position+leg.basis*Vector3(0,-.428,0)
		shin.rotation.x=-.11 if sit else leg.rotation.x-maxf(.05,cos(t)*side)*stride*.67
		upper.position=offset+Vector3(side*.223,1.407,0)
		upper.rotation=Vector3(.48 if sit else -.46*swing+.12*sin(t*.44),0,side*.11)
		hand.position=upper.position+upper.basis*Vector3(0,-.311,0)
		hand.rotation=Vector3(1.52+.17*sin(t*1.61) if sit else upper.rotation.x+.29+.16*sin(t*.4),0,side*-.12)

func tools():
	var side:= -1. if d.arm==2 else 1.
	var base=Vector3(side*17.2,7.8,-1.5)
	var tip=Vector3(side*10,6.+sin(elapsed*1.5),-12.) if d.phase=="panel" else Vector3(side*14,5.+sin(elapsed*1.5),-5.)
	if d.arm>=0:
		var idx:int=[s.frame.emitter_id,d.kit.launcher,s.frame.shield_id][d.arm]
		var grip:Vector3=s.frame.skeleton.get_bone_global_pose(idx).origin
		tip=grip+Vector3(side*.6,0,0)
	var knee=base.lerp(tip,.5)+Vector3(0,4.2,-3.3)
	var joints=[base,knee,tip]
	for i in 2:
		var seg:Node3D=arm[i]
		seg.position=joints[i].lerp(joints[i+1],.5)
		seg.basis=Basis.looking_at(joints[i+1]-joints[i],Vector3.UP)
		seg.scale=Vector3(1.26,1.,joints[i].distance_to(joints[i+1]))
		arm[i+5].position=tip+Vector3(-side*.53,(-1 if i==0 else 1)*(.7+absf(d.arm_clock-.68)*.48),-.39)
	for i in 3:arm[2+i].position=joints[i]

func prepare_range():
	# The arena runs in the same viewport. Warm the effects while the outside
	# camera is still on the departure shot.
	for u in d.kit.units:
		u.beam.spark.restart()
		u.beam.spark.emitting=false
	g.proof.event("range_ready",{"ms":Time.get_ticks_msec(),"targets":a.beacons.size()})

func enter(stage:String):
	previous=camera.global_transform
	previous_fov=camera.fov
	chime=-1
	tripped=false
	foot=0
	hull.position=Vector3.ZERO
	hull.visible=stage in ["flight","recover","voyage"]
	bay.visible=stage!="voyage"
	rooms.visible=not stage in ["flight","recover","voyage","launch"]
	nav_mark.visible=stage in ["flight","recover","launch"]
	bridge.visible=stage in ["board","panel"]
	entry.visible=stage=="board"
	window.visible=stage=="reveal"
	board.visible=stage=="panel"
	for item in arm:item.visible=stage in ["fit","board","panel","results","reveal"]
	for item in crew:item.visible=rooms.visible
	s.body.visible=stage!="voyage"
	dolly.visible=not stage in ["flight","voyage"]
	a.visible=stage in ["flight","launch","recover","voyage"]
	for l in outside:l.visible=a.visible
	for l in lights:l.visible=not stage in ["voyage","flight"]
	env.ambient_light_energy=.6 if a.visible else .27
	if stage in ["bunks","locker","cross","brief","walk"]:env.ambient_light_energy=.45
	if stage=="flight":
		g.optics.globe.show()
		g.optics.step(s,g.cabin,0.)
	if stage in ["cross","walk","board"]:g.sound.event("servo","passage")
	if stage=="voyage":g.sound.event("transit","depart")
	if stage=="recover":g.sound.event("rail","capture")
	if stage in ["panel","results"]:g.sound.event("latch","seat")

func render(dt:float):
	elapsed+=dt
	var phase:String=d.phase
	var t:float=d.elapsed
	var fx:=0.
	var person_pos=Vector3(23,3.01,-22.69)
	var facing:=PI
	var from=Vector3(34,4.95,-19.36)
	var to=Vector3(34,4.41,-24.35)
	var fov:=56.
	var cockpit:=phase in ["panel","launch"] or (phase=="board" and t>4.25) or (phase=="recover" and t<1.65)
	var reveal:=phase=="reveal"
	var bright:=3
	if phase in ["brief","walk"]:bright=0
	if reveal:bright=clampi(floori((t-.55)*2.35)+1,0,3)
	for i in 3:
		for lamp in lamps[i]:lamp.visible=i<bright and phase!="voyage"
	if reveal:
		env.ambient_light_energy=.065+.098*bright
		if bright>0 and chime!=bright:
			g.sound.event("latch","bay_lights")
			chime=bright
	turntable.rotation.y=elapsed*.31
	badge.text="07    /    "+d.OPS[d.task]
	hero.visible=phase in ["cross","locker","walk","brief"] or (phase=="board" and t<3.17)
	match phase:
		"bunks","overwrite":
			from.x+=.05*sin(.36*elapsed)
			from.y=5.31
			to.y=4.12
			fov=65.
			to.x+=-.11 if d.slot==0 else .11
		"cross":
			var u=smoothstep(0.,2.5,t)
			person_pos=Vector3(31,3.01,-21.63).lerp(Vector3(23,3.01,-22.69),u)
			fx=sin(PI*u)
			facing=PI*.5*(1.+smoothstep(.72,1.,u))
			from=Vector3(34,4.95,-19.36).lerp(Vector3(23,4.44,-19.89),u)
			from.z-=sin(PI*u)*1.04
			to=Vector3(34,4.41,-24.35).lerp(Vector3(23,3.99,-22.69),u)
		"locker":
			from=Vector3(23.1+.09*sin(t*.37),4.43,-19.64)
			to=Vector3(23,3.99,-22.69)
			fov=56.
		"walk":
			var u=smoothstep(0.,3.1,t)
			person_pos=Vector3(23,3.01,-22.69).lerp(Vector3(13.63,3.01,-21.52),u)
			fx=sin(PI*u)
			facing=lerpf(PI,1.5,smoothstep(.0,.18,u))
			from=Vector3(23,4.42,-19.89).lerp(Vector3(12.73,5.24,-19.55),u)
			from.z-=sin(PI*u)*1.12
			to=person_pos.lerp(Vector3(12,4.58,-23),u)+Vector3.UP*(1-u)
		"brief":
			person_pos=Vector3(13.63,3.01,-21.52)
			facing=1.
			from=Vector3(12.4,5.21,-19.36)
			to=Vector3(12,4.41,-23)
			fov=64.
		"reveal":
			from=Vector3(16.02,4.75,-15.79)
			to=Vector3(.4,-.73,0)
			fov=79.
		"fit","results":
			from=Vector3(-8.0+sin(t*.4)*1.7,4.46,-25.4)
			to=Vector3(0,-1.75,.3)
			fov=73.
		"board":
			var u=smoothstep(.38,3.64,t)
			person_pos=Vector3(8.2,3.07,-4.26).lerp(Vector3(0,3.07,-4.26),u)
			facing=PI*.5+smoothstep(2.55,3.55,t)*PI*.5
			fx=sin(u*PI)
			var eye=person_pos+Vector3(0,1.57,0)
			from=(eye+Vector3(1.95,.58,-3.0)).lerp(eye,smoothstep(1.88,3.21,t))
			from.z+=smoothstep(3.5,4.33,t)*.82
			to=Vector3(0,4.34,-2.39)
			hatch.position.y=.96+2.13*smoothstep(1.66,2.78,t)
			if t>1.7 and not tripped:
				g.sound.event("servo","hatch")
				tripped=true
		"panel":
			bridge.position.x=0
			if int(t*8)!=int((t-dt)*8):
				for panel in g.av.panels:panel.ink.queue_redraw()
			board.position=Vector3(0,lerpf(.58,.046,smoothstep(0.,.76,t)) if not d.monitor else .77,-.63)
			manifest.text=d.CARRIER.hull+"    /    A1       •       "+d.OPS[d.task]+"       /       "+d.CARRIER.frame+"\n"+load_text()+"\n浮游炮   %d / 12       •       9   光束军刀\nR   补给           M   监视器           ENTER   确认出击"%d.person.ammo[2]
		"voyage":
			from=Vector3(-265.,146.,-159.)
			to=Vector3(34,5,131)
			fov=40.
			a.visible=t>=3.16
			hull.visible=true
			if t<3.16:
				hull.position.z=-pow(clampf((t-1.24)/1.92,0,1),3)*1570.
			else:
				if not tripped:
					g.sound.event("transit","arrival")
					tripped=true
				from=Vector3(355.,159.,417.)
				hull.position.z=1470.*pow(1.-smoothstep(3.32,5.89,t),3.)
		"recover":
			from=Vector3(-10.4,5.,minf(-28,s.body.position.z-139))
			to=Vector3(0,2,s.body.position.z-112)
			fov=67.
	if phase in ["bunks","overwrite","cross","locker","walk","brief"]:
		from.x+=10.
		to.x+=10.
		person_pos.x+=10.
	hero.position=person_pos
	hero.rotation.y=facing
	if fx>.3 and floori(t*3.3)>foot:
		foot=floori(t*3.3)
		g.sound.event("steps","deck")
	for i in crew.size():
		if crew[i].visible:pose(crew[i],t*10.3 if i==0 and fx>.01 else elapsed*1.59+i*2.14,fx if i==0 else 0.,i==3 or i==4)
	tools()
	dolly.position=s.body.position
	for i in 2:
		var opening:=smoothstep(.43,2.88,t) if phase=="launch" else (1. if phase=="recover" else 0.)
		gate[i].position.x=(-1. if i==0 else 1.)*(6.6+14.*opening)
	g.optics.globe.visible=not ((phase=="panel" and not d.monitor) or (phase=="board" and cockpit))
	g.cabin.visible=cockpit
	var display:ShaderMaterial=g.optics.globe.material_override
	if cockpit:
		g.optics.step(s,g.cabin,dt)
		if phase=="board":
			g.optics.eye.position+=Vector3(0,.2,-.26)*(1.-smoothstep(4.25,4.99,t))
	else:
		display.set_shader_parameter("panorama_active",false)
		camera.cull_mask=3
		camera.near=.04
		camera.position=BAY+from
		camera.look_at(BAY+to)
		camera.fov=fov
		if phase in ["reveal","fit","brief","locker","board","results","cross","walk"] and t<.79:
			var u=smoothstep(0.,.79,t)
			camera.global_transform=previous.interpolate_with(camera.global_transform,u)
			camera.fov=lerpf(previous_fov,fov,u)
			if phase=="fit":
				camera.position.z+=sin(u*PI)*6.
			if phase=="reveal": window.visible=u>.72

func load_text()->String:
	var result=[]
	for i in 3:
		result.append(d.ACTIONS[i]+("  "+str(d.person.ammo[i]) if i<2 else "  ✓") if d.kit.loaded[i] else "—")
	return "     /     ".join(result)
