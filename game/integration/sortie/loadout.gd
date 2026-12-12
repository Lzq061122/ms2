extends RefCounted

const ORDER = ["左FF１","右FF１","左FF２","右FF２","左FF３","右FF３"]
const PHASES = ["架","离","展","攻","收","充"]
const BAZOOKA = "(納)バズーカ"
const PULSE = preload("res://beam.gd")
var d
var s
var f
var sk:Skeleton3D
var loaded := [false,false,false]
var active := 0
var exchange := 0.
var before := 0
var broken := false
var units := []
var rounds := []
var launcher:int
var plates := []
var covers := []
var fragments := []
var target:Node3D
var intact := true
var core:MeshInstance3D
var emitter:Node3D

func setup(director):
	d=director
	s=d.sim
	f=s.frame
	sk=f.skeleton
	launcher=sk.find_bone(BAZOOKA)
	for name in ORDER:
		var beam:=PULSE.new()
		s.add_child(beam)
		for ray in beam.rays:ray.hide()
		beam.flare.hide()
		var root:=sk.find_bone(name)
		var pose:=sk.get_bone_global_rest(root)
		units.append({"bone":root,"home":pose,"world":pose,"upper":sk.find_bone(name+"上翼"),"lower":sk.find_bone(name+"下翼"),
			"state":0,"t":0.,"open":0.,"target":"","beam":beam})
	target=s.arena.target
	var a=s.arena
	# The fixed disk is a live relay on an unmanned hull segment. All four
	# covers share the track body, so the existing occlusion test still applies.
	for side in [-1,1]:
		a.box(target,"Truss",Vector3(7.5*side,0,-2),Vector3(6,7,3),a.enamel)
		for row in 5:
			a.box(target,"Vent",Vector3(8*side,row-2,-.18),Vector3(3.8,.48,.42),a.recess)
		for y in [-1,1]:
			a.box(target,"Trim",Vector3(8*side,y*3.1,.05),Vector3(4,.21,.37),a.amber)
		var c:=CollisionShape3D.new()
		c.shape=BoxShape3D.new()
		c.shape.size=Vector3(5.6,7,3)
		c.position=Vector3(7.5*side,0,-2)
		target.add_child(c)
	emitter=Node3D.new()
	target.add_child(emitter)
	emitter.position=Vector3(0,0,1.7)
	core=a.cylinder(emitter,"Relay",Vector3.ZERO,1.35,.4,a.hot)
	for i in 4:
		var panel=a.box(target,"Armor",Vector3(-2.14 if i%2==0 else 2.14,-2.08 if i<2 else 2.08,2.1),Vector3(4.23,4.1,.6),a.face)
		a.box(panel,"Seal",Vector3(0,0,.36),Vector3(3.76,3.68,.14),a.recess)
		a.box(panel,"Insulator",Vector3(0,0,.46),Vector3(3.28,3.19,.09),a.enamel)
		a.box(panel,"Trace",Vector3(0,0,.54),Vector3(2.7,.18,.05),a.hot)
		var shape:=CollisionShape3D.new()
		shape.shape=BoxShape3D.new()
		shape.shape.size=Vector3(4.23,4.1,1.18)
		shape.position=panel.position
		target.add_child(shape)
		covers.append(shape)
		plates.append(panel)
	install(loaded)

func install(arr:Array):
	loaded=arr.duplicate()
	active=0 if loaded[0] else 1
	exchange=0.
	broken=false

func reset():
	install(d.person.load)
	for r in rounds:r.node.queue_free()
	rounds.clear()
	for r in fragments:r.node.queue_free()
	fragments.clear()
	for plate in plates:plate.show()
	for c in covers:c.disabled=false
	intact=true
	s.arena.target_face.show()
	core.material_override=s.arena.hot
	for u in units:
		u.state=0
		u.open=0.
		u.t=0.
		pose_unit(u,sk.global_transform*u.home,0.)
	s.cancel_trigger()

func title()->String:
	if not loaded[active]:return "UNARMED"
	return "BEAM RIFLE" if active==0 else "BAZOOKA"

func readout()->String:
	return "%s  %d  %s"%[d.ACTIONS[active],d.person.ammo[active],"切换中" if exchange>0 else ("冷却" if s.sim_time<s.next_shot else ("就绪" if s.ready_to_fire() else "调整中"))]

func can_shoot()->bool:
	return exchange<=0 and loaded[active] and d.person.ammo[active]>0 and s.sim_time>=s.next_shot

func swap(index:int):
	if exchange>0 or index==active:return
	if not loaded[index]:
		d.tip("该装备未装载")
		return
	s.cancel_trigger()
	before=active
	exchange=1.12
	d.g.sound.event("servo","change")

