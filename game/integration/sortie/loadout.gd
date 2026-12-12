extends RefCounted

const ORDER = ["左FF１","右FF１","左FF２","右FF２","左FF３","右FF３"]
const PHASES = ["架","离","展","攻","收","充","离队","损毁"]
const BAZOOKA = "(納)バズーカ"
const PULSE = preload("res://beam.gd")
var blade=preload("res://integration/sortie/saber.gd").new()
var d
var requested:=0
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
	blade.setup(self)
	launcher=sk.find_bone(BAZOOKA)
	for name in ORDER:
		var beam:=PULSE.new()
		s.add_child(beam)
		for ray in beam.rays:ray.hide()
		beam.flare.hide()
		var root:=sk.find_bone(name)
		var pose:=sk.get_bone_global_rest(root)
		units.append({"bone":root,"home":pose,"world":pose,"upper":sk.find_bone(name+"上翼"),"lower":sk.find_bone(name+"下翼"),
			"port":sk.find_bone(name+"銃口"),"state":0,"t":0.,"open":0.,"target":"","beam":beam})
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
	requested=active
	before=active
	blade.reset()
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
	if active==3:return "BEAM SABER"
	if not loaded[active]:return "UNARMED"
	return "BEAM RIFLE" if active==0 else "BAZOOKA"

func readout()->String:
	if active==3:return "光束军刀  "+("切换中" if exchange>0 else blade.phase())
	return "%s  %d  %s"%[d.ACTIONS[active],d.person.ammo[active],"切换中" if exchange>0 else ("冷却" if s.sim_time<s.next_shot else ("就绪" if s.ready_to_fire() else "调整中"))]

func can_shoot()->bool:
	if active==3:return exchange<=0 and blade.time<0 and s.sim_time>=s.next_shot
	return exchange<=0 and loaded[active] and d.person.ammo[active]>0 and s.sim_time>=s.next_shot

func swap(index:int):
	if exchange>0 or index==active or blade.time>=0:return
	if index!=3 and not loaded[index]:
		d.tip("该装备未装载")
		return
	s.cancel_trigger()
	before=active
	requested=index
	exchange=1.12
	d.g.sound.event("servo","change")

func pose(id:int,t:Transform3D,visible:bool,slot:int):
	if d.arm==slot:
		var away:=smoothstep(0.,.62,absf(d.arm_clock-.68))
		t.origin+=Vector3(-10 if slot==2 else 10,0,0)*away
		visible=true
	if not visible:t.basis=t.basis.scaled(Vector3.ONE*.0001)
	f.write_global_pose(id,t)

func arrange(dt:=0.):
	var pack:=sk.get_bone_global_rest(launcher)
	var stow:=Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(3.5,2.,4.7))
	var grip:Transform3D=f.weapon_transform
	var shoulder:=grip
	shoulder.origin+=grip.basis*Vector3(.02,-.88,1.2)
	shoulder.basis*=Basis(Vector3.RIGHT,deg_to_rad(81.8))
	var br:=grip
	var bz:=shoulder
	var blend:=smoothstep(0.,1.,exchange/1.12)
	var gun_out:float=lerpf(float(requested!=0),float(before!=0),blend)
	var baz_out:float=lerpf(float(requested==1),float(before==1),blend)
	var blade_out:float=lerpf(float(requested==3),float(before==3),blend)
	br=grip.interpolate_with(stow,gun_out)
	br.origin.x+=sin(PI*gun_out)*5.
	bz=pack.interpolate_with(shoulder,baz_out)
	bz.origin.x+=sin(PI*baz_out)*8.
	br.basis*=sk.get_bone_global_rest(f.emitter_id).basis
	bz.basis=bz.basis.orthonormalized()*pack.basis
	pose(f.emitter_id,br,loaded[0],0)
	pose(launcher,bz,loaded[1],1)
	pose(f.shield_id,sk.get_bone_global_pose(f.shield_id),loaded[2] and not broken,2)
	f.shield_link.visible=loaded[2] and not broken
	blade.pose(dt,blade_out)
	if active==1:
		var outlet:=sk.find_bone(BAZOOKA+"銃口")
		f.muzzle.global_transform=sk.global_transform*Transform3D(grip.basis,sk.get_bone_global_pose(outlet).origin)

func park_pose(dt:float):
	f.boarding=move_toward(f.boarding,1. if d.phase in ["board","panel","voyage"] else 0.,dt*1.6)
	f.step(dt,Vector3.ZERO,0.,Vector3.FORWARD,0.,Vector3.ZERO,0.)
	f.update_mounts()
	if d.phase!="recover":
		active=0 if loaded[0] else 1
		requested=active
	arrange()

func tick(dt:float):
	if exchange>0:
		var old:=exchange
		exchange=maxf(0.,exchange-dt)
		if old>.56 and exchange<=.56:
			active=requested
			if active==3:d.g.sound.event("arc","draw")
			d.g.sound.event("latch","change")
	arrange(dt)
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
	rounds.append({"node":rocket,"speed":axis*(230. if d.fleet.active else 145.)+s.body.linear_velocity,"life":4. if d.fleet.active else 5.5})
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
	s.sim_event.emit("hit",{"id":id,"position":contact.position,"channel":channel,"index":s.hits,"part":contact.collider.get_meta("part","")})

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
	return units.all(func(u):return u.state in [0,5,6,7])

func dispatch():
	if s.lock_id=="" or d.returning:
		d.tip("先用 M 选区域模式并锁定目标，返航中不可派出")
		return
	if not parked() or ready_count()==0:
		d.tip("战斗中每枚只出动一次 · 返舰整备" if d.fleet.active else "等待回架充电或返舰补给")
		return
	var remaining=ready_count()
	for i in 6:
		var u=units[i]
		if u.state==0 and remaining>0:
			u.state=1
			u.t=-.09*(5-i)
			u.target=s.lock_id
			u.shots=0
			u.velocity=Vector3.ZERO
			u.world=sk.global_transform*u.home
			remaining-=1
	d.g.sound.event("servo","detach")

