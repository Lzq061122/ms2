extends SceneTree
## Exercise the same rig at intermediate lift values, with the left shield attached.
const Aircraft = preload("res://integration/sim/rx93_airframe.gd")
const Recorder = preload("res://integration/flight_proof.gd")
var model = Aircraft.new()
var serializer = Recorder.new()
var folder: String
var sample := 0

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	call_deferred("run")

func record_pose(lift: float, direction: Vector3, pulse: float) -> void:
	model.step(1.0/60.0, Vector3.ZERO, 0.0, direction, lift, Vector3.ZERO, pulse)
	model.update_mounts()
	var rig: Skeleton3D = model.skeleton
	var transforms := {}
	for i in rig.get_bone_count():
		var bone := rig.get_bone_name(i)
		transforms[bone] = rig.get_bone_global_pose(i) * rig.get_bone_global_rest(i).affine_inverse()
	var data := {"skin":transforms,"weapon_pose":model.weapon_transform,"lift":lift,
		"primary":model.primary_error,"support":model.support_error,"ready":model.braced()}
	sample += 1
	FileAccess.open(folder.path_join("%03d.json" % sample),FileAccess.WRITE).store_string(JSON.stringify(serializer.serial(data)))

func run() -> void:
	model.configure_response(2.0)
	root.add_child(model)
	for i in 12:
		record_pose(i/11.0,Vector3.FORWARD,0)
	for pair in [[0.0,24.0],[1.0,9.0]]:
		for i in 24:
			var phi := TAU*i/24
			var axis := Vector3(cos(phi),sin(phi),0.0)
			var aim := Vector3.FORWARD.slerp(axis,float(pair[1])/90.0)
			for j in 21:
				model.step(1.0/60.0,Vector3.ZERO,0.0,aim,1.0,Vector3.ZERO,0.0)
			record_pose(1.,aim,0.0)
			record_pose(1.,aim,1.0)
		for i in 20:
			model.step(1.0/60.0,Vector3.ZERO,0.0,Vector3.FORWARD,1.0,Vector3.ZERO,0.0)
		for i in 26:
			model.support_blend = absf(float(pair[0])-i/25.0)
			model.two_handed = model.support_blend > .5
			record_pose(1.,Vector3.FORWARD,0)
	for i in 8:
		var axis := Vector3(cos(i*PI/4),sin(i*PI/4),0)
		var aim := Vector3.FORWARD.slerp(axis,.1)
		for j in 20:
			model.step(1.0/60.0,Vector3.ZERO,0.0,aim,1.0,Vector3.ZERO,0.0)
		for j in 34:
			model.support_blend = minf(j*.0308333333,1.0)
			model.two_handed = true
			record_pose(1.0,aim,0)
		model.two_handed = false
		model.support_blend = 0.
		aim = Vector3.FORWARD.slerp(axis,24.0/90.0)
		for j in 20:
			model.step(1.0/60.0,Vector3.ZERO,0.0,aim,1.0,Vector3.ZERO,0.0)
		for j in 21: record_pose(j/20.,aim,0.)
	serializer.free()
	quit()
