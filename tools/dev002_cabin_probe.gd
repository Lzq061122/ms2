extends SceneTree
## Seating/skin checks share the production asset, skeleton and drive/touch entry points.
const CABIN=preload("res://integration/cabin/cabin.gd")
var cabin
var signals_seen:=0
var failures:=0
var proof:={}
var camera: Camera3D
var output: String
var take_images:=false
var root3d: Node3D
var pilot_mesh: MeshInstance3D
var witnesses: Array = []

func _find_vertex(at: Vector3) -> Dictionary:
	var nearest:=INF
	var record: Dictionary={}
	for si in pilot_mesh.mesh.get_surface_count():
		var arrays:=pilot_mesh.mesh.surface_get_arrays(si)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array=arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
		var stride:=int(weights.size()/vertices.size())
		for vi in vertices.size():
			var d:=vertices[vi].distance_squared_to(at)
			if d>=nearest: continue
			nearest=d
			record={"point":vertices[vi],"weights":weights.slice(vi*stride,(vi+1)*stride),"ids":ids.slice(vi*stride,(vi+1)*stride)}
	return record

func _skin_position(w: Dictionary) -> Vector3:
	var point:=Vector3.ZERO
	var skin:=pilot_mesh.skin
	for i in w.weights.size():
		var weight:float=w.weights[i]
		if weight<=0: continue
		var bind:int=w.ids[i]
		var index:=skin.get_bind_bone(bind)
		if index<0: index=cabin.skeleton.find_bone(skin.get_bind_name(bind))
		var t:Transform3D=cabin.skeleton.get_bone_global_pose(index)*skin.get_bind_pose(bind)
		point+=t*(w.point as Vector3)*weight
	return point

func _initialize() -> void:
	call_deferred("_run")

func _check(name_: String,ok: bool) -> void:
	if not ok: failures+=1;push_error(name_)