func recall():
	for u in units:
		if u.state in [1,2,3]:
			if d.fleet.active:withdraw(u)
			else:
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
		if d.fleet.active and u.state!=0:
			flank(u,i,home,dt)
			continue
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
			s.shots+=1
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

func withdraw(u:Dictionary):
	u.state=4
	u.t=0.
	u.volume.collision_layer=0
	d.g.proof.event("withdraw",{"target":u.target,"unit":u.bone,"shots":u.shots})

func flank(u:Dictionary,i:int,home:Transform3D,dt:float):
	if u.state in [6,7]:
		var hidden:=home
		hidden.basis=hidden.basis.scaled(Vector3.ONE*.0001)
		f.write_global_pose(u.bone,sk.global_transform.affine_inverse()*hidden)
		return
	if u.t<0:
		pose_unit(u,home,0.)
		return
	var tx:Transform3D=u.world
	if u.state==4:
		tx.origin+=(tx.basis.x.normalized()*(-1 if i%2 else 1)*68.+tx.basis.z*32.)*dt
		if u.t>1.45:u.state=6
		pose_unit(u,tx,move_toward(u.open,0.,dt))
		return
	var contact:Dictionary=s.returns[u.target]
	if not contact.seen or s.lock_id!=u.target or s.sim_time-contact.time>.17 or not d.flying() or s.body.position.distance_to(tx.origin)>1060.:
		withdraw(u)
		return
	var point:Vector3=contact.position+contact.velocity*(s.sim_time-contact.time)
	var ship:bool=u.target==d.fleet.TARGET
	var radius:=112. if ship else 52.
	var theta:float=i*TAU/6.+.23+sin(d.fleet.time*.74+i)*.24+u.shots*.84
	var forward:Vector3=s.body.position.direction_to(point)
	var basis:=Basis.looking_at(forward,Vector3.UP if absf(forward.y)<.99 else Vector3.RIGHT)
	var offset:=Vector3(cos(theta),sin(theta),.42 if i%2 else -.56).normalized()*radius
	var spread:=home.origin+sk.global_basis*Vector3(-11.-i*3.,(i-2.5)*5.,5.)
	var goal:Vector3=spread if u.state==1 else point+basis*offset
	var distance:=tx.origin.distance_to(goal)
	var v:=tx.origin.direction_to(goal)*minf(159.,sqrt(250.*distance))
	if u.state==1:v=v.limit_length(65.)
	else:v+=Vector3(contact.velocity)
	for other in units:
		if other==u or not other.state in [1,2,3]:continue
		var sep:Vector3=tx.origin-other.world.origin
		v+=sep.normalized()*maxf(0.,10.-sep.length())*3.
	var away:=tx.origin-point
	if away.length()<radius*.83:
		v+=away.normalized()*maxf(0.,radius*.83-away.length())*5.
	var block:Dictionary=s.cast_line(tx.origin,tx.origin+v.normalized()*minf(52.,v.length()*.4)) if v.length()>.01 else {}
	if not block.is_empty():
		v=v.slide(block.normal)+block.normal*24.+basis.y*(28. if i%2 else -28.)
	u.velocity=Vector3(u.velocity).move_toward(v,dt*197.)
	var next:Vector3=tx.origin+u.velocity*dt
	if tx.origin.distance_to(next)>.001 and not s.cast_line(tx.origin,next).is_empty():
		u.velocity=Vector3.ZERO
	else:tx.origin=next
	var ray:=tx.origin.direction_to(point)
	var aim:=Basis.looking_at(ray,Vector3.UP if absf(ray.y)<.99 else Vector3.RIGHT)*Basis(Vector3.RIGHT,-PI*.5)
	tx.basis=tx.basis.orthonormalized().slerp(aim,minf(1.,dt*13.))
	pose_unit(u,tx,move_toward(u.open,1.,dt*2.75))
	u.volume.global_transform=tx
	u.volume.collision_layer=8
	if u.state==1 and u.t>.52:
		u.state=2
		u.t=0.
	elif u.state==2 and tx.origin.distance_to(point)<radius*1.39:
		u.state=3
		u.t=0.
	elif u.state==3 and u.t>.34+i*.104+u.shots*.42:
		var port:Transform3D=sk.global_transform*sk.get_bone_global_pose(u.port)
		var axis:=port.basis.y.normalized()
		var muzzle:=port.origin
		if u.t>4.:
			withdraw(u)
			return
		if axis.angle_to(muzzle.direction_to(point))>.043:return
		var end:=muzzle+axis*185.
		var hit:Dictionary=s.cast_line(muzzle,end)
		var path:=PhysicsRayQueryParameters3D.create(muzzle,hit.get("position",end),12)
		path.exclude=[u.volume.get_rid()]
		if not s.get_world_3d().direct_space_state.intersect_ray(path).is_empty():return
		u.beam.fire(muzzle,hit.get("position",end),not hit.is_empty())
		d.stats.fired[2]+=1
		s.shots+=1
		d.person.ammo[2]-=1
		u.shots+=1
		d.g.sound.event("fin","drone",str(i))
		d.g.proof.event("fin_pulse",{"unit":i,"from":muzzle,"axis":axis,"target":u.target,"pass":u.shots,"t":d.fleet.time})
		strike(hit,2)
		u.t=0.
		var waiting:int=units.filter(func(other):return other.state in [1,2,3] and other.shots==0).size()
		if u.shots>=2 or d.person.ammo[2]<=waiting:withdraw(u)
