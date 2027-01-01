extends SceneTree
## Pictures of the first-person arms, to look at while working on them. Hidden:
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 55 -Arguments "-s tests/arm_pictures.gd -- C:/out rifle katana:right body"
## Each word is a thing to hold or do, see _go. ":right" or ":left" zooms in on
## that hand, and "@brutal" as the first word uses another map.
## "studio:<pose>" shows one hand by itself from all sides.

const SIZE: Vector2i = Vector2i(1920, 1080)
const KITS: Dictionary[String, int] = {"rifle": 0, "katana": 1, "swing": 1, "stab": 1, "sniper": 4, "bolt": 4,
	"shotgun": 5, "pump": 5, "pen": 6, "butterfly": 6, "reload": 0, "core": 0, "climb": 0, "smoke": 0, "aim": 0}

var _player: Player
var _out: String


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.size = SIZE
	_go.call_deferred()


func _go() -> void:
	var words := OS.get_cmdline_user_args()
	_out = words[0]
	words = words.slice(1)
	var map := "thornwick"
	if words[0].begins_with("@"):
		map = words[0].substr(1)
		words = words.slice(1)
	Engine.max_fps = 60
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = SIZE
	var net := root.get_node(^"Net")
	net.announce = false
	net.started = true
	if Array(words).all(func(word: String) -> bool: return word.begins_with("studio")):
		await _studio(words)
		quit()
		return
	change_scene_to_file("res://world/%s.tscn" % map)
	for i: int in 20:
		await process_frame
	for layer: Node in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	_player = current_scene.get_node(^"TestRig/Player")
	current_scene.get_node(^"TestRig").set_physics_process(false)  # It takes the knife or pen from the settings.
	_player.set_physics_process(false)
	for word: String in words:
		var parts := word.split(":")
		if parts[0].begins_with("studio"):
			continue
		if parts[0] == "body":
			await _body(parts[1] if parts.size() > 1 else "rifle")
			continue
		await _hold(parts[0])
		await _take(parts[0])
		for side: String in parts.slice(1):
			await _zoom(parts[0], side)
		_player.process_mode = Node.PROCESS_MODE_INHERIT
	quit()


func _tick(buttons: int = 0, yaw: float = 0.35, pitch: float = -0.08) -> void:
	var command := InputCommand.new()
	command.tick = _player.current_tick
	command.buttons = buttons
	command.yaw = yaw
	command.pitch = pitch
	_player.input.yaw = yaw
	_player.input.pitch = pitch
	_player.simulate_tick(command)


## Holds a weapon, and goes to the middle of what it is being used for.
func _hold(what: String) -> void:
	var build := AvatarBuild.new()
	var kits: Array[int] = [KITS[what], 1 if KITS[what] != 1 else 0]
	build.kits = kits
	build.butterfly = what == "butterfly"
	_player.use_build(build)
	_tick(InputCommand.Action.CLASS_KATANA)
	_tick()
	_tick(InputCommand.Action.CLASS_RIFLE)
	for i: int in 70:
		_tick()
		await process_frame
	_player.build.butterfly = what == "butterfly"
	for i: int in 20:
		await process_frame
	var data := _player.weapons.data
	data.carry_ticks = 0
	_player.abilities.data.smoke_ticks = 0
	if what in ["swing", "stab"]:
		_tick(InputCommand.Action.FIRE if what == "swing" else InputCommand.Action.GRAPPLE)
		for i: int in 8:
			_tick()
			await process_frame
	elif what in ["reload", "pump"]:
		data.ammo = 1
		_tick(InputCommand.Action.RELOAD)
		var total := data.reload_ticks
		while data.reload_ticks > total * 0.56:
			_tick()
			await process_frame
	elif what == "bolt":
		_tick(InputCommand.Action.FIRE)
		for i: int in 28:
			_tick()
			await process_frame
	elif what == "smoke":
		_player.abilities.data.smoke_ticks = 1
		for i: int in 34:
			await process_frame
			_player.abilities.data.smoke_ticks = mini(30, i * 2 + 2)
	elif what == "aim":
		for i: int in 40:
			_tick(InputCommand.Action.BLOCK)
			await process_frame
	elif what == "core":
		for i: int in 40:
			data.carry_ticks = i + 1
			await process_frame
	elif what == "climb":
		var move := _player.motor.data
		var state := move.state
		move.state = MovementMotor.StateId.MANTLE
		move.mantle_tick = 2
		move.mantle_total_ticks = 40
		var way := Basis(Vector3.UP, 0.35)
		move.mantle_to = _player.global_position + way * Vector3(0.0, 0.95, -0.55)
		for i: int in 30:
			await process_frame
		move.state = state


func _take(title: String) -> void:
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])


