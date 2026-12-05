extends Node3D
## Coordinates are local to the seat. +Z is the front of a display, -Z is flight.
signal contacted

const ASSET = preload("res://integration/cabin/linear_seat.glb")
const EYE = Vector3(0,1.45,.26)
const PRESS_TIME = .43
const HOLD_END = .53
const END_TIME = .99
const ARM_LENGTH = Vector2(.303,.267)
const LEG_LENGTH = Vector2(.407,.407)
var skeleton: Skeleton3D
var rest := {}
var bones := {}
var sticks: Array[Node3D] = []
var pedals: Array[Node3D] = []
var hydraulic: Array[Node3D] = []
var body_offset := Vector3.ZERO
var translation_input := Vector3.ZERO
var rotation_input := Vector3.ZERO
var manual_brake := 0.0
var reach_clock := -1.0
var reach_side := 1
var reach_target := Vector3.ZERO
var reach_value := 0.0
var cancel_start := 0.0
var cancel_clock := -1.0
var contact_sent := false
var contact_count := 0
var return_count := 0
var last_contact_error := -1.0
var grip_residual := 0.0
var pedal_residual := 0.0
var fingers_world := [Vector3.ZERO,Vector3.ZERO]
var wrist_actual := [Vector3.ZERO,Vector3.ZERO]
var contact_key: Node3D
var last_stick := [Vector3.ZERO,Vector3.ZERO]
var last_pedal := [Vector3.ZERO,Vector3.ZERO]

func get_eye_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT,deg_to_rad(-18)),EYE+body_offset*.36)

func get_screen_pose(i: int) -> Transform3D:
	var side := float(clampi(i,0,2)-1)
	var rot := Basis(Vector3.UP,-side*deg_to_rad(22))*Basis(Vector3.RIGHT,deg_to_rad(-15))
	var at := Vector3(side*.366,1.045,-.37)
	if i==1:
		rot=Basis(Vector3.RIGHT,deg_to_rad(-13))
		at=Vector3(0,1.095,-.445)
	return Transform3D(rot,at)

func get_screen_size(i: int) -> Vector2:
	return Vector2(.398,.236) if i==1 else Vector2(.322,.205)

func get_button_pose() -> Transform3D:
	return get_screen_pose(1)*Transform3D(Basis.IDENTITY,Vector3(.137,-.145,.010))

func get_button_size() -> Vector2:
	return Vector2(.041,.020)

func inspection_pose(view_name: String) -> Transform3D:
	var from := Vector3(1.94,1.10,-.21)
	var to := Vector3(0,.91,-.006)
	match view_name:
		"hands":
			from=Vector3(.63,1.32,.175);to=Vector3(.238,1.015,-.175)
		"pedals":
			from=Vector3(.008,.716,-.408);to=Vector3(.005,.274,-.450)
		"front":
			from=Vector3(0,1.30,-1.92);to=Vector3(0,.99,.08)
		"top":
			from=Vector3(.01,2.63,.04);to=Vector3(0,.85,-.04)
		"eye":
			return get_eye_pose()
	return Transform3D(Basis.looking_at(to-from,Vector3.UP),from)

func _ready() -> void:
	var asset := ASSET.instantiate() as Node3D
	add_child(asset)
	skeleton=asset.find_children("*","Skeleton3D",true,false)[0]
	for index in skeleton.get_bone_count():
		var n := String(skeleton.get_bone_name(index))
		bones[n]=index
		rest[n]=skeleton.get_bone_global_rest(index)
	for mesh in asset.find_children("*","MeshInstance3D",true,false):
		mesh.layers=4 if mesh.name=="HeadGear" else 2
	for tag in ["L","R"]:
		sticks.append(asset.find_child("Raker"+tag,true,false))
		pedals.append(asset.find_child("Pedal"+tag,true,false))
	_make_consoles()
	for i in 2:
		var ram:=CylinderMesh.new();ram.top_radius=.024;ram.bottom_radius=.024;ram.height=1;ram.radial_segments=16
		hydraulic.append(_surface("TelescopingRakerBase",_mat("7f8a88",.6,.45),ram,Transform3D.IDENTITY))
	drive_pose(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,0.0)

func touch(point_in_cabin: Vector3) -> bool:
	if reach_clock>=0 or cancel_clock>=0 or not skeleton:
		return false
	reach_side=0 if point_in_cabin.x<0 else 1
	var tag := "L" if reach_side==0 else "R"
	var target_wrist := point_in_cabin-_index_offset(tag,1.0)
	if target_wrist.distance_to(_rest_at("Upper"+tag)+body_offset)>.567:
		return false
	reach_target=point_in_cabin
	reach_clock=0.0
	contact_sent=false
	return true

