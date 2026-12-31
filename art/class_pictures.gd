extends SceneTree
## Takes the pictures on the class cards from the real models. Needs a window:
##   godot --path . -s art/class_pictures.gd
## or with names for only some of them: -- avatar

const SIZE: Vector2i = Vector2i(560, 280)
## Model, how far it is turned and then rolled in degrees, and the file name.
const SHOTS: Array[Array] = [
	["res://models/rifle.tscn", 90.0, 0.0, "rifle"],
	["res://models/katana.tscn", 90.0, -90.0, "katana"],
	["res://models/shotgun.tscn", 90.0, 0.0, "junkrat"],
	["res://models/sniper.tscn", 90.0, 0.0, "falcon"],
]
## For the Avatar, fanned out like a hand of cards: model, turned, rolled, and
## how far the whole of it leans.
const FAN: Array[Array] = [
	["res://models/katana.tscn", 90.0, -90.0, 136.0],
	["res://models/sniper.tscn", 90.0, 0.0, -28.0],
	["res://models/shotgun.tscn", 90.0, 0.0, -8.0],
	["res://models/rifle.tscn", 90.0, 0.0, 14.0],
]


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://ui/class_pictures")
	var wanted := OS.get_cmdline_user_args()
	for shot: Array in SHOTS:
		if not wanted.is_empty() and not wanted.has(shot[3]):
			continue
		var view := _new_view()
		var model := _new_model(shot[0], shot[1], shot[2])
		view.add_child(model)
		var box := AABB()
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var bounds := part.global_transform * part.get_aabb()
			box = bounds if box.size == Vector3.ZERO else box.merge(bounds)
		# Long thin weapons fit better on a slant.
		var pivot := Node3D.new()
		view.add_child(pivot)
		pivot.position = box.get_center()
		model.reparent(pivot)
		pivot.rotation_degrees = Vector3(0, 0, 14)
		_light(view, box.get_center(), maxf(box.size.x * 0.56, box.size.y * 1.35))
		await _save(view, shot[3])
		print(shot[3], " ", box.size)
	if wanted.is_empty() or wanted.has("avatar"):
		await _take_fan()
	quit()


func _take_fan() -> void:
	var view := _new_view()
	for i: int in FAN.size():
		var model := _new_model(FAN[i][0], FAN[i][1], FAN[i][2])
		var arm := Node3D.new()
		view.add_child(arm)
		arm.add_child(model)
		var box := AABB()
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var bounds := part.global_transform * part.get_aabb()
			box = bounds if box.size == Vector3.ZERO else box.merge(bounds)
		# All held near the back end, and each in front of the one before.
		var held := 0.0 if FAN[i][3] > 90.0 else box.size.x  # The katana's handle is on the left.
		model.position -= box.position + Vector3(held, box.size.y * 0.5, box.size.z * 0.5)
		arm.rotation_degrees.z = FAN[i][3]
		arm.position = Vector3(0.42, -0.22, 0.25 * i)
	_light(view, Vector3(0.0, 0.0, 0.0), 1.1)
	await _save(view, "avatar")


func _new_view() -> SubViewport:
	var view := SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	return view


func _new_model(path: String, turned: float, rolled: float) -> Node3D:
	var model := (load(path) as PackedScene).instantiate() as Node3D
	for empty: NodePath in [^"Shell", ^"Case"]:  # The empty one that flies out.
		if model.has_node(empty):
			model.get_node(empty).free()
	Loadouts.fit(model, WeaponHolder.Kit.SNIPER_SHOTGUN)  # The one Junkrat starts with.
	model.basis = Basis(Vector3.BACK, deg_to_rad(rolled)) * Basis(Vector3.UP, deg_to_rad(turned)) * model.basis
	return model


func _light(view: SubViewport, middle: Vector3, height: float) -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = height
	camera.position = middle + Vector3(0, 0, 3)
	camera.environment = _environment()
	view.add_child(camera)
	camera.current = true
	for angle: Vector3 in [Vector3(-40, 30, 0), Vector3(-10, -50, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 0.8
		view.add_child(light)


func _save(view: SubViewport, title: String) -> void:
	for i: int in 10:
		await process_frame
	view.get_texture().get_image().save_png("res://ui/class_pictures/%s.png" % title)
	view.queue_free()


func _environment() -> Environment:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0, 0, 0, 0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return environment
