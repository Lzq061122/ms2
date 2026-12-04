extends Node

const InstrumentScreen = preload("res://routes/D/instrument.gd")
const PANEL := Vector2(1280,1024)
const SURFACE := Vector2(2.5,2.0)
var display: SubViewport
var instrument
var flat: TextureRect
var bench: Node3D
var screen: MeshInstance3D
var camera: Camera3D
var is_3d := false
var runner
var cursor := Vector2(-1,-1)

func _ready():
	display = SubViewport.new()
	display.size = Vector2i(PANEL)
	display.disable_3d = true
	display.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(display)
	instrument = InstrumentScreen.new()
	instrument.size = PANEL
	display.add_child(instrument)
	flat = TextureRect.new()
	flat.texture = display.get_texture()
	flat.size = PANEL
	flat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flat)
	make_bench()
	if "--bench" in OS.get_cmdline_user_args():
		switch_bench()
	for flag in OS.get_cmdline_user_args():
		if flag.begins_with("--observe="):
			runner = preload("res://routes/D/observe.gd").new()
			runner.destination = flag.trim_prefix("--observe=")
			runner.lab = self
			add_child(runner)

func box(parent:Node3D, position_:Vector3, dimensions:Vector3, color:Color, metallic:float):
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color
	mat.metallic=metallic
	mat.roughness=0.42
	var part := MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=mat
	parent.add_child(part)
	part.position=position_
	return part

func make_bench():
	bench=Node3D.new()
	add_child(bench)
	bench.visible=false
	camera=Camera3D.new()
	bench.add_child(camera)
	camera.position=Vector3(0.38,0.16,3.03)
	camera.look_at(Vector3.ZERO)
	camera.fov=46
	var frame:=Node3D.new()
	bench.add_child(frame)
	frame.rotation_degrees=Vector3(-3,-11,0)
	box(frame,Vector3(0,0,-0.11),Vector3(2.72,2.23,.18),Color("#343540"),.55)
	box(frame,Vector3(0,0,-0.04),Vector3(2.57,2.07,.075),Color("#131724"),.18)
	for x in [-1.303,1.303]:
		for y in [-1.048,1.048]:
			var stud:=CylinderMesh.new()
			stud.top_radius=.021
			stud.bottom_radius=.021
			stud.height=.012
			stud.radial_segments=8
			var pin:=MeshInstance3D.new()
			pin.mesh=stud
			frame.add_child(pin)
			pin.position=Vector3(x,y,0)
			pin.rotation.x=PI/2
	var quad:=QuadMesh.new()
	quad.size=SURFACE
	screen=MeshInstance3D.new()
	screen.mesh=quad
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=display.get_texture()
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	screen.material_override=mat
	frame.add_child(screen)
	var lamp:=DirectionalLight3D.new()
	bench.add_child(lamp)
	lamp.rotation_degrees=Vector3(-30,-30,0)
	lamp.light_energy=1.5
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#12151e")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#c3c1d6")
	env.ambient_light_energy=.6
	camera.environment=env

func switch_bench():
	is_3d=not is_3d
	bench.visible=is_3d
	flat.visible=not is_3d
	camera.current=is_3d

func surface_point(position_:Vector2) -> Vector2:
	if not is_3d: return position_
	var origin:=screen.to_local(camera.project_ray_origin(position_))
	var direction:=screen.global_transform.basis.inverse()*camera.project_ray_normal(position_)
	if absf(direction.z)<.0001: return Vector2(-1,-1)
	var distance:float=-origin.z/direction.z
	if distance<0: return Vector2(-1,-1)
	var hit:=origin+direction*distance
	return (Vector2(hit.x,-hit.y)/SURFACE+Vector2(.5,.5))*PANEL

func _input(event):
	if not instrument: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F3: switch_bench()
		else: instrument.key(event.keycode)
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		cursor=surface_point(event.position)
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			instrument.press(cursor)