func cancel_touch() -> void:
	if reach_clock<0: return
	cancel_start=reach_value
	cancel_clock=0
	reach_clock=-1
	contact_sent=true

func drive_pose(translation: Vector3,rotation_command: Vector3,local_acceleration: Vector3,brake: bool,delta: float) -> void:
	if not skeleton: return
	var dt := maxf(0,delta)
	var blend := 1.0-exp(-dt*15)
	translation_input=translation_input.lerp(translation.clamp(Vector3.ONE*-1,Vector3.ONE),blend)
	rotation_input=rotation_input.lerp(rotation_command.clamp(Vector3.ONE*-1,Vector3.ONE),blend)
	manual_brake=lerpf(manual_brake,1.0 if brake else 0.0,blend)
	var g := local_acceleration.limit_length(45.0)
	body_offset=body_offset.lerp(Vector3(-g.x*.00048,-g.y*.00037,-g.z*.00055),1-exp(-dt*9))
	_update_gesture(dt)
	_pose_bone("Chest",_rest_at("Chest")+body_offset*.55,Basis(Vector3.RIGHT,body_offset.z*1.8)*Basis(Vector3.FORWARD,body_offset.x*.9))
	_pose_bone("Head",_rest_at("Head")+body_offset,Basis(Vector3.RIGHT,body_offset.z*2))
	grip_residual=0;pedal_residual=0
	for i in 2:
		_pose_leg(i)
		_pose_arm(i)
	if reach_clock>=PRESS_TIME and not contact_sent:
		last_contact_error=(fingers_world[reach_side] as Vector3).distance_to(reach_target)
		if last_contact_error<=.006:
			contact_sent=true
			contact_count+=1
			contacted.emit()
	if contact_key:
		var stroke := 0.0
		if reach_target.distance_to(get_button_pose().origin)<.032 and reach_clock>=PRESS_TIME and reach_clock<HOLD_END:
			stroke=.0035*sin(PI*inverse_lerp(PRESS_TIME,HOLD_END,reach_clock))
		contact_key.transform=get_button_pose()*Transform3D(Basis.IDENTITY,Vector3(0,0,-stroke))

func _update_gesture(dt: float) -> void:
	if cancel_clock>=0:
		cancel_clock+=dt
		reach_value=cancel_start*(1-smoothstep(0,.35,cancel_clock))
		if cancel_clock>=.35: cancel_clock=-1;return_count+=1
	elif reach_clock>=0:
		# Preserve one complete contact pose even if a slow frame crosses both thresholds.
		if reach_clock<PRESS_TIME and reach_clock+dt>=PRESS_TIME:
			reach_clock=PRESS_TIME
		else: reach_clock+=dt
		if reach_clock<=PRESS_TIME: reach_value=smoothstep(0,PRESS_TIME,reach_clock)
		elif reach_clock<HOLD_END: reach_value=1
		else: reach_value=1-smoothstep(HOLD_END,END_TIME,reach_clock)
		if reach_clock>=END_TIME: reach_clock=-1;return_count+=1
	else: reach_value=0

func _pose_leg(i: int) -> void:
	var side := -1.0 if i==0 else 1.0
	var tag := "L" if i==0 else "R"
	var pressure := clampf(manual_brake+maxf(0,side*rotation_input.z),0,1)
	var pivot := Vector3(side*.146,.247,-.298)
	var orient := Basis(Vector3.RIGHT,-pressure*.155)
	var move := Transform3D(orient,pivot-orient*pivot+Vector3(0,-pressure*.008,-pressure*.014))
	pedals[i].transform=move
	var hip := _rest_at("Thigh"+tag)
	var foot := move*_rest_at("Foot"+tag)
	var knee := _joint(hip,foot,LEG_LENGTH,Vector3(side*.18,1,-.35))
	_aim_bone("Thigh"+tag,"Shin"+tag,hip,knee)
	_aim_bone("Shin"+tag,"Foot"+tag,knee,foot)
	_pose_bone("Foot"+tag,foot,orient)
	last_pedal[i]=move*pivot-pivot
	var actual: Transform3D=skeleton.get_bone_global_pose(bones["Foot"+tag])
	pedal_residual=maxf(pedal_residual,actual.origin.distance_to(foot))

