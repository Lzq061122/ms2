extends RefCounted

const Actor=preload("res://integration/sortie/combatant.gd")
const PLAN=[
	{"event":"launch","order":"向前方信标搜索"},
	{"event":"contact","order":"突破或绕过护卫"},
	{"event":"identify","order":"摧毁巡洋舰核心"},
	{"event":"destroy","order":"L 返航 · End 引导"},
	{"event":"recover","order":"已回收"}]
const TARGET="CV-01"
const SEARCH=Vector3(0,0,-1070)
const PROFILE={"mass_t":50.8,"thrust_kgf":54000.,"nominal_sensor":16400.,"scan":760.,"reach":510.,"speed":53.}
const RANGE=1080.
const LOCK=915.
const BEAM=860.
const LABEL={"core":"核心","arm":"右臂","shield":"盾","drive":"推进","bridge":"舰桥","T1":"前炮","T2":"二炮","T3":"后炮","T4":"腹炮"}
const POINTS={"core":Vector3.ZERO,"T1":Vector3(0,11,-41),"T2":Vector3(0,12,-17),"T3":Vector3(0,11,38),"T4":Vector3(0,-12,-24),"bridge":Vector3(0,19,9),"drive":Vector3(0,0,57)}
var d
var s
var world:Node3D
var actors:={}
var pilot
var vessel
var difficulty:=1
var count:=2
var active:=false
var time:=0.
var stage:=0
var subsystem:="core"
var assist:=false
var follow:=false
var last_scan:={}
var training:={}
var obstacles:=[]
var visuals:=[]
var hit_flash:=0.
var caption:=""
var caption_until:=0.
var lost:=""
var effects:=[]
var shared_at:=-10.
var shared_pos:=Vector3.ZERO

func setup(director):
	d=director
	s=d.sim
	training=s.returns
	for node in s.arena.get_children():
		if node is Node3D and not node is Light3D:
			visuals.append(node)
	for node in s.arena.find_children("*","PhysicsBody3D",true,false):
		obstacles.append([node,node.collision_layer])

func start():
	active=true
	stage=0
	time=0
	shared_at=-10
	assist=false
	follow=false
	subsystem="core"
	caption=""
	lost=""
	hit_flash=0
	last_scan.clear()
	for part in visuals:part.hide()
	for pair in obstacles:pair[0].collision_layer=0
	world=Node3D.new()
	s.add_child(world)
	pilot=Actor.new()
	pilot.player(s.body,d.kit.loaded[2])
	s.returns={}
	for n in range(-1,count):
		var enemy=Actor.new()
		var tag=TARGET if n<0 else "MS-0"+str(n+1)
		var spawn=SEARCH+Vector3(-54,0,-110) if n<0 else [Vector3(-34,9,-558),Vector3(109,-28,-735),Vector3(-135,-31,-827)][n]
		enemy.enemy(world,tag,n,spawn)
		actors[tag]=enemy
		s.returns[tag]={"seen":false,"position":Vector3.ZERO,"velocity":Vector3.ZERO,"time":-10.}
		if n<0:vessel=enemy
	for i in 6:
		var unit=d.kit.units[i]
		var key="FF"+str(i+1)
		pilot.part(key,0,5)
		unit.volume=pilot.volume(world,key,Vector3.ZERO,Vector3(2.1,5.,2.),0)
	# A broken ring of unpowered navigation reflectors marks the search corridor.
	for i in 12:
		var side=1 if i%2 else -1
		var p=Vector3(side*(94+i*5),-31+sin(i*1.7)*40,-110-i*86)
		var marker=s.arena.box(world,"Beacon",p,Vector3(1,12,1),s.arena.recess)
		marker.rotation.z=side*.37
		for j in [-1,1]:s.arena.box(marker,"Signal",Vector3(0,j*6,0),Vector3(1.3,1.4,1.3),s.arena.lamp)
	s.refresh_contacts()

func clear():
	if not active:return
	active=false
	assist=false
	follow=false
	for node in pilot.bodies:
		if is_instance_valid(node):node.queue_free()
	for pair in obstacles:pair[0].collision_layer=pair[1]
	for part in visuals:part.show()
	world.queue_free()
	actors.clear()
	effects.clear()
	s.returns=training
	pilot=null
	vessel=null

