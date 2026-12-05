extends Control

var fixture: Dictionary
var artwork: Dictionary
var sheets: Array[Texture2D] = []
var pixels: Array[Image] = []
var parts: Dictionary = {}
var letter := "A"
var page := "overview"
var selected := ""
var sprites := Node2D.new()
var note: Label
var motion: Tween
var capture_dir := ""
var serial := 0
var recording := false
var frames: Array = []
var next_frame := 0
var start := 0
var selection_history: Array = []

func _ready():
	fixture = JSON.parse_string(FileAccess.get_file_as_string("res://fixture.json")).states
	artwork = JSON.parse_string(FileAccess.get_file_as_string("res://layers.json"))
	for i in artwork.pages:
		var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://sheet-%d.png" % i))
		pixels.append(sheet)
		sheets.append(ImageTexture.create_from_image(sheet))
	var paper := ColorRect.new()
	paper.color = Color(artwork.background)
	paper.size = Vector2(1280,1024)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	add_child(sprites)
	note = Label.new()
	note.position = Vector2(475,745)
	note.size = Vector2(515,37)
	note.add_theme_font_size_override("font_size",20)
	note.add_theme_color_override("font_color",Color("#202c39"))
	var bg := StyleBoxFlat.new()
	bg.bg_color = paper.color
	note.add_theme_stylebox_override("normal",bg)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(note)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture_dir = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(capture_dir)
		if arg == "--record": recording = true
	start = Time.get_ticks_msec()
	if recording and not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir.path_join("frames"))
		RenderingServer.frame_post_draw.connect(record_frame)
	redraw_plate()

func reading(field: String):
	if field == "case": return letter
	var value = fixture[letter]
	for key in field.split("."): value = value[key]
	return str(int(value)) if typeof(value)==TYPE_FLOAT else str(value)

func redraw_plate():
	if motion: motion.kill()
	for child in sprites.get_children():
		sprites.remove_child(child)
		child.queue_free()
	parts.clear()
	for item in artwork.views[page]:
		var tile = item.get("tile")
		if item.has("field"):
			tile = item.variants.get(reading(item.field))
		if tile == null: continue
		var box: Array = artwork.regions[tile[0]]
		var sprite := Sprite2D.new()
		sprite.texture = sheets[int(box[0])]
		sprite.region_enabled = true
		sprite.region_rect = Rect2(box[1],box[2],box[3],box[4])
		sprite.region_filter_clip_enabled = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.centered = false
		sprite.position = Vector2(tile[1],tile[2])
		sprite.set_meta("sheet",int(box[0]))
		parts[item.name] = sprite
		sprites.add_child(sprite)
	note.visible = not selected.is_empty()
	if selected.begins_with("fin"):
		var index := int(selected.substr(3))
		var status: String = fixture[letter].parts[selected].effect
		note.text = "Remote %02d   /   %s" % [index,status]
	elif selected != "":
		var names = {"r_sho_pitch_link":"Shoulder pitch","r_sho_roll_link":"Shoulder roll","r_el_link":"Elbow link"}
		note.text = "%s   /   individual condition unmeasured" % names.get(selected,"Right arm")

func set_condition(key: String):
	letter = key
	if key == "D":
		page = "overview"
		selected = ""
	redraw_plate()

func show_page(key: String, part: String=""):
	page = key
	selected = part
	redraw_plate()
	if key == "detail":
		# Expose the labelled link sequence in the same order as the drawing, then restore the complete chain.
		motion = create_tween()
		var links = ["detail-r_sho_pitch_link","detail-r_sho_roll_link","detail-r_el_link"]
		for i in links.size():
			var sprite: Sprite2D = parts[links[i]]
			var label: Sprite2D = parts["label-A"+str(i+1)]
			sprite.modulate.a = 0.2
			label.modulate.a = 0.15
			motion.tween_property(sprite,"modulate:a",1.0,0.16)
			motion.parallel().tween_property(label,"modulate:a",1.0,0.16)

func hit(name_: String, pt: Vector2) -> bool:
	if not parts.has(name_): return false
	var sprite: Sprite2D = parts[name_]
	var local := (pt-sprite.position).floor()
	if not Rect2(Vector2.ZERO,sprite.region_rect.size).has_point(local): return false
	var pixel := Vector2i(sprite.region_rect.position+local)
	return pixels[sprite.get_meta("sheet")].get_pixelv(pixel).a > 0.45

func pick(point: Vector2):
	if point.y < 66 and point.x>851:
		show_page("overview" if point.x<967 else "structure" if point.x<1084 else "detail")
	elif Rect2(1019,295,213,419).has_point(point):
		var n := clampi(floori((point.y-295)/69)+1,1,6)
		selected = "fin"+str(n)
		redraw_plate()
	elif point.y>963 and point.x>920:
		set_condition("ABCD"[("ABCD".find(letter)+1)%4])
	else:
		for key in ["r_el_link","r_sho_roll_link","r_sho_pitch_link"]:
			if hit("locator-"+key,point) or hit("detail-"+key,point):
				show_page("detail",key)
				break
	selection_history.append([Time.get_ticks_msec()-start,letter,page,selected,point.x,point.y])

func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		pick(event.position)
		accept_event()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1,KEY_2,KEY_3,KEY_4: set_condition("ABCD"[event.keycode-KEY_1])
			KEY_F: show_page("overview" if page=="structure" else "structure")
			KEY_ESCAPE: show_page("overview")
			KEY_F12: snapshot()

func snapshot():
	if capture_dir.is_empty():return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var num := "%02d-%s-%s" % [serial,letter,page]
	image.save_png(capture_dir.path_join(num+".png"))
	var f := FileAccess.open(capture_dir.path_join(num+".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"case":letter,"fixture":fixture[letter],"page":page,"selected":selected,"pixels":[image.get_width(),image.get_height()],"layers":parts.size(),"mouse":selection_history,"engine":Engine.get_version_info().string}, "  "))
	serial += 1

func record_frame():
	var now := Time.get_ticks_msec()
	if now < next_frame:return
	next_frame = now+37
	var image := get_viewport().get_texture().get_image()
	if image.get_width()>720:image.resize(720,576,Image.INTERPOLATE_LANCZOS)
	var name_ := "f%05d.jpg" % frames.size()
	image.save_jpg(capture_dir.path_join("frames").path_join(name_),0.92)
	frames.append([now-start,name_])

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and recording and not capture_dir.is_empty():
		var f:=FileAccess.open(capture_dir.path_join("frame-times.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify(frames))