func _pose_arm(i: int) -> void:
	var side := -1.0 if i==0 else 1.0
	var tag := "L" if i==0 else "R"
	var pivot := Vector3(side*.308,.852,-.16)
	var orient: Basis
	var travel: Vector3
	if i==0:
		orient=Basis(Vector3.RIGHT,translation_input.z*.19)*Basis(Vector3.FORWARD,translation_input.x*.18)
		travel=Vector3(translation_input.x*.024,translation_input.y*.040,translation_input.z*.038)
	else:
		orient=Basis(Vector3.UP,rotation_input.y*.32)*Basis(Vector3.RIGHT,rotation_input.x*.22)*Basis(Vector3.FORWARD,rotation_input.z*.21)
		travel=Vector3(rotation_input.y*.029,rotation_input.x*.025,0)
	var device := Transform3D(orient,pivot-orient*pivot+travel)
	sticks[i].transform=device
	var socket:=pivot+Vector3(0,-.085,0)
	var endpoint:=device*pivot
	var span:=endpoint-socket
	var shaft:=Basis(Quaternion(Vector3.UP,span.normalized()))
	shaft.y*=span.length()
	hydraulic[i].transform=Transform3D(shaft,(endpoint+socket)*.5)
	last_stick[i]=device*Vector3(side*.308,.977,-.157)-Vector3(side*.308,.977,-.157)
	var r := reach_value if reach_side==i else 0.0
	var hand_basis := Basis(orient.get_rotation_quaternion().slerp(Quaternion.IDENTITY,r))
	var grip_target := device*_rest_at("Hand"+tag)
	var hand := grip_target
	if r>0:
		var desired := reach_target-_index_offset(tag,1)
		hand=grip_target.bezier_interpolate(grip_target+Vector3(side*.018,.121,.042),desired+Vector3(0,.075,.078),desired,r)
	var shoulder := _rest_at("Upper"+tag)+body_offset
	var distance := shoulder.distance_to(hand)
	if distance>ARM_LENGTH.x+ARM_LENGTH.y-.0001:
		hand=shoulder+shoulder.direction_to(hand)*(ARM_LENGTH.x+ARM_LENGTH.y-.0001)
	var elbow := _joint(shoulder,hand,ARM_LENGTH,Vector3(side*.60,-.83,.63))
	_aim_bone("Upper"+tag,"Fore"+tag,shoulder,elbow)
	_aim_bone("Fore"+tag,"Hand"+tag,elbow,hand)
	_pose_bone("Hand"+tag,hand,hand_basis)
	var actual: Transform3D=skeleton.get_bone_global_pose(bones["Hand"+tag])
	wrist_actual[i]=actual.origin
	if r<.0001: grip_residual=maxf(grip_residual,actual.origin.distance_to(grip_target))
	for digit in 5:
		var first := "D%d0%s"%[digit,tag]
		var start := hand+hand_basis*(_rest_at(first)-_rest_at("Hand"+tag))
		for seg in 3:
			var name_ := "D%d%d%s"%[digit,seg,tag]
			var rest_dir := _digit_vector(digit,seg,tag)
			var desired_dir := Vector3.FORWARD
			if digit==4: desired_dir=Vector3(-side*.65,-.22,-.73).normalized()
			var open := r if digit==0 else sin(r*PI)*.85+r*.20
			var direction := hand_basis*rest_dir.normalized().slerp(desired_dir,open)
			var rotation := Basis(Quaternion(hand_basis*rest_dir.normalized(),direction))*hand_basis
			_pose_bone(name_,start,rotation)
			start+=direction*rest_dir.length()
			if digit==0 and seg==2: fingers_world[i]=start+direction*.004

func _index_offset(tag: String,opened: float) -> Vector3:
	var result := _rest_at("D00"+tag)-_rest_at("Hand"+tag)
	for seg in 3:
		var v := _digit_vector(0,seg,tag)
		result+=v.normalized().slerp(Vector3.FORWARD,opened)*(v.length()+(.004 if seg==2 else 0.0))
	return result

func _digit_vector(digit: int,seg: int,tag: String) -> Vector3:
	var name_ := "D%d%d%s"%[digit,seg,tag]
	if seg<2: return _rest_at("D%d%d%s"%[digit,seg+1,tag])-_rest_at(name_)
	# Exported rest bone Y points exactly along the terminal sewn phalanx.
	var length: float
	var t: Transform3D=rest[name_]
	if digit==4: length=Vector3(.003,-.021,-.011).length()
	else: length=Vector3(.003,-.021,.004).length()
	return t.basis.y.normalized()*length

func _joint(a: Vector3,c: Vector3,lengths: Vector2,pole: Vector3) -> Vector3:
	var d := maxf(a.distance_to(c),.001)
	var axis := a.direction_to(c)
	var span := (lengths.x*lengths.x-lengths.y*lengths.y+d*d)/(2*d)
	var outward := (pole-axis*axis.dot(pole)).normalized()
	return a+axis*span+outward*sqrt(maxf(0,lengths.x*lengths.x-span*span))