func progress(event:String):
	for i in PLAN.size():
		if PLAN[i].event==event and i>stage:
			stage=i
			d.g.proof.event("objective",{"stage":stage,"order":PLAN[stage].order,"t":time})
			d.g.sound.event("confirm","objective")

func observe(origin:Vector3):
	for tag in actors:
		var e=actors[tag]
		if e.dead:continue
		var p:Vector3=e.root.global_position
		var axis:Basis=e.root.global_basis.orthonormalized()
		p+=axis*Vector3(0,1.75,0) if not e.ship else Vector3.ZERO
		var dir:=origin.direction_to(p)
		var envelope=RANGE if dir.dot(-s.body.global_basis.z)>.12 else RANGE*.58
		if origin.distance_to(p)>envelope:continue
		var check:Dictionary=s.cast_line(origin,p)
		if not check.is_empty() and check.collider.get_meta("track_id","")!=tag:continue
		var row:Dictionary=s.returns[tag]
		var dt:float=s.sim_time-row.time
		row.velocity=(p-Vector3(row.position))/dt if row.seen and dt<.36 and dt>.001 else Vector3.ZERO
		row.position=p
		row.seen=true
		row.time=s.sim_time
		row.bearing=axis
		progress("identify" if e.ship else "contact")

func aim(row:Dictionary)->Vector3:
	var offset:Vector3=s.returns[row.id].bearing*POINTS[subsystem] if row.id==TARGET else Vector3.ZERO
	var p:Vector3=row.position+offset+row.velocity*row.age
	if d.kit.active==1:
		var v:Vector3=row.velocity-s.body.linear_velocity
		var flight:=0.
		for i in 5:flight=s.frame.muzzle.global_position.distance_to(p+v*flight)/230.
		p+=v*flight
	return p

func choose():
	var ids=[]
	for row in s.tracks:
		if row.state=="LIVE":ids.append(row.id)
	if ids.is_empty():
		d.tip("无可用接触")
		return
	s.set_reference(ids[(ids.find(s.reference_id)+1)%ids.size()])
	d.tip("指定 "+s.reference_id)
	d.g.sound.event("tap","track")

func select_part():
	if s.returns[TARGET].seen and s.sim_time-s.returns[TARGET].time<=.17:
		s.set_reference(TARGET)
		var keys=POINTS.keys()
		for i in keys.size():
			subsystem=keys[(keys.find(subsystem)+1)%keys.size()]
			if vessel.capacity(subsystem)>0:break
		d.tip("瞄准 "+LABEL[subsystem])
	else:d.tip("需要巡洋舰实时航迹")

func contact()->Dictionary:
	var nearest={}
	for row in s.tracks:
		if row.state!="LIVE":continue
		if row.id==s.reference_id:return row
		if nearest.is_empty() or row.distance<nearest.distance:nearest=row
	return nearest

func guidemode():
	assist=not assist
	follow=assist and not d.returning
	if assist:s.coupled=true
	d.tip(("返航引导" if d.returning else "接近并保持间距") if assist else "手动飞行")

func guide(dt:float):
	if not s.command.is_zero_approx() or s.brake_button or not s.coupled:assist=false
	if not s.turn.is_zero_approx():follow=false
	if not (assist or follow):return
	var row=contact()
	var p:Vector3=s.body.position
	var goal:Vector3
	var orientation:Basis=s.flight_reference
	var velocity:=Vector3.ZERO
	if d.returning:
		goal=d.GATE
		orientation=Basis.IDENTITY
	elif row.is_empty():
		if stage>=2:
			assist=false
			follow=false
			if stage<3:d.tip("失去接触 · 手动飞行")
			return
		goal=SEARCH
		orientation=Basis.IDENTITY
	else:
		var ship:bool=row.id==TARGET
		var point:Vector3=aim(row)
		var axis:Vector3=p.direction_to(point)
		if axis.length_squared()>.01:
			orientation=Basis.looking_at(axis,Vector3.UP if absf(axis.y)<.99 else Vector3.RIGHT)
		var distance:float=(31. if ship else 15.5) if d.kit.active==3 else (215. if ship else 105.)
		goal=Vector3(row.position)-p.direction_to(row.position)*distance
		velocity=row.velocity
	if not s.independent_gun and (follow or (assist and d.returning)):
		var angle:float=s.flight_reference.get_rotation_quaternion().angle_to(orientation.get_rotation_quaternion())
		s.flight_reference=s.flight_reference.slerp(orientation,minf(1.,dt*1.2/maxf(.001,angle))).orthonormalized()
	if assist:
		var radius:=p.distance_to(goal)
		var closing:=minf(65.,minf(sqrt(5.7*radius),radius*.79))
		var speed:Vector3=(velocity+p.direction_to(goal)*closing).limit_length(s.speed_limit)
		s.command=s.flight_reference.inverse()*speed/maxf(.1,s.speed_limit)

