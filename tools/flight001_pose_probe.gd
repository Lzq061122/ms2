extends SceneTree
## Isolated real-rig review. Commands are scripted. No keyboard or mouse events are synthesized here.
const Sim = preload("res://integration/sim/simulation.gd")
const Optics = preload("res://integration/optics.gd")
const Cabin = preload("res://integration/cabin/cabin.gd")
var sim = Sim.new()
var optics = Optics.new()
var cabin = Cabin.new()
var deck = preload("res://integration/avionics/avionics.gd").new()
var out := ""
var pointer_study := false
var rows := []
var views := {}
var failures := 0

func _initialize() -> void:
	call_deferred("exercise")

func ticks(count: int) -> void:
	for i in count:
		await physics_frame
		optics.step(sim,cabin,1.0/60.0)
		deck.sensor_in_cabin=optics.sensor_in_cabin

func exercise() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--pointer-modes":
			pointer_study=true
		if arg.begins_with("--pose-output="):
			out = arg.trim_prefix("--pose-output=")
	if out.is_empty():
		push_error("Supply -- --pose-output=directory")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	root.add_child(optics)
	optics.feed.add_child(sim)
	root.add_child(cabin)
	cabin.add_child(deck)
	deck.configure(cabin,sim,optics.eye)
	deck.set_world_camera(optics.sensor)
	for key in ["head","full","arm"]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(960,540)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.world_3d = optics.feed.find_world_3d()
		optics.add_child(viewport)
		var camera := Camera3D.new()
		viewport.add_child(camera)
		camera.make_current()
		views[key] = camera
	await ticks(50)
	if pointer_study:
		await pointer_modes()
		finish()
		return
	await sample("ready")
	await sample("alternative-narrow",65.0)
	var fitted: Transform3D = sim.frame.lens_rest
	sim.frame.lens_rest.basis = Basis.IDENTITY
	sim.frame.update_mounts()
	optics.step(sim,cabin,0.0)
	await sample("alternative-level")
	sim.frame.lens_rest = fitted
	sim.frame.update_mounts()
	optics.step(sim,cabin,0.0)
	sim.set_controls(Vector3.FORWARD,Vector3.ZERO,false)
	await ticks(32)
	await sample("thrust")
	# Compare the two pose mixers at the very same physics state and animation weights.
	sim.frame.mixed_pose = false
	sim.frame.step(0.0,sim.acceleration,sim.frame.rotation_load.y,sim.frame.aim_direction,sim.raise_weight,sim.thrust,sim.recoil_pulse)
	sim.frame.update_mounts()
	optics.step(sim,cabin,0.0)
	await sample("combat-thrust")
	sim.frame.mixed_pose = true
	sim.toggle_coupled()
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
	await ticks(65)
	await sample("coast")
	sim.set_controls(Vector3.RIGHT,Vector3.ZERO,false)
	sim.toggle_pointer_mode()
	sim.apply_pointer(Vector2(-.32,.08))
	await ticks(35)
	await sample("strafe-and-aim")
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,true)
	await ticks(10)
	await sample("brake")
	sim.trigger()
	for step_index in 8:
		await ticks(1)
		if sim.frame.recoil > 0.8:
			break
	if sim.frame.recoil < 0.8:
		failures+=1
	await sample("pulse")
	optics.looking = Vector2(1.25,.17)
	await ticks(45)
	await sample("look-side")
	optics.looking = Vector2.ZERO
	sim.apply_pointer(-sim.pointer_angles())
	await ticks(70)
	await sample("returned")
	sim.set_controls(Vector3.UP,Vector3.ZERO,false)
	await ticks(21)
	await sample("rise")
	sim.set_controls(Vector3.DOWN,Vector3.ZERO,false)
	await ticks(24)
	await sample("descend")
	sim.set_controls(Vector3.ZERO,Vector3(0.3,0.6,-0.5),false)
	await ticks(26)
	await sample("turn")
	sim.set_controls(Vector3.ZERO,Vector3.ZERO,false)
	sim.weapon_raised = false
	await ticks(34)
	await sample("stow")
	sim.weapon_raised = true
	await ticks(9)
	await sample("raising")
	await ticks(38)
	await sample("raised-again")
	finish()