func pose(id:int,t:Transform3D,visible:bool,slot:int):
	if d.arm==slot:
		var away:=smoothstep(0.,.62,absf(d.arm_clock-.68))
		t.origin+=Vector3(-10 if slot==2 else 10,0,0)*away
		visible=true
	if not visible:t.basis=t.basis.scaled(Vector3.ONE*.0001)
	f.write_global_pose(id,t)

func arrange():
	var pack:=sk.get_bone_global_rest(launcher)
	var stow:=Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(3.5,2.,4.7))
	var grip:Transform3D=f.weapon_transform
	var shoulder:=grip
	shoulder.origin+=grip.basis*Vector3(.02,-.88,1.2)
	shoulder.basis*=Basis(Vector3.RIGHT,deg_to_rad(81.8))
	var br:=grip
	var bz:=shoulder
	var blend:=smoothstep(0.,1.,exchange/1.12)
	var gun_out:float=lerpf(float(active),float(before),blend) if exchange>0 else float(active)
	br=grip.interpolate_with(stow,gun_out)
	br.origin.x+=sin(PI*gun_out)*5.
	bz=pack.interpolate_with(shoulder,gun_out)
	bz.origin.x+=sin(PI*gun_out)*8.
	br.basis*=sk.get_bone_global_rest(f.emitter_id).basis
	bz.basis=bz.basis.orthonormalized()*pack.basis
	pose(f.emitter_id,br,loaded[0],0)
	pose(launcher,bz,loaded[1],1)
	pose(f.shield_id,sk.get_bone_global_pose(f.shield_id),loaded[2] and not broken,2)
	f.shield_link.visible=loaded[2] and not broken
	if active==1:
		var outlet:=sk.find_bone(BAZOOKA+"銃口")
		f.muzzle.global_transform=sk.global_transform*Transform3D(grip.basis,sk.get_bone_global_pose(outlet).origin)

func park_pose(dt:float):
	f.boarding=move_toward(f.boarding,1. if d.phase in ["board","panel","voyage"] else 0.,dt*1.6)
	f.step(dt,Vector3.ZERO,0.,Vector3.FORWARD,0.,Vector3.ZERO,0.)
	f.update_mounts()
	if d.phase!="recover":active=0 if loaded[0] else 1
	arrange()

func tick(dt:float):
	if exchange>0:
		var old:=exchange
		exchange=maxf(0.,exchange-dt)
		if old>.56 and exchange<=.56:
			active=1-before
			d.g.sound.event("latch","change")
	arrange()
	for i in range(rounds.size()-1,-1,-1):
		var r=rounds[i]
		var end:Vector3=r.node.position+r.speed*dt
		var contact:Dictionary=s.cast_line(r.node.position,end)
		r.node.position=end
		r.life-=dt
		if not contact.is_empty() or r.life<=0.:
			strike(contact,1)
			r.node.queue_free()
			rounds.remove_at(i)
	step_units(dt)
	for i in range(fragments.size()-1,-1,-1):
		var p=fragments[i]
		p.life-=dt
		p.node.position+=p.velocity*dt
		p.node.rotate_x(dt*1.4)
		p.node.rotate_z(dt*.8)
		if p.life<=0:
			p.node.queue_free()
			fragments.remove_at(i)

func launch(start:Vector3,axis:Vector3):
	var rocket=s.arena.cylinder(s,"PracticeRound",start,.32,2.4,s.arena.hot)
	rocket.basis=Basis(Quaternion(Vector3.UP,axis))
	s.arena.cylinder(rocket,"Trail",Vector3(0,-3.,0),.17,4.5,s.arena.lamp).rotation=Vector3.ZERO
	rounds.append({"node":rocket,"speed":axis*145.+s.body.linear_velocity,"life":5.5})
	d.g.sound.event("thump","launcher")

func strike(contact:Dictionary,channel:int):
	if contact.is_empty():return
	var id:String=contact.collider.get_meta("track_id","")
	if channel==1:
		s.pulse.spark.global_position=contact.position
		s.pulse.spark.restart()
	if id=="":return
	s.hits+=1
	s.last_hit_id=id
	s.arena.flash(id)
	s.sim_event.emit("hit",{"id":id,"position":contact.position,"channel":channel,"index":s.hits})

func impact(id:String,point:Vector3,channel:int):
	if id!="SILT-2":return
	var local:=target.to_local(point)
	if local.z<0 or absf(local.x)>4.25 or absf(local.y)>4.2:return
	var n:=int(local.x>=0)+2*int(local.y>=0)
	var cover:MeshInstance3D=plates[n]
	if cover.visible:
		cover.hide()
		covers[n].set_deferred("disabled",true)
		var shard:=cover.duplicate() as Node3D
		s.add_child(shard)
		shard.global_transform=cover.global_transform
		shard.show()
		fragments.append({"node":shard,"velocity":(cover.position.normalized()+Vector3.BACK*.6)*5.,"life":5.})
		d.stats.sections.append(n)
		d.g.sound.event("latch","armor")
		d.g.proof.event("separation",{"section":n,"local":local,"channel":channel})
	elif intact and local.length_squared()<10.:
		intact=false
		core.material_override=s.arena.recess
		s.arena.target_face.hide()
		d.tip("中继器失效　固定靶转目视")
		d.g.proof.event("relay_off",{"local":local})