func drive(v: Vector3,r: Vector3,acc: Vector3,brake: bool,frames: int) -> Dictionary:
	for i in frames: cabin.drive_pose(v,r,acc,brake,1.0/60)
	return cabin.diagnostics()

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	output=ProjectSettings.globalize_path("res://../assets/dev002/cabin/evidence")
	if args.size()>0: output=args[0]
	DirAccess.make_dir_recursive_absolute(output)
	take_images=DisplayServer.get_name()!="headless"
	if take_images: DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	root3d=Node3D.new();root.add_child(root3d)
	cabin=CABIN.new();root3d.add_child(cabin);cabin.contacted.connect(func():signals_seen+=1)
	if take_images: _stage()
	if args.has("--motion"):
		await _motion_sample()
		quit()
		return
	var rest: Dictionary=drive(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,30)
	proof["rest"]=rest
	pilot_mesh=cabin.find_child("PressureSuit",true,false)
	for side in 2:
		var tag: String="L" if side==0 else "R"
		var sign_:float=-1.0 if side==0 else 1.0
		var tip:Vector3=rest.left_tip if side==0 else rest.right_tip
		witnesses.append({"index":_find_vertex(tip),"boot":_find_vertex(Vector3(sign_*.146+.046,.274,-.447))})
	var counts: Array=[]
	for si in pilot_mesh.mesh.get_surface_count():
		var data:=pilot_mesh.mesh.surface_get_arrays(si)
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX];var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
		var count:=0;var stride:=int(weights.size()/vertices.size())
		for vi in vertices.size():
			var influences:=0
			for j in stride:
				if weights[vi*stride+j]>.005: influences+=1
			if influences>1: count+=1
		counts.append(count)
	proof["multi_bone_vertices_per_material_surface"]=counts
	_check("registered 45 pilot bones",rest.skeleton_bones==45)
	var left: Dictionary=drive(Vector3(.32,.58,-.91),Vector3.ZERO,Vector3(0,0,-18),false,55)
	proof["translation"]=left
	_check("translation moves only the left raker",left.left_stick_m.length()>.035 and left.right_stick_m.length()<.00001)
	_check("forward acceleration pushes pilot into backrest",left.torso_offset_m.z>.008)
	drive(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,90)
	var right: Dictionary=drive(Vector3.ZERO,Vector3(.55,-.37,.85),Vector3.ZERO,false,60)
	proof["rotation"]=right
	if take_images: await _grab("pedal-right","pedals")
	var opposite: Dictionary=drive(Vector3.ZERO,Vector3(0,0,-.9),Vector3.ZERO,false,100)
	_check("left pedal moves alone",opposite.left_pedal_m.length()>.008 and opposite.right_pedal_m.length()<.00001)
	proof["left_roll"]=opposite
	if take_images: await _grab("pedal-left","pedals")
	_check("rotation moves only the right raker",right.right_stick_m.length()>.017 and right.left_stick_m.length()<.00001)
	_check("differential roll pedals",right.right_pedal_m.length()>.008 and right.left_pedal_m.length()<.00001)
	var auto: Dictionary=drive(Vector3.ZERO,Vector3.ZERO,Vector3(0,0,19),false,100)
	proof["automatic_deceleration"]=auto
	_check("automatic reverse thrust moves torso but controls rest",auto.torso_offset_m.z<-.009 and auto.left_stick_m.length()<.00001 and auto.right_stick_m.length()<.00001 and auto.left_pedal_m.length()<.00001)
	var brake: Dictionary=drive(Vector3.ZERO,Vector3.ZERO,Vector3(0,0,19),true,50)
	proof["manual_brake"]=brake
	if take_images: await _grab("pedal-brake","pedals")
	var boot_gaps: Array=[]
	for i in 2:
		var sole:=_skin_position(witnesses[i].boot)
		var flat:Vector3=cabin.pedals[i].transform.affine_inverse()*sole
		boot_gaps.append(flat.y-.2755)
		_check("weighted sole mesh meets pedal cleats",absf(flat.y-.2755)<.004)
	proof["braking_boot_to_pedal_cleats_m"]=boot_gaps
	_check("manual brake moves both pedals",minf(brake.left_pedal_m.length(),brake.right_pedal_m.length())>.01)
	drive(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,90)
	if take_images:
		for key in ["front","top","side","eye","hands","pedals"]: await _grab(key,key)
	var results: Array=[]
	for i in 3:
		var pose: Transform3D=cabin.get_screen_pose(i); var sz: Vector2=cabin.get_screen_size(i)
		for uv in [Vector2(0,0),Vector2(-.49,-.49),Vector2(-.49,.49),Vector2(.49,-.49),Vector2(.49,.49)]:
			var target: Vector3=pose*Vector3(uv.x*sz.x,uv.y*sz.y,0)
			var before:=signals_seen
			var accepted: bool=cabin.touch(target)
			var contact_error: float=-1
			var vertex_error:float=-1
			for frame in 65:
				cabin.drive_pose(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,1.0/60)
				if frame==28:
					contact_error=cabin.diagnostics().touch_error_m
					vertex_error=_skin_position(witnesses[cabin.reach_side].index).distance_to(target)
					if take_images and uv==Vector2.ZERO and i==1: await _grab("contact","hands")
			results.append({"screen":i,"relative":uv,"accepted":accepted,"emissions":signals_seen-before,"residual_m":contact_error,"actual_skinned_fingertip_vertex_m":vertex_error})
			_check("screen %s %s reach"%[i,uv],accepted and signals_seen==before+1 and contact_error<.006 and vertex_error<.006 and not cabin.diagnostics().busy)
	proof["screen_contact_tests"]=results
	var under_load: Array=[]
	for i in 3:
		for direction in [Vector3(-22,19,-24),Vector3(22,-19,24)]:
			drive(Vector3(.8,-.5,-1),Vector3(.4,-.6,.8),direction,false,70)
			var pose:Transform3D=cabin.get_screen_pose(i)
			var size:Vector2=cabin.get_screen_size(i)
			var uv:=Vector2(.45,.45)
			if i==0: uv.x=-.45
			var point:=pose*Vector3(uv.x*size.x,size.y*uv.y,0)
			var initial:=signals_seen;var accepted:bool=cabin.touch(point)
			var actual_error:float=-1
			for frame in 65:
				cabin.drive_pose(Vector3(.8,-.5,-1),Vector3(.4,-.6,.8),direction,false,1./60.)
				if frame==28: actual_error=_skin_position(witnesses[cabin.reach_side].index).distance_to(point)
			_check("contact during combined motion",accepted and signals_seen==initial+1 and actual_error<.006)
			under_load.append({"screen":i,"accel_m_s2":direction,"mesh_error_m":actual_error,"accepted":accepted})
	proof["contact_under_load"]=under_load
	drive(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,100)
	var before:=signals_seen
	var target: Transform3D=cabin.get_button_pose()
	cabin.touch(target.origin)
	drive(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,10);cabin.cancel_touch()
	drive(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,70)
	_check("cancel cannot issue a contact",signals_seen==before and not cabin.diagnostics().busy)
	var accepted:bool=cabin.touch(target.origin)
	drive(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,false,75)
	_check("physical key",accepted and signals_seen==before+1)
	_check("unreachable request refused",not cabin.touch(Vector3(8,4,8)))
	_check("feet and hands regrasp",cabin.diagnostics().grip_error_m<.002 and cabin.diagnostics().pedal_error_m<.002)
	proof["final"]=cabin.diagnostics()
	var after:Dictionary=proof["final"]
	_check("both pedals return to neutral",after.left_pedal_m.length()<.00001 and after.right_pedal_m.length()<.00001)
	if take_images: await _grab("pedal-return","pedals")
	proof["failures"]=failures
	var file:=FileAccess.open(output.path_join("measurements.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(proof,"  "));file.close()
	print("CABIN_CHECK complete failures=",failures," contact_count=",signals_seen," output=",output)
	quit(0 if failures==0 else 1)

func _motion_sample() -> void:
	# A continuous fixed-step inspection take. Normal input/flight video is recorded in the training scene.
	camera.transform=cabin.inspection_pose("hands")
	camera.fov=66;camera.cull_mask=6
	for frame in 330:
		var trans:=Vector3.ZERO;var turn:=Vector3.ZERO;var acc:=Vector3.ZERO;var brake:=false
		if frame>=15 and frame<74:
			trans=Vector3(-.9,.55,-.87);acc=Vector3(-8,5,-16)
		elif frame>=83 and frame<139:
			turn=Vector3(.56,-.85,.70)
		elif frame>=147 and frame<177: acc=Vector3(0,0,20)
		elif frame>=180 and frame<210: brake=true;acc=Vector3(0,0,18)
		if frame==215: cabin.touch(cabin.get_screen_pose(1).origin)
		if frame==272: cabin.touch(cabin.get_screen_pose(0).origin)
		cabin.drive_pose(trans,turn,acc,brake,1./30.)
		await process_frame

func _stage() -> void:
	var env:=WorldEnvironment.new();var world:=Environment.new()
	world.background_mode=Environment.BG_COLOR;world.background_color=Color("263238")
	world.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world.ambient_light_color=Color("d7e3e1");world.ambient_light_energy=.76
	env.environment=world;root3d.add_child(env)
	for v in [Vector3(1.7,2.4,-.9),Vector3(-1.3,1.6,.5)]:
		var light:=OmniLight3D.new();light.omni_range=6;light.light_energy=2.9;light.layers=6;light.light_cull_mask=6
		root3d.add_child(light);light.position=v
	camera=Camera3D.new();root3d.add_child(camera);camera.near=.026;camera.far=12;camera.make_current()

func _grab(filename: String,view: String) -> void:
	camera.transform=cabin.inspection_pose(view);camera.fov=62 if view=="eye" else 50
	camera.cull_mask=2 if view=="eye" else 6
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(filename+".png"))
