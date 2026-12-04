extends Node
## Replays native input events through the window. Every check runs on the same
## interactive scene opened by the launcher, including the perspective ray map.
var destination:String
var lab
var elapsed=0.0
var step=0
var results={}
var checks=[]
var samples=[]
var last_usec=0
var started=0
var sampling=false
var path3d=Vector2.ZERO
var clips=["boot","ready","B","arm","frame","tactical","C","C-airframe","C-fin04","fin","D","bench","mapped","auto","auto-B","stress"]
var moments=[.55,2.7,3.65,4.6,5.55,6.6,7.6,8.5,9.35,10.2,11.2,12.2,13.25,14.25,19.7,20.6]
var pending=false

func _ready():
	started=Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(destination)

func click(pos):
	var e:=InputEventMouseButton.new()
	e.position=pos
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	lab.get_viewport().push_input(e,true)
	e.pressed=false
	lab.get_viewport().push_input(e,true)

func key(code):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	lab.get_viewport().push_input(e,true)
	e.pressed=false
	lab.get_viewport().push_input(e,true)

func point_on_screen(pos):
	var local_point=Vector3((pos.x/1280.-.5)*2.5,(.5-pos.y/1024.)*2.,0)
	return lab.camera.unproject_position(lab.screen.to_global(local_point))

func expect(name,ok):
	checks.append({"check":name,"pass":bool(ok)})

func _process(dt):
	if pending: return
	elapsed+=dt
	var now=Time.get_ticks_usec()
	if last_usec>0 and elapsed>3 and elapsed<17: samples.append((now-last_usec)/1000.)
	last_usec=now
	if step>=moments.size() or elapsed<moments[step]: return
	pending=true
	var p=lab.instrument
	var label=clips[step]
	var event_tick=Time.get_ticks_usec()
	match label:
		"ready": expect("normal self-test completes",p.boot_time>=p.BOOT and p.state=="A")
		"B": click(Vector2(263,982)); expect("B limited output and 62 percent",p.state=="B" and int(p.part("r_arm").value)==62 and p.part("r_arm").status=="limited")
		"arm": click(Vector2(163,640)); expect("right-arm inspection",p.selected=="r_arm")
		"frame":
			check_removed_armor()
			expect("structure layer",p.view=="frame")
		"tactical": click(Vector2(1095,37)); expect("forward page switch",p.tactical)
		"C":
			click(Vector2(312,983))
			var n=0
			for v in p.data().get("parts",{}).values():
				if v.status!="ok": n+=1
			expect("C arm fail plus independent fault",p.state=="C" and p.part("r_arm").status=="failed" and n>=2)
		"C-airframe":
			click(Vector2(960,38))
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			click(Vector2(279,790))
			expect("C overview has right arm and 4th remote fault",not p.tactical and p.view=="front" and p.part("fin4").status=="failed" and p.part("fin3").status=="ok")
		"C-fin04":
			click(Vector2(981,891))
			expect("C fin 04 individual failure",p.selected=="fin4" and p.part(p.selected).status=="failed")
		"fin":
			click(Vector2(1122,38))
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			click(Vector2(940,584))
			expect("individual unit from tactical table",p.selected=="fin5")
		"D":
			click(Vector2(366,982));click(Vector2(923,37))
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			click(Vector2(280,789))
			var n=0
			for v in p.data().get("parts",{}).values():
				if v.status!="ok": n+=1
			expect("D clears all warnings and STATUS returns",p.state=="D" and n==0 and not p.tactical and p.view=="front")
		"bench": key(KEY_F3);expect("perspective screen",lab.is_3d)
		"mapped":
			path3d=point_on_screen(Vector2(263,982))
			click(path3d)
			click(point_on_screen(Vector2(162,665)))
			expect("perspective left selection",p.selected=="l_arm")
			var region=p.region_bounds.get("r_arm",Rect2())
			var pick=p.fit_rect(p.pictures.front,p.BODY)
			var mapped=false
			for yy in range(int(region.position.y),int(region.end.y),7):
				for xx in range(int(region.position.x),int(region.end.x),7):
					var px=p.id_image.get_pixel(xx,yy)
					if px.a<.99 or p.rgb("r_arm").distance_to(Vector3(px.r,px.g,px.b))>.01: continue
					click(point_on_screen(pick.position+(Vector2(xx+.5,yy+.5)/p.pictures.front.get_size())*pick.size))
					mapped=p.selected=="r_arm"
					if mapped: break
				if mapped: break
			expect("perspective B plus silhouette right-arm pick",p.state=="B" and mapped)
			expect("UV round-trip under one native pixel",lab.surface_point(path3d).distance_to(Vector2(263,982))<1.)
		"auto":
			key(KEY_F3);click(Vector2(214,982));click(Vector2(459,982))
			expect("automatic advance enabled",p.automatic and p.state=="A")
		"auto-B": expect("automatic fixture changes",p.state=="B")
		"stress":
			check_regions()
			for id in p.PART_NAMES:
				expect("operative selection "+id,select_by_index(id))
			click(Vector2(1163,980));expect("self test restart",p.boot_time<.1)
			click(Vector2(640,500));expect("boot interrupt",p.boot_time>=p.BOOT)
			click(Vector2(265,981));click(Vector2(162,638))
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var presented_ms=(Time.get_ticks_usec()-event_tick)/1000.
	if DisplayServer.get_name()!="headless":
		var img=lab.get_viewport().get_texture().get_image()
		img.save_png(destination.path_join(label+".png"))
	results[label]={"input_to_two_composited_frames_ms":presented_ms,"state":p.state,"part":p.selected,"layer":p.view,"tactical":p.tactical,"bench":lab.is_3d,"elapsed":elapsed}
	step+=1
	if step==moments.size():
		var sorted=samples.duplicate()
		sorted.sort()
		var mean=0.
		for s in samples: mean+=s
		mean/=maxi(1,samples.size())
		results["checks"]=checks
		results["perspective_pixel"]=[path3d.x,path3d.y]
		results["timing"]={"window":str(lab.get_viewport().size),"frames":samples.size(),"observed_fps":1000./maxf(.001,mean),"p95_frame_ms":sorted[int(sorted.size()*.95)] if sorted.size()>0 else -1,"renderer":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),"engine":Engine.get_version_info().string,"run_ms":(Time.get_ticks_usec()-started)/1000}
		var out=FileAccess.open(destination.path_join("observations.json"),FileAccess.WRITE)
		out.store_string(JSON.stringify(results,"  "))
		out.close()
		for check in checks:
			if not check.pass:
				print("FAIL ",check.check)
				get_tree().quit(1)
				return
		print("Native verification passed: ",checks.size()," checks.")
		get_tree().quit()
	pending=false