## The same eye, looking straight at one hand through a longer lens.
func _zoom(title: String, side: String) -> void:
	var eye := _player.get_node(^"PlayerView/Camera3D") as Camera3D
	var rig := eye.get_node("Arms/Model/%sRig/Skeleton3D" % side.capitalize()) as Node3D
	var camera := eye.duplicate(0) as Camera3D
	for child: Node in camera.get_children():
		child.free()
	current_scene.add_child(camera)
	camera.global_transform = eye.global_transform
	camera.fov = 24.0
	camera.look_at(rig.global_transform * Vector3(0, 0, -0.06), eye.global_basis.y)
	camera.make_current()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, title, side])
	eye.make_current()
	camera.free()


## Another player, seen from outside.
func _body(what: String) -> void:
	await _hold(what)
	var other := (load("res://world/shooting_dummy.tscn") as PackedScene).instantiate() as Node3D
	other.process_mode = Node.PROCESS_MODE_INHERIT
	current_scene.add_child(other)
	var way := Basis(Vector3.UP, 0.35)
	other.global_position = _player.global_position + way * Vector3(0.0, 0.0, -1.1)
	other.rotation.y = 0.35 + PI * 0.8
	var eye := _player.get_node(^"PlayerView/Camera3D") as Camera3D
	eye.cull_mask &= ~2  # Not the own arms and weapon.
	for i: int in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/body.png" % _out)
	other.free()
	eye.cull_mask |= 2


## Each word is studio:<pose>:<side>. Six ways to look at that hand on one picture.
func _studio(words: PackedStringArray) -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.32, 0.33, 0.35)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	world.environment.ambient_light_energy = 0.9
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	scene.add_child(world)
	for light: Array in [[Vector3(-45, -40, 0), Color(1.0, 0.95, 0.88), 3.2], [Vector3(-10, 130, 0), Color(0.75, 0.84, 1.0), 1.6],
			[Vector3(60, 20, 0), Color(1.0, 0.95, 0.9), 1.8]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_color = light[1]
		sun.light_energy = light[2]
		sun.shadow_enabled = light[2] > 3.0
		sun.directional_shadow_max_distance = 3.0
		scene.add_child(sun)
	var arms := (load("res://models/arms.tscn") as PackedScene).instantiate() as Node3D
	scene.add_child(arms)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.near = 0.01
	camera.make_current()
	root.msaa_3d = Viewport.MSAA_4X
	for word: String in words:
		var parts := word.split(":")
		var side := parts[2] if parts.size() > 2 else "right"
		var rig := arms.get_node("%sRig/Skeleton3D" % side.capitalize()) as Skeleton3D
		for other: String in ["Left", "Right"]:
			(arms.get_node(other + "Rig") as Node3D).visible = other == side.capitalize()
		var mesh := rig.get_child(0) as MeshInstance3D  # After it comes the cheap copy for others.
		for i: int in mesh.get_surface_override_material_count():
			(mesh.get_surface_override_material(i) as ShaderMaterial).set_shader_parameter(&"z_clip", 1.0)
		var pose := ArmPose.new()
		if parts[1] == "open":
			pose = load("res://models/arm_poses/cast_right.tres") as ArmPose
		elif parts[1] != "rest":
			pose = load("res://models/arm_poses/%s_%s.tres" % [parts[1], side]) as ArmPose
		ArmView.close_hand(rig, pose, StringName(parts[1]))
		var views := {"back": Vector3(0, 1, 0.12), "palm": Vector3(0, -1, 0.12), "thumb": Vector3(-1, 0.25, 0.0),
			"little": Vector3(1, 0.25, 0.0), "front": Vector3(-0.2, 0.45, -1), "eye": Vector3(-0.25, 0.9, 0.8)}
		var sheet := Image.create_empty(1920, 960, false, Image.FORMAT_RGB8)
		var number := 0
		var close := parts.size() > 3
		for view: String in views:
			var at: Vector3 = views[view] * Vector3(-1.0 if side == "left" else 1.0, 1, 1)
			var middle := Vector3(0, 0, -0.07 if close else -0.03)
			camera.fov = 22.0 if close else 32.0
			camera.look_at_from_position(middle + at.normalized() * 0.55, middle, Vector3.FORWARD if absf(at.y) > 0.8 and absf(at.z) < 0.5 else Vector3.UP)
			for i: int in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			if close:
				picture.save_png("%s/studio_%s_%s_%s.png" % [_out, parts[1], side, view])
			picture = picture.get_region(Rect2i(240, 0, 1440, 1080))
			picture.resize(640, 480, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(0, 0, 640, 480), Vector2i(number % 3 * 640, number / 3 * 480))
			number += 1
			sheet.save_png("%s/studio_%s_%s.png" % [_out, parts[1], side])
