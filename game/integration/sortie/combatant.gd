extends RefCounted

# Each local volume resolves to one outer plate and the system immediately under it.
var id:String
var root:Node3D
var parts:={}
var bodies:=[]
var mounts:=[]
var jets:=[]
var track:=Vector3.ZERO
var velocity:=Vector3.ZERO
var acceleration:=Vector3.ZERO
var state:="护航"
var age:=0.
var sample_time:=-100.
var sample_velocity:=Vector3.ZERO
var scan_at:=0.
var wake_at:=0.
var slot:=0
var roll:=0.
var lift:=0.
var stagger:=0.
var dead:=false
var ship:=false
var pose:={}

func at(tag:String)->Node3D:
	return root.find_child(tag,true,false)

func part(tag:String,armor:float,hp:float,skin:Node3D=null):
	parts[tag]={"plate":armor,"hp":hp,"max":hp,"skin":skin}

func volume(parent:Node3D,tag:String,center:Vector3,size:Vector3,layer:=2)->AnimatableBody3D:
	var node:=AnimatableBody3D.new()
	node.sync_to_physics=false
	node.collision_layer=layer
	node.collision_mask=0
	node.set_meta("track_id",id)
	node.set_meta("part",tag)
	var collider:=CollisionShape3D.new()
	collider.shape=BoxShape3D.new()
	collider.shape.size=size
	node.add_child(collider)
	parent.add_child(node)
	node.position=center
	bodies.append(node)
	return node

func capacity(tag:String)->float:
	return parts[tag].hp/parts[tag].max

func apply(tag:String,power:float)->Dictionary:
	var part_data:Dictionary=parts[tag]
	var plate:float=part_data.plate
	var hp:float=part_data.hp
	part_data.plate=maxf(plate-power,0.)
	part_data.hp=maxf(hp-maxf(power-plate,0.),0.)
	var disabled:bool=hp>0 and part_data.hp<=0
	if disabled and tag!="core":
		for node in bodies:
			if node.get_meta("part")==tag:node.collision_layer=0
	dead=capacity("core")<=0.
	return {"id":id,"part":tag,"plate":part_data.plate,"hp":part_data.hp,"spall":plate>0 and part_data.plate==0,"disabled":disabled}

func player(body:Node3D,shield:bool):
	id="RX-93"
	root=body
	part("core",58,142)
	part("arm",11,20)
	part("drive",14,22)
	volume(body,"core",Vector3(0,2,0),Vector3(5.8,12,4.8),8)
	volume(body,"core",Vector3(0,8.8,0),Vector3(2.6,2.2,2.5),8)
	pose.arm=volume(body,"arm",Vector3.ZERO,Vector3(2.8,3.8,3.4),8)
	volume(body,"drive",Vector3(0,3,3.6),Vector3(6,6,2.6),8)
	for side in [-1,1]:volume(body,"drive",Vector3(side*1.92,-6.8,0),Vector3(2.7,7,3.3),8)
	if shield:
		part("shield",24,32)
		pose.shield=volume(body,"shield",Vector3.ZERO,Vector3(14.85,4.51,1.64),8)

func player_pose(kit):
	var sk:Skeleton3D=kit.sk
	var upper:Vector3=sk.get_bone_global_pose(kit.f.arms[1].upper).origin
	var wrist:Vector3=sk.get_bone_global_pose(kit.f.arms[1].hand).origin
	pose.arm.global_position=sk.to_global(upper.lerp(wrist,.64))
	if pose.has("shield"):
		var mount:Transform3D=sk.get_bone_global_pose(kit.f.shield_id)
		var change:Basis=mount.basis.orthonormalized()*sk.get_bone_global_rest(kit.f.shield_id).basis.inverse()
		pose.shield.global_transform=sk.global_transform*Transform3D(change,mount.origin+change*Vector3(-.45,0,-.56))
		if kit.broken:pose.shield.collision_layer=0

