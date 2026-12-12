extends SceneTree

func _initialize():
	for name in ["Cruiser","Escort","model"]:
		var model=load("res://private_rx93/"+name+".glb").instantiate()
		root.add_child(model)
		var extent=AABB()
		for part in model.find_children("*","MeshInstance3D",true,false):
			extent=extent.merge(_world(part)*part.get_aabb())
		print(name, " ", extent)
		if name=="Escort" and (absf(extent.size.y-20.)>.05 or not model.find_child("BeamPort",true,false)):
			quit(1)
			return
		if name=="Cruiser" and (absf(extent.size.z-160.)>.5 or model.find_children("Turret*","Node3D",true,false).size()!=4):
			quit(1)
			return
		for tag in ["Turret0","Port00","Chest","BeamPort","Buckler","NozzleL"]:
			var part=model.find_child(tag,true,false)
			if part:print(tag," ",_world(part).origin)
		if name=="model":
			var sk=model.find_children("*","Skeleton3D",true,false)[0]
			for i in sk.get_bone_count():
				var n=sk.get_bone_name(i)
				if n in ["左FF１銃口","(納)サーベル"] or n in ["UpperArm_R","Hand_R","シールド"]:print(n," ",sk.get_bone_global_rest(i))
		model.free()
	quit()

func _world(part):
	var t=part.transform
	while part.get_parent() is Node3D:
		part=part.get_parent()
		t=part.transform*t
	return t