func tick(dt:float):
	time+=dt
	hit_flash=maxf(0,hit_flash-dt*1.9)
	pilot.velocity=s.body.linear_velocity
	pilot.acceleration=s.acceleration
	pilot.state="返航" if d.returning else "交战"
	pilot.player_pose(d.kit)
	for tag in actors:
		var e=actors[tag]
		if e.dead:continue
		e.age+=dt
		if time>=e.scan_at:scan(e)
		move_actor(e,dt)
		e.animate(dt,time)
		weapons(e,dt)
		if e.ship and e.capacity("bridge")<=0 and e.capacity("drive")<=0:mode(e,"失能")
	for row in s.tracks:
		if last_scan.get(row.id,"")!=row.state:
			last_scan[row.id]=row.state
			d.g.proof.event("track",{"id":row.id,"state":row.state,"t":time})
			if row.state=="LOST" and s.reference_id==row.id and not actors[row.id].dead:lost=row.id
			if row.state=="LIVE" and row.id==lost:lost=""
	for i in range(effects.size()-1,-1,-1):
		var item:Dictionary=effects[i]
		item.life-=dt
		if item.life>item.duration:continue
		item.root.show()
		var k:float=clampf(1.-item.life/item.duration,0.,1.)
		item.ball.scale=Vector3.ONE*maxf(.01,item.radius*pow(k,.39)*1.42)
		item.ball.material_override.set_shader_parameter("age",k)
		item.light.light_energy=4.*pow(1.-k,2.)
		if item.life<=0:
			item.root.queue_free()
			effects.remove_at(i)

func sight(from:Vector3,to:Vector3,owner_actor)->Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(from,to,11)
	var skip:Array[RID]=[]
	for node in owner_actor.bodies:skip.append(node.get_rid())
	query.exclude=skip
	return world.get_world_3d().direct_space_state.intersect_ray(query)

func scan(e):
	e.scan_at=time+.125+.032*(e.slot+1)
	var p:Vector3=e.root.global_position
	var target:Vector3=s.body.position+s.body.global_basis.y*1.8
	var limit:float=(990. if e.capacity("bridge")>0 else 380.) if e.ship else PROFILE.scan
	if p.direction_to(target).dot(-e.root.global_basis.z.normalized())<-.45 and not e.ship:limit*=.66
	if p.distance_to(target)>limit:return
	var surface=sight(p,target,e)
	if not surface.is_empty() and surface.collider.get_meta("track_id","")!=pilot.id:return
	if time-e.sample_time>.72:e.wake_at=time+(.89 if e.ship else .51)/difficulty_factor()
	var spacing:float=time-e.sample_time
	e.sample_velocity=(target-e.track)/spacing if spacing<.5 else Vector3.ZERO
	e.track=target
	e.sample_time=time
	if e.ship and e.capacity("bridge")>0:
		shared_at=time
		shared_pos=target

func difficulty_factor()->float:
	return [.74,1.,1.32][difficulty]

func mode(e,next:String):
	if e.state==next:return
	d.g.proof.event("tactic",{"id":e.id,"from":e.state,"to":next,"t":time})
	e.state=next
	e.age=0.