func enemy(world,tag:String,index:int,start:Vector3):
	id=tag
	slot=index
	ship=index<0
	var asset="Cruiser" if ship else "Escort"
	root=load("res://private_rx93/"+asset+".glb").instantiate()
	world.add_child(root)
	root.position=start
	root.rotation.y=-1.54 if ship else PI
	if ship:
		part("core",88,240,at("Spine"))
		part("drive",22,42)
		part("bridge",18,34,at("Bridge"))
		volume(root,"core",Vector3(0,-.6,-4),Vector3(30,22,104))
		volume(root,"core",Vector3(0,-1,-67),Vector3(19,13,26))
		volume(root,"bridge",Vector3(0,17,9),Vector3(16,13,15))
		volume(root,"drive",Vector3(0,0,59),Vector3(30,17,22))
		for side in [-1,1]:
			volume(root,"drive",Vector3(22*side,1,50),Vector3(14,15,56))
		for i in 4:
			var gun=at("Turret"+str(i))
			var key="T"+str(i+1)
			part(key,12,18,gun)
			volume(gun,key,Vector3.ZERO,Vector3(12,7.5,11))
			equip(world,gun,[at("Port%d0"%i),at("Port%d2"%i)],key)
		for tag_name in ["Central0","Central2","Engine0","Engine2"]:plume(world,tag_name,4.3)
	else:
		for tag_name in ["Chest","Optic","ArmL","ArmR","ElbowL","ElbowR","HipL","HipR","KneeL","KneeR"]:
			pose[tag_name]=at(tag_name)
		part("core",17,38,at("TorsoSkin"))
		part("drive",7,20,at("Backpack"))
		part("arm",6,16,at("EmitterRig"))
		part("shield",13,16,at("Buckler"))
		volume(pose.Chest,"core",Vector3(0,-1,-.32),Vector3(5.8,6.3,4.13))
		volume(pose.Optic,"core",Vector3.ZERO,Vector3(2.9,2.46,2.95))
		volume(pose.Chest,"drive",Vector3(0,.5,3.22),Vector3(4.6,4.1,2.9))
		for side in ["L","R"]:
			volume(pose["Knee"+side],"drive",Vector3(0,-1,0),Vector3(2.6,7.4,3))
			volume(pose["Arm"+side],"arm" if side=="R" else "core",Vector3(0,-.7,0),Vector3(3.1,4,3.4))
			plume(world,"Heel"+side,.45)
			plume(world,"Nozzle"+side,.75)
		volume(at("Buckler"),"shield",Vector3(0,0,-.1),Vector3(3.6,7.5,1.8))
		volume(at("EmitterRig"),"arm",Vector3(0,0,-2),Vector3(1.8,2,7.2))
		equip(world,at("EmitterRig"),[at("BeamPort")],"arm")

func equip(world,pivot:Node3D,ports:Array,key:String):
	var beam=preload("res://beam.gd").new()
	world.add_child(beam)
	for ray in beam.rays:ray.hide()
	beam.flare.hide()
	for i in 3:
		var color:Color=[Color("fff1cb"),Color("ff6b42"),Color("e42649")][i]
		beam.components[i].albedo_color=color
		beam.components[i].emission=color
	beam.flare.light_color=Color("fc7550")
	mounts.append({"pivot":pivot,"ports":ports,"tag":key,"next":0.,"spent":0,"beam":beam,"kick":0.,"rest":pivot.position})

func plume(world,tag:String,r:float):
	var trail=world.get_parent().arena.cylinder(at(tag),"Ion",Vector3.ZERO,r,1.,world.get_parent().arena.lamp,10)
	trail.mesh.bottom_radius=.04
	trail.rotation.x=-PI/2
	jets.append(trail)

func animate(dt:float,t:float):
	stagger=move_toward(stagger,0.,dt*2.85)
	var drive:float=capacity("drive")
	var load_factor=clampf(acceleration.length()/(1.46 if ship else 10.),0.,1.)
	for i in jets.size():
		var j=jets[i]
		j.visible=drive>0 and not dead and load_factor>.045
		if j.visible:
			var local_dir:Vector3=j.get_parent().global_basis.orthonormalized().inverse()*-acceleration.normalized()
			var size:float=(18. if ship else 5.)*drive*load_factor*(1.3+.22*sin(t*36+i))
			j.basis=Basis(Quaternion(Vector3.DOWN,local_dir))*Basis.from_scale(Vector3(1.,size,1.))
			j.position=local_dir*size*.5
	for m in mounts:m.kick=move_toward(m.kick,0.,dt*4.)
	if ship:return
	var local=root.global_basis.orthonormalized().inverse()*acceleration
	var kick:float=mounts[0].kick
	var broken=capacity("arm")==0
	lift=move_toward(lift,1. if state in ["瞄准","射击","侧移"] and not broken else 0.,dt*1.95)
	roll=lerpf(roll,clampf(-local.x*.054,-.54,.54),1.-exp(-6.*dt))
	pose.Chest.rotation=Vector3(clampf(local.z*.033,-.39,.39)+stagger*.34+kick*.11,0,roll)
	pose.Optic.rotation=Vector3(-pose.Chest.rotation.x*.69,.16*sin(t*2.),-roll*.76)
	pose.ArmR.rotation.x=.16+lift*.83+kick*.12-.4*stagger
	pose.ElbowR.rotation.x=.51+.56*lift
	pose.ArmL.rotation.x=.12+.29*lift
	pose.ElbowL.rotation.x=.64+.37*lift
	for sign_x in [-1,1]:
		var side="R" if sign_x==1 else "L"
		var hip=pose["Hip"+side]
		hip.rotation=Vector3(.23+.14*sign_x+local.z*.049+roll*sign_x*.6+.09*sin(t*3.+sign_x),.12*sign_x,sign_x*(.21+load_factor*.16)-roll*.76)
		pose["Knee"+side].rotation.x=-.28-.16*sign_x-.54*load_factor-.38*stagger
	if drive==0:pose.Chest.rotation.z+=.58*sin(t*2.)

func snapshot()->Dictionary:
	var health={}
	for key in parts:health[key]=[parts[key].plate,parts[key].hp]
	return {"id":id,"mode":state,"pos":root.position,"v":velocity,"accel":acceleration,"hp":health,"dead":dead,"shots":mounts.map(func(m):return m.spent)}