func finish() -> void:
	var f := FileAccess.open(out.path_join("rig.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(rows,"  "))
	f.close()
	print("POSE_REVIEW_FAILURES ",failures)
	quit(1 if failures else 0)

func pointer_modes() -> void:
	await sample("normal-rest")
	sim.set_controls(Vector3.FORWARD, Vector3.ZERO,false)
	for i in 5:
		sim.apply_pointer(Vector2(.065,.014))
		await ticks(1)
	await ticks(5)
	await sample("normal-lead")
	if sim.frame.head_angles.x <= .02:
		failures+=1
	var leading_head: Transform3D = sim.frame.lens.global_transform
	var leading_reference: Basis = sim.flight_reference
	sim.toggle_pointer_mode()
	await sample("leading-switch")
	if not sim.frame.lens.global_transform.is_equal_approx(leading_head) or not sim.flight_reference.is_equal_approx(leading_reference):
		failures+=1
	sim.toggle_pointer_mode()
	sim.toggle_coupled()
	sim.set_controls(Vector3.ZERO, Vector3.ZERO,false)
	await ticks(190)
	await sample("normal-settled")
	var reference_before: Basis = sim.flight_reference
	var crown_before: Transform3D = sim.frame.lens.global_transform
	var gun_before: Transform3D = sim.frame.muzzle.global_transform
	sim.toggle_pointer_mode()
	if not sim.frame.lens.global_transform.is_equal_approx(crown_before) or not sim.frame.muzzle.global_transform.is_equal_approx(gun_before):
		failures+=1
	await sample("independent-entry")
	var initial_head: Basis = sim.body.global_basis.inverse()*sim.frame.lens.global_basis
	var initial_axis: Vector3 = sim.body.global_basis.inverse()*(-sim.frame.muzzle.global_basis.z)
	sim.apply_pointer(Vector2(-.31,.04))
	await ticks(35)
	await sample("independent-side")
	sim.apply_pointer(Vector2(1.1,-.09))
	await ticks(36)
	await sample("independent-cross-body")
	sim.apply_pointer(Vector2(-1.6,.18))
	await ticks(60)
	await sample("independent-limit")
	var head_now: Basis = sim.body.global_basis.inverse()*sim.frame.lens.global_basis
	var axis_now: Vector3 = sim.body.global_basis.inverse()*(-sim.frame.muzzle.global_basis.z)
	if initial_head.get_rotation_quaternion().angle_to(head_now.get_rotation_quaternion()) > deg_to_rad(.6):
		failures+=1
	if initial_axis.angle_to(axis_now) < .20 or not sim.flight_reference.is_equal_approx(reference_before):
		failures+=1
	sim.trigger()
	for i in 8:
		await ticks(1)
		if sim.frame.recoil>.8: break
	await sample("independent-pulse")
	optics.looking=Vector2(.64,-.13)
	await ticks(35)
	await sample("independent-watch")
	optics.looking=Vector2.ZERO
	await ticks(55)
	await sample("independent-returned")
	crown_before=sim.frame.lens.global_transform
	gun_before=sim.frame.muzzle.global_transform
	sim.toggle_pointer_mode()
	if not sim.frame.lens.global_transform.is_equal_approx(crown_before) or not sim.frame.muzzle.global_transform.is_equal_approx(gun_before):
		failures+=1
	await sample("normal-reentry")
	await ticks(3)
	await sample("normal-no-pointer")
	sim.apply_pointer(Vector2(.15,-.06))
	await ticks(18)
	await sample("normal-new-command")

func sample(tag: String,fov_override := 0.0) -> void:
	optics.place_monitor(views.head,sim)
	optics.place_full_body(views.full,sim)
	optics.place_weapon_arm(views.arm,sim)
	var rig: Skeleton3D = sim.frame.skeleton
	var head: Camera3D = views.head
	if fov_override > 0:
		head.fov = fov_override
	var points := {}
	for bone in ["UpperArm_R","ForeArm_R","Hand_R","TriggerFinger","Hand_L","Chassis","Visor","Emitter","Thigh_R","Shin_R"]:
		var at := rig.to_global(rig.get_bone_global_pose(rig.find_bone(bone)).origin)
		var local: Vector3 = sim.body.to_local(at)
		var pixel := head.unproject_position(at)/Vector2(head.get_viewport().size)
		var cabin_uv: Vector2 = deck.overlay.project(at)/deck.overlay.size
		points[bone] = {"cockpit_uv":[cabin_uv.x,cabin_uv.y] if cabin_uv.is_finite() else null,"body":[local.x,local.y,local.z],"head_uv":[pixel.x,pixel.y],"behind":head.is_position_behind(at)}
	var aim: Vector3 = -sim.frame.muzzle.global_basis.z
	var emitter: Transform3D = rig.global_transform*rig.get_bone_global_pose(sim.frame.emitter_id)
	var face_error: float = (sim.frame.muzzle.global_position - emitter*sim.frame.MUZZLE).length()
	var dot_axis := aim.dot(-emitter.basis.z.normalized())
	var tip := head.global_transform
	var mount_error := (tip.origin-sim.get_sensor_pose().origin).length()
	var primary: float = sim.frame.primary_error
	var support: float = sim.frame.support_error
	var palm: Transform3D = rig.global_transform*rig.get_bone_global_pose(sim.frame.arms[1].hand)
	var left: Transform3D = rig.global_transform*rig.get_bone_global_pose(sim.frame.arms[0].hand)
	var primary_contact: float = (palm*sim.frame.PRIMARY_PALM).distance_to(emitter*sim.frame.PRIMARY_GRIP)
	var support_contact: float = (left*sim.frame.SUPPORT_PALM).distance_to(emitter*sim.frame.SUPPORT_GRIP)
	var finger_pose := rig.get_bone_global_pose(sim.frame.finger_id)
	var finger_rest := rig.get_bone_global_rest(sim.frame.finger_id)
	var fingertip := rig.global_transform*(finger_pose*(finger_rest.basis.inverse()*Vector3(-.44,0,.24)))
	var tip_in_gun := emitter.affine_inverse()*fingertip
	# Front-most point of the angled distal cylinder's end cap against the moving switch face.
	var distal_axis := Vector3(-.10,0,.11).normalized()
	var rim := (Vector3.BACK-distal_axis*distal_axis.z).normalized()*.067
	var touch_point := rig.global_transform*(finger_pose*(finger_rest.basis.inverse()*(Vector3(-.44,0,.24)+rim)))
	var paddle_pose := rig.get_bone_global_pose(sim.frame.switch_id)
	var paddle_rest := rig.get_bone_global_rest(sim.frame.switch_id)
	var paddle_world := rig.global_transform*paddle_pose
	var paddle_local := paddle_rest.basis*(paddle_world.affine_inverse()*touch_point)
	var face_center := Vector3(.487,1.159,.5355-.055)-Vector3(.88,1.159,.195)
	var switch_error := paddle_local - face_center
	if sim.raise_weight >= .999 and (absf(switch_error.z)>.004 or absf(switch_error.x)>.07 or absf(switch_error.y)>.075):
		failures+=1
	var piston: Vector3 = sim.frame.muzzle.global_position
	var barrel_pixel := head.unproject_position(piston)/Vector2(head.get_viewport().size)
	var chassis := rig.get_bone_global_pose(sim.frame.chassis_id).basis*rig.get_bone_global_rest(sim.frame.chassis_id).basis.inverse()
	var torso := chassis.get_euler()*180.0/PI
	if primary > .015 or primary_contact > .015 or (sim.frame.support_weight>.999 and support_contact>.015) or mount_error > .0001 or face_error>.001 or dot_axis<.9999:
		failures+=1
	var turn: float = rad_to_deg(sim.frame.head_angles.x)
	var force: Vector3 = sim.thrust
	var hull: Basis = sim.body.global_basis.orthonormalized()
	var local_gun := hull.inverse()*aim
	var local_sensor: Vector3 = hull.inverse()*(-tip.basis.z)
	var angles: Vector2 = sim.pointer_angles()
	rows.append({"case":tag,"independent_gun":sim.independent_gun,"pointer_rad":[angles.x,angles.y],"head_joint_deg":[turn,rad_to_deg(sim.frame.head_angles.y)],"sensor_axis_local":[local_sensor.x,local_sensor.y,local_sensor.z],"gun_axis_local":[local_gun.x,local_gun.y,local_gun.z],"hull_forward":[-hull.z.x,-hull.z.y,-hull.z.z],"reference_forward":[-sim.flight_reference.z.x,-sim.flight_reference.z.y,-sim.flight_reference.z.z],"switch_face_offset_m":[switch_error.x,switch_error.y,switch_error.z],"muzzle_uv":[barrel_pixel.x,barrel_pixel.y],"optic_fov_deg":head.fov,"trigger_tip_local":[tip_in_gun.x,tip_in_gun.y,tip_in_gun.z],"palm_contact_m":[primary_contact,support_contact],"support_weight":sim.frame.support_weight,"chassis_deg":[torso.x,torso.y,torso.z],"recoil":sim.frame.recoil,"raise":sim.raise_weight,"grips_m":[primary,support],"head_pan_deg":turn,"shots":sim.shots,"mount_error_m":mount_error,"muzzle_error_m":face_error,"muzzle_dot":dot_axis,"thrust":[force.x,force.y,force.z],"joints":points})
	if DisplayServer.get_name()=="headless":
		return
	paused = true
	await process_frame
	await RenderingServer.frame_post_draw
	for key in views:
		views[key].get_viewport().get_texture().get_image().save_png(out.path_join(tag+"-"+key+".png"))
	root.get_texture().get_image().save_png(out.path_join(tag+"-cabin.png"))
	paused = false