func _rest_at(n: String) -> Vector3:
	var t: Transform3D=rest[n]
	return t.origin

func _aim_bone(n: String,child: String,start: Vector3,finish: Vector3) -> void:
	_pose_bone(n,start,Basis(Quaternion(_rest_at(n).direction_to(_rest_at(child)),start.direction_to(finish))))

func _pose_bone(n: String,at: Vector3,orientation: Basis) -> void:
	var t: Transform3D=rest[n]
	skeleton.set_bone_global_pose(bones[n],Transform3D(orientation*t.basis,at))

func diagnostics() -> Dictionary:
	return {"skeleton_bones":skeleton.get_bone_count(),"left_stick_m":last_stick[0],"right_stick_m":last_stick[1],
		"left_pedal_m":last_pedal[0],"right_pedal_m":last_pedal[1],"torso_offset_m":body_offset,
		"left_wrist":wrist_actual[0],"right_wrist":wrist_actual[1],"left_tip":fingers_world[0],"right_tip":fingers_world[1],
		"grip_error_m":grip_residual,"pedal_error_m":pedal_residual,"touch_error_m":last_contact_error,
		"reach":reach_value,"touches":contact_count,"returns":return_count,"busy":reach_clock>=0 or cancel_clock>=0}

func _surface(name_: String,material: Material,mesh: Mesh,t: Transform3D) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name=name_;item.mesh=mesh;item.material_override=material;item.layers=2
	add_child(item);item.transform=t
	return item

func _mat(c: String,metal: float,rough: float) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(c);m.metallic=metal;m.roughness=rough
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

func _box(name_: String,w: Vector3,t: Transform3D,m: Material) -> MeshInstance3D:
	var mesh:=BoxMesh.new();mesh.size=w
	return _surface(name_,m,mesh,t)

func _ring(name_: String,p: Transform3D,w: Vector2,rim: Vector2,metal: Material) -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loops: Array[PackedVector3Array]=[]
	for layer in 4:
		var size := w*.5+rim
		var z := -.038
		var chamfer := .018
		if layer==1: z=-.003
		if layer==2: size-=Vector2(.005,.005);z=.003;chamfer=.015
		if layer==3: size=w*.5;z=-.0007;chamfer=.002
		var x := size.x;var y := size.y;var k:=chamfer
		loops.append(PackedVector3Array([Vector3(-x+k,-y,z),Vector3(x-k,-y,z),Vector3(x,-y+k,z),Vector3(x,y-k,z),Vector3(x-k,y,z),Vector3(-x+k,y,z),Vector3(-x,y-k,z),Vector3(-x,-y+k,z)]))
	for k in 3:
		for j in 8:
			var a:=loops[k][j];var c:=loops[k+1][(j+1)%8]
			var b:=loops[k][(j+1)%8];var d:=loops[k+1][j]
			var n: Vector3=(b-a).cross(c-a).normalized()
			for v in [a,c,b,a,d,c]:
				builder.set_normal(n);builder.add_vertex(v)
	_surface(name_,metal,builder.commit(),p)

func _make_consoles() -> void:
	var frame:=_mat("516065",.48,.47);var graphite:=_mat("19272b",.32,.63)
	var screw:=_mat("929b94",.65,.44);var ochre:=_mat("ce9b56",.18,.5)
	for i in 3:
		var p:=get_screen_pose(i);var sz:=get_screen_size(i)
		_ring("ForgedBezel%d"%i,p,sz,Vector2(.019,.021),frame)
		_box("LCDBacking%d"%i,Vector3(sz.x,sz.y,.014),p*Transform3D(Basis.IDENTITY,Vector3(0,0,-.01)),graphite)
		for v in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
			var pos: Vector3=Vector3(v.x*(sz.x*.5+.008),v.y*(sz.y*.5+.009),.004)
			var screw_mesh:=CylinderMesh.new();screw_mesh.top_radius=.0038;screw_mesh.bottom_radius=.0038;screw_mesh.height=.0025;screw_mesh.radial_segments=8
			_surface("Fastener",screw,screw_mesh,p*Transform3D(Basis(Vector3.RIGHT,PI*.5),pos))
		if i==1:
			var rack:=p*Transform3D(Basis.IDENTITY,Vector3(.12,-.146,-.008))
			_box("ConfirmGuard",Vector3(.100,.035,.030),rack,frame)
			contact_key=_box("Confirm",Vector3(.041,.020,.010),get_button_pose(),ochre)