func check_removed_armor():
	var p=lab.instrument
	var removed=Vector2(158.5,379.5)
	var valid=false
	if p.frame_image:
		var armor=p.id_image.get_pixelv(Vector2i(removed))
		valid=armor.a>.98 and p.rgb("r_arm").distance_to(Vector3(armor.r,armor.g,armor.b))<.01 and p.frame_image.get_pixelv(Vector2i(removed)).a<.02
	expect("registered arm pixel becomes empty after removing armor",valid)
	if not valid: return
	var bounds=p.fit_rect(p.pictures.front,p.BODY)
	var pos=bounds.position+removed/p.pictures.front.get_size()*bounds.size
	click(Vector2(162,665))
	click(pos)
	expect("exterior pixel picks right arm in armor view",p.selected=="r_arm")
	click(Vector2(428,790))
	click(Vector2(162,665))
	click(pos)
	expect("same pixel cannot select removed armor in frame view",p.selected=="l_arm")
	results["removed_armor_probe"]={"source_pixel":[removed.x,removed.y],"panel_pixel":[pos.x,pos.y]}
	click(Vector2(162,639))

func check_regions():
	var p=lab.instrument
	if not p.id_image: expect("front part map available",false);return
	var r=p.fit_rect(p.pictures.front,p.BODY)
	var seen={}
	for y in range(2,p.id_image.get_height(),4):
		for x in range(2,p.id_image.get_width(),4):
			var c=p.id_image.get_pixel(x,y)
			if c.a<.99: continue
			for id in p.regions:
				if seen.has(id) or p.rgb(id).distance_to(Vector3(c.r,c.g,c.b))>.012: continue
				var point=r.position+(Vector2(x,y)+Vector2(.5,.5))/Vector2(p.id_image.get_size())*r.size
				click(point)
				if p.selected==id: seen[id]=true
	for id in p.regions: expect("front silhouette pick "+id,seen.has(id))
	results["mapped_regions"]=seen.keys()

func select_by_index(id):
	var p=lab.instrument
	var options=["head","torso","pelvis","pack","r_arm","l_arm","r_leg","l_leg"]
	var index=options.find(id)
	if index>=0:
		click(Vector2(45+floori(index/4.)*97,640+(index%4)*30))
	elif id.begins_with("fin"):
		click(Vector2(690+(int(id.trim_prefix("fin"))-1)*97,895))
	else:
		index=["rifle","launcher","shield"].find(id)
		click(Vector2(80+index*208,895))
	return p.selected==id