func move_actor(e,dt:float):
	var p:Vector3=e.root.position
	var seen:bool=time-e.sample_time<.48 and time>e.wake_at
	var track:Vector3=e.track+e.sample_velocity*minf(.55,time-e.sample_time)
	var drive:float=e.capacity("drive")
	var desired:=Vector3.ZERO
	if e.ship:
		if e.capacity("bridge")<=0:mode(e,"失能" if drive==0 else "撤退")
		elif seen:mode(e,"跟踪")
		else:mode(e,"搜索")
		e.root.rotation.y=-1.54+.23*sin(time*.065)*drive
		desired=-e.root.global_basis.z*(3.6*cos(time*.052) if e.state!="撤退" else 6.)
	else:
		var wing:float=1. if e.slot%2 else -1.
		var distance:=p.distance_to(track)
		var vector:=p.direction_to(track)
		var lateral:=Vector3(-vector.z,0,vector.x).normalized()*wing
		var home:Vector3=vessel.root.position+Vector3(wing*(90+e.slot*49),sin(time*.59+e.slot)*26,295+e.slot*48)
		if drive<=0:mode(e,"失能")
		elif vessel.dead or e.capacity("arm")<=0 or e.mounts[0].spent>=54:
			mode(e,"撤退")
			desired=p.direction_to(home-Vector3(0,0,1150))*44.
		elif not seen:
			if time<e.wake_at:
				mode(e,"探测")
			elif time-e.sample_time<1.82:
				mode(e,"失锁")
				desired=p.direction_to(track)*20.
			elif time-shared_at<.58:
				mode(e,"接防")
				desired=p.direction_to(shared_pos)*42.
			else:
				mode(e,"护航")
				desired=(home-p).limit_length(16.)
		else:
			if e.stagger>.75 or distance<64.:mode(e,"规避")
			elif e.state=="规避" and e.age<1.65:pass
			elif distance>315.:mode(e,"接近")
			elif e.state=="射击" and e.age<1.1:pass
			elif e.state=="射击":mode(e,"侧移")
			elif e.state=="侧移" and e.age>1.6:mode(e,"瞄准")
			elif e.state!="侧移":mode(e,"瞄准")
			var closing:float=(e.velocity-e.sample_velocity).dot(vector)
			var spacing:=clampf((distance-167.-e.slot*35.)*.35-closing*.52,-31.,43.)
			desired=vector*spacing+lateral*(19.*cos(.63*time+e.slot)) + Vector3.UP*5.*sin(.92*time+e.slot)
			if e.state=="规避":desired=-vector*24.+lateral*27.
			if e.state=="侧移":desired+=lateral*21.*signf(cos(.63*time+e.slot))
			if absf(vector.y)<.995 and vector.length_squared()>.1:
				var facing:=Basis.looking_at(vector,Vector3.UP)
				e.root.basis=e.root.basis.orthonormalized().slerp(facing,dt*3.7).scaled(Vector3.ONE*1.115)
		for ally in actors.values():
			if ally==e or ally.dead:continue
			var gap:Vector3=p-ally.root.position
			desired+=gap.normalized()*clampf((105. if ally.ship else 42.)-gap.length(),0,47)
	var ceiling:float=1.46 if e.ship else PROFILE.thrust_kgf*9.80665/(PROFILE.mass_t*1000.)
	e.acceleration=((desired.limit_length(PROFILE.speed)-e.velocity)/dt).limit_length(ceiling*drive)
	e.velocity+=e.acceleration*dt
	e.root.position+=e.velocity*dt