func status()->Array:
	return units.map(func(u):return PHASES[u.state])

func summary()->String:
	return "%d / 6   %s   电量 %d"%[ready_count()," ".join(status()),d.person.ammo[2]]

func ready_count()->int:
	return mini(d.person.ammo[2],units.filter(func(u):return u.state==0).size())

func parked()->bool:
	return units.all(func(u):return u.state in [0,5])

func dispatch():
	if s.lock_id=="" or d.returning:
		d.tip("先用 M 选区域模式并锁定目标，返航中不可派出")
		return
	if not parked() or ready_count()==0:
		d.tip("等待回架充电或返舰补给")
		return
	var remaining=ready_count()
	for i in 6:
		var u=units[i]
		if u.state==0 and remaining>0:
			u.state=1
			u.t=-.09*(5-i)
			u.target=s.lock_id
			remaining-=1
	d.g.sound.event("servo","detach")

func recall():
	for u in units:
		if u.state in [1,2,3]:
			u.state=4
			u.t=0.

func pose_unit(u:Dictionary,world:Transform3D,amount:float):
	u.world=world
	u.open=amount
	var t:=sk.global_transform.affine_inverse()*world
	f.write_global_pose(u.bone,t)
	for upper in [true,false]:
		var id:int=u.upper if upper else u.lower
		var rest:=sk.get_bone_global_rest(id)
		var joint:Transform3D=t*u.home.affine_inverse()*rest
		var fold:=Basis(Vector3.RIGHT,(-1.23 if upper else 1.23)*amount)
		joint.basis=t.basis.orthonormalized()*fold*t.basis.orthonormalized().inverse()*joint.basis
		f.write_global_pose(id,joint)

func step_units(dt:float):
	for i in 6:
		var u:Dictionary=units[i]
		var home:Transform3D=sk.global_transform*u.home
		u.t+=dt
		if u.state==5 and u.t>2.6:u.state=0
		if u.state in [0,5] or u.t<0.:
			if u.state!=0:pose_unit(u,home,0.)
			continue
		var contact:Dictionary=s.returns[u.target]
		if u.state!=4 and (s.lock_id!=u.target or s.sim_time-contact.time>.17 or not d.flying()):
			u.state=4
			u.t=0.
		var t:Transform3D=u.world
		var point:Vector3=contact.position
		var theta:=float(i)*TAU/6.+.24
		var offset:=Vector3(cos(theta)*29.,sin(theta)*24.,30.+float(i%2)*9.)
		var spread:=home.origin+sk.global_basis*Vector3(-8.-i*2.,(i-2.5)*4.,6.)
		var goal:Vector3=spread if u.state==1 else point+offset
		if u.state==4:goal=home.origin
		var speed:=maxf(100.,s.body.linear_velocity.length()+48.) if u.state==4 else 74.
		t.origin=t.origin.move_toward(goal,dt*speed)
		var open:=move_toward(float(u.open),0. if u.state==4 else 1.,dt*2.)
		var aim:=home.basis
		if u.state!=4 and point.distance_to(t.origin)>.1:
			aim=Basis.looking_at(point-t.origin,Vector3.UP)*Basis(Vector3.UP,.5)*u.home.basis
		t.basis=t.basis.orthonormalized().slerp(aim.orthonormalized(),minf(dt*9.,1.))
		pose_unit(u,t,open)
		if t.origin.distance_to(goal)>.3:continue
		if u.state==1:
			u.state=2
			u.t=0.
		elif u.state==2:
			u.state=3
			u.t=0.
		elif u.state==3 and u.t>.38+i*.11:
			var barrel:=sk.find_bone(ORDER[i]+"銃口")
			var muzzle:=sk.to_global(sk.get_bone_global_pose(barrel).origin)
			var ray:Vector3=muzzle.direction_to(point+Vector3(cos(theta),sin(theta),0)*2.)
			var hit:Dictionary=s.cast_line(muzzle,muzzle+ray*100.)
			u.beam.fire(muzzle,hit.get("position",muzzle+ray*100.),not hit.is_empty())
			d.stats.fired[2]+=1
			d.person.ammo[2]-=1
			d.g.sound.event("fin","drone",str(i))
			d.g.proof.event("fin_pulse",{"unit":i,"from":muzzle,"target":u.target})
			strike(hit,2)
			u.state=4
			u.t=0.
		elif u.state==4 and open<=0.:
			u.state=5
			u.t=0.
			pose_unit(u,home,0.)
			if parked():d.g.sound.event("latch","dock")
