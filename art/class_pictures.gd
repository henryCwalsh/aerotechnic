extends SceneTree
## Takes the pictures on the class cards from the real models. Needs a window:
##   godot --path . -s art/class_pictures.gd

const SIZE: Vector2i = Vector2i(560, 280)
## Model, how far it is turned and then rolled in degrees, the file name, and
## where in the scene the weapon is if it is only a part.
const SHOTS: Array[Array] = [
	["res://models/rifle.tscn", 90.0, 0.0, "rifle"],
	["res://models/katana.tscn", 90.0, -90.0, "katana"],
	["res://player/player.tscn", -90.0, 0.0, "junkrat", ^"PlayerView/Camera3D/WeaponView/Shotgun"],
]


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://ui/class_pictures")
	for shot: Array in SHOTS:
		var view := SubViewport.new()
		view.size = SIZE
		view.own_world_3d = true
		view.transparent_bg = true
		view.msaa_3d = Viewport.MSAA_8X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var model := (load(shot[0]) as PackedScene).instantiate() as Node3D
		if shot.size() > 4:
			var scene := model
			model = scene.get_node(shot[4])
			model.get_parent().remove_child(model)
			model.owner = null
			model.show()
			scene.free()
		model.basis = Basis(Vector3.BACK, deg_to_rad(shot[2])) * Basis(Vector3.UP, deg_to_rad(shot[1])) * model.basis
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
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = maxf(box.size.x * 0.56, box.size.y * 1.35)
		camera.position = box.get_center() + Vector3(0, 0, 3)
		camera.environment = _environment()
		view.add_child(camera)
		camera.current = true
		for angle: Vector3 in [Vector3(-40, 30, 0), Vector3(-10, -50, 0)]:
			var light := DirectionalLight3D.new()
			light.rotation_degrees = angle
			light.light_energy = 0.8
			view.add_child(light)
		for i: int in 10:
			await process_frame
		view.get_texture().get_image().save_png("res://ui/class_pictures/%s.png" % shot[3])
		print(shot[3], " ", box.size)
		view.queue_free()
	quit()


func _environment() -> Environment:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0, 0, 0, 0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return environment