func weapons(e,dt:float):
	for m in e.mounts:
		if e.capacity(m.tag)<=0:continue
		var mount:Node3D=m.pivot
		if not e.ship:
			var palm:Vector3=e.pose.ElbowR.to_global(Vector3(0,-3.46,0))
			m.rest=e.pose.Chest.to_local(palm)+mount.basis*Vector3(0,.98,-.55)
		var bearing:Basis=e.root.global_basis.orthonormalized()
		var present:bool=time-e.sample_time<.41 and time>e.wake_at and e.state in ["跟踪","瞄准","射击","侧移","撤退"]
		if not e.ship and (e.lift<.88 or e.state=="撤退"):present=false
		var pos:Vector3=e.track+e.sample_velocity*(time-e.sample_time-.09)
		var n:int=(m.spent+e.slot+2)%7
		var spread:float=1./difficulty_factor()
		pos+=Vector3([0,-5,1,4,0,7,-1][n], [0,2,-8,1,4,0,0][n],0)*spread
		var dir:=mount.global_position.direction_to(pos)
		var limit:float=938. if e.ship else PROFILE.reach
		var rel:=bearing.inverse()*dir
		if e.ship:
			if rel.y*(-1. if m.tag=="T4" else 1.)<-.18 or rel.z>.89:present=false
		elif rel.z>-.65:present=false
		if not present:
			if not e.ship:
				mount.position=m.rest+Vector3(0,0,m.kick*.35)
				mount.rotation.x=lerpf(mount.rotation.x,-.91*(1.-e.lift),dt*6.)
			continue
		mount.position=m.rest+mount.basis.z*m.kick*(1.1 if e.ship else .65)
		var port:Node3D=m.ports[m.spent%m.ports.size()]
		dir=(mount.global_position+port.global_basis.orthonormalized()*Vector3(port.position.x,port.position.y,0)).direction_to(pos)
		if absf(dir.y)>.998:continue
		var goal:=Basis.looking_at(dir,Vector3.UP)
		var now:=mount.global_basis.orthonormalized()
		var rad:=now.get_rotation_quaternion().angle_to(goal.get_rotation_quaternion())
		var rate:float=.58 if e.ship else 2.63
		mount.global_basis=now.slerp(goal,minf(1.,dt*rate/maxf(.0001,rad))).scaled(Vector3.ONE*(1. if e.ship else 1.115))
		var origin:=port.global_position
		var axis:Vector3=-port.global_basis.z.normalized()
		if time<m.next or m.spent>=54 or origin.distance_to(pos)>limit or axis.angle_to(dir)>.012:continue
		var end:=origin+axis*limit
		var hit=sight(origin,end,e)
		var victim:String=hit.collider.get_meta("track_id","") if not hit.is_empty() else ""
		if actors.has(victim):
			if not e.ship:mode(e,"规避")
			continue
		# A miss can terminate on a structure behind the player.
		if victim=="" and not hit.is_empty() and origin.distance_to(hit.position)<origin.distance_to(pos)-9.:continue
		if e.ship:
			var block:Dictionary=s.cast_line(origin,hit.get("position",end))
			if not block.is_empty() and actors.has(block.collider.get_meta("track_id","")):continue
		m.spent+=1
		m.kick=1.
		m.next=time+((5.9+int(m.tag.right(1))*.49) if e.ship else (2.75 if m.spent%3==0 else .56))/difficulty_factor()
		if not e.ship and e.state=="瞄准":mode(e,"射击")
		m.beam.fire(origin,hit.get("position",end),not hit.is_empty())
		d.g.sound.event("incoming","enemy",e.id)
		d.g.proof.event("salvo",{"id":e.id,"port":port.name,"from":origin,"axis":axis,"hit":victim==pilot.id,"obstruction":not hit.is_empty() and victim=="","t":time})
		if victim==pilot.id:damage(pilot,hit.collider.get_meta("part"),hit.position,7. if e.ship else 4.,e.id)

func damage(e,key:String,point:Vector3,power:float,source:String):
	if e.dead or not e.parts.has(key) or e.capacity(key)<=0:return
	var applied:=minf(power,e.parts[key].hp+e.parts[key].plate)
	var event:Dictionary=e.apply(key,power)
	event.merge({"point":point,"power":power,"source":source,"t":time})
	d.g.proof.event("damage",event)
	e.stagger=1.
	var label:String=LABEL.get(key,key)
	var self_hit=e==pilot
	caption=("受击 " if self_hit else "命中 ")+e.id+" / "+label+(" 失能" if event.disabled else (" 破甲" if event.spall else ""))
	caption_until=time+1.4
	if self_hit:
		hit_flash=.48
		d.g.sound.event("impact","internal")
		if not key in d.stats.damaged:d.stats.damaged.append(key)
		if event.disabled:
			match key:
				"shield":d.kit.broken=true
				"drive":s.set_faults(true,s.arm_fault)
				"arm":s.set_faults(s.thruster_fault,true)
			if key.begins_with("FF"):
				var unit=d.kit.units[int(key.right(1))-1]
				unit.state=7
				unit.volume.collision_layer=0
		if e.dead:
			e.state="失能"
			d.failure=true
			d.g.sound.event("breach","loss")
	else:
		d.stats.damage_dealt+=applied
		if event.spall:d.stats.sections.append(e.id+"/"+key)
		if event.disabled:
			d.stats.disabled.append(e.id+"/"+key)
			if key==subsystem and e.ship:subsystem="core"
		if e.dead:
			mode(e,"摧毁")
			d.stats.kills.append(e.id)
			if lost==e.id:lost=""
			for collider in e.bodies:collider.collision_layer=0
			e.root.hide()
			s.returns[e.id].seen=false
			if s.reference_id==e.id:s.reference_id=""
			if e.ship:
				assist=false
				follow=false
				progress("destroy")
				d.tip("敌舰已摧毁 · L 申请返航")
				for j in range(-2,3):
					burst(e.root.to_global(Vector3(0,randf_range(-5,6),j*27)),18.+(2-abs(j))*4.,abs(j)*.21+randf()*.15)
			d.g.sound.event("breach","destroy",e.id)
	if event.disabled or event.spall:
		var skin=e.parts[key].skin
		if key=="core" and e.ship and event.spall:
			var near=INF
			for panel in e.root.find_children("Belt*","MeshInstance3D",true,false):
				if panel.global_position.distance_to(point)<near:
					near=panel.global_position.distance_to(point)
					skin=panel
		if skin and (key=="core" or event.disabled):
			var piece=skin.duplicate()
			for child in piece.find_children("*","PhysicsBody3D",true,false):child.free()
			world.add_child(piece)
			piece.global_transform=skin.global_transform
			skin.hide()
			d.kit.fragments.append({"node":piece,"velocity":e.velocity+Vector3(4,9,2),"life":4.})
		d.g.sound.event("shards","armor")
		burst(point,(34. if e.ship else 10.) if e.dead else (5. if e.ship else 2.1))

