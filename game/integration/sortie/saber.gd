extends RefCounted

var k
var bone:int
var rack:Transform3D
var source:Node3D
var light:OmniLight3D
var time:=-1.
var side:=1.
var last:=Transform3D.IDENTITY
var made_contact:=false
var length:=0.

func setup(kit):
	k=kit
	bone=k.sk.find_bone("(納)サーベル")
	rack=k.sk.get_bone_global_rest(bone)
	source=Node3D.new()
	k.s.add_child(source)
	source.hide()
	for i in 3:
		var mat=k.s.arena.make_material([Color("fffbef"),Color("ff567c"),Color("fa235e")][i],.05,.3,2.6)
		if i>0:
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
			mat.albedo_color.a=.49 if i==1 else .16
		var beam=k.s.arena.cylinder(source,"Blade",Vector3(0,0,-.5),[.19,.39,.74][i],1.,mat)
		beam.rotation.x=-PI*.5
		beam.mesh.top_radius*=.27
	light=OmniLight3D.new()
	light.light_color=Color("ff3a62")
	light.omni_range=14.
	light.light_energy=2.4
	source.add_child(light)
	light.position.z=-.3

func reset():
	time=-1.
	length=0
	source.hide()
	k.f.write_global_pose(bone,rack)

func begin():
	time=0.
	side=-1. if k.s.command.x<-.16 else 1.
	made_contact=false
	k.s.next_shot=k.s.sim_time+1.09
	k.d.stats.swings+=1
	k.s.shots+=1
	k.d.g.proof.event("swing",{"side":side,"speed":k.s.body.linear_velocity.length()})

func phase()->String:
	if time<0:return "就绪"
	if time<.22:return "蓄势"
	if time<.56:return "斩击"
	return "恢复"

func pose(dt:float,amount:float):
	if amount<=0.:
		if length>0:reset()
		k.f.write_global_pose(bone,rack)
		return
	var old=time
	if time>=0.:
		time+=dt
		if old<.20 and time>=.20:k.d.g.sound.event("slash","blade")
		if time>1.08:time=-1.
	var wind:=smoothstep(0.,.22,time)
	var cross:=smoothstep(.21,.57,time)
	var rest:=smoothstep(.58,1.04,time)
	var sweep:=wind-2.*cross+rest
	var travel:=sin(PI*cross)
	var yaw:float=lerpf(-.58,-side*1.19*sweep,wind-rest)
	var pitch:float=.44*(1.-wind+rest)+.38*sweep-.22*travel
	var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var shoulder:Vector3=k.sk.get_bone_global_pose(k.f.arms[1].upper).origin
	var grip:=Vector3(4.7+side*3.8*sweep-2.95*travel,5.66+2.35*sweep,-3.58-2.38*travel)
	if not k.s.weapon_raised:grip=Vector3(5,3,-2)
	var wrist:=grip+basis.z*1.22
	var draw:=smoothstep(0.,.7,amount)
	var pickup:=Vector3(3.3,8.36,2.7)
	var hand:Vector3=k.sk.get_bone_global_pose(k.f.arms[1].hand).origin
	var goal:=hand.lerp(pickup,smoothstep(0.,.27,amount)).lerp(wrist,smoothstep(.26,.94,amount))
	goal.y+=1.5*sin(PI*smoothstep(.26,.89,amount))
	goal=shoulder+(goal-shoulder).limit_length(5.64)
	k.f.solve_arm(k.f.arms[1],goal,k.f.primary_hand_basis(basis),draw,1.)
	var actual:Vector3=k.sk.get_bone_global_pose(k.f.arms[1].hand).origin
	grip=actual-basis.z*1.22
	var hilt:=Transform3D(basis*Basis(Vector3.RIGHT,-PI*.5),grip-basis.z*.31)
	k.f.write_global_pose(bone,rack.interpolate_with(hilt,smoothstep(.25,.87,amount)))
	var current:Transform3D=k.sk.global_transform*Transform3D(basis,grip-basis.z*2.18)
	length=12.8*smoothstep(.73,1.,amount)
	source.visible=length>.01
	source.global_transform=current
	source.scale.z=maxf(.001,length)
	if not made_contact and time>=.21 and old<=.57 and length>12.:
		sweep_blade(current)
	last=current

func sweep_blade(current:Transform3D):
	var a:=last.origin-last.basis.z*length
	var b:=current.origin-current.basis.z*length
	var steps:=ceili(maxf(a.distance_to(b),last.origin.distance_to(current.origin))/.25)+1
	for i in range(1,steps+1):
		var tx:=last.interpolate_with(current,float(i)/steps)
		var hit:Dictionary=k.s.cast_line(tx.origin,tx.origin-tx.basis.z*length)
		if hit.is_empty():continue
		made_contact=true
		k.s.pulse.spark.global_position=hit.position
		k.s.pulse.spark.restart()
		k.d.g.proof.event("edge_contact",{"hilt":tx.origin,"tip":tx.origin-tx.basis.z*length,"point":hit.position,"id":hit.collider.get_meta("track_id",""),"t":time})
		k.strike(hit,3)
		return