func burst(point:Vector3,radius:float,delay:=0.):
	var holder=Node3D.new()
	world.add_child(holder)
	holder.position=point
	var ball=MeshInstance3D.new()
	ball.mesh=SphereMesh.new()
	ball.material_override=ShaderMaterial.new()
	ball.material_override.shader=preload("res://integration/sortie/burst.gdshader")
	ball.material_override.set_shader_parameter("seed",randf()*31.)
	holder.add_child(ball)
	holder.hide()
	var light=OmniLight3D.new()
	light.light_color=Color("ff7c43")
	light.omni_range=radius*5.
	holder.add_child(light)
	var duration=.43+radius*.038
	effects.append({"root":holder,"ball":ball,"light":light,"life":duration+delay,"duration":duration,"radius":radius})
	for i in clampi(int(radius*1.6),7,26):
		var size=randf_range(.11,.38)*sqrt(radius)
		var shard=s.arena.box(world,"Flake",point,Vector3(size*2.,size*.5,size),s.arena.hot if i%3==0 else s.arena.enamel)
		var dir=Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).normalized()
		d.kit.fragments.append({"node":shard,"velocity":dir*randf_range(6.,21.+radius),"life":randf_range(1.2,3.7)})

func snapshot():
	if not active:return {}
	return {"stage":stage,"t":time,"part":subsystem,"assisted":assist,"tracking":follow,"own":pilot.snapshot(),"actors":actors.values().map(func(e):return e.snapshot())}

func hud(nav:Dictionary)->String:
	var mode_name="自动接近" if assist else ("跟踪航向" if follow else "手动")
	var order:String=PLAN[stage].order
	var row=contact()
	if d.returning:
		mode_name="返航引导" if assist else "End 引导"
		order="L 确认回收" if d.eligible() else "回收 %.0fm  %.1fm/s  %.0f°"%[nav.distance,nav.speed,nav.angle]
		if stage<3:order+=" · 提前撤离"
	elif not row.is_empty():
		order+="   %s %dm"%[row.id,row.distance]
		if row.id==TARGET:order+=" "+LABEL[subsystem]
		if row.distance>LOCK:order+=" 接近至 915m"
		elif row.distance>BEAM and d.kit.active==0:order+=" 射程 860m"
	elif stage<3:
		order+="  %dm"%s.body.position.distance_to(SEARCH)
	if lost!="" and not d.returning:order+="  失联 "+lost
	var armor=pilot.parts.core
	var alert:String=d.notice if Time.get_ticks_msec()<d.until else (caption if time<caption_until else "")
	var shield=("%d%%"%roundi(pilot.capacity("shield")*100)) if pilot.parts.has("shield") else "—"
	var units="".join(d.kit.status()).replace("离队","退").replace("损毁","损")
	return "歼灭  /  %s   ·   %s\n%s    7 / 8   %s   电 %d\n装甲 %d   核心 %d%%   盾 %s    %s"%[order,mode_name,d.kit.readout(),units,d.person.ammo[2],armor.plate,roundi(pilot.capacity("core")*100.),shield,alert]
