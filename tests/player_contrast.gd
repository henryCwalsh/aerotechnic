extends SceneTree
## Measures how well players stand out in the darkest places of Neon Ward, in every
## colour they can have: the distance in colour between a player and what is behind
## them. Hidden, with "rain" for the wet one:
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 95 -Arguments "-s tests/player_contrast.gd -- rain"
## "air" measures at 10, 30 and 60 m with and without fog in the air, glow and the
## lower qualities instead: nobody may see more of others because of a setting.
## "beams" measures right behind shafts of light and haze, with and without them.
## A path of a folder saves pictures of the players too.
##
## Distances are in OKLab times 100. About 2 is the least that one can see at all.
## "own": each dot of the player against the same dot without them, on average.
## "ring": the average colour of the player against the one of what is around them.

const SIZE: Vector2i = Vector2i(1920, 1080)
## Where the player stands, and the eye that looks at them: the spots that get the
## least light and can be seen from 10, 30 and 60 metres.
const DARK: Array[Array] = [
	[Vector3(-9, 0, -37), Vector3(-9, 1.65, -27)], [Vector3(21, 0, 23), Vector3(22.31, 1.65, 32.91)],
	[Vector3(-28, 4.35, 20), Vector3(-25.41, 5.65, 29.66)], [Vector3(8, 0, 35), Vector3(9.31, 1.65, 44.91)],
	[Vector3(29, 0, -7), Vector3(29, 1.65, 3)], [Vector3(6, 0, 16), Vector3(6, 1.65, -14)],
	[Vector3(-25, 0, -20), Vector3(-17.24, 1.65, 8.98)], [Vector3(29, 0, 52), Vector3(-0.74, 1.65, 48.08)],
	[Vector3(-18, 0, 44), Vector3(-18, 1.65, -16)], [Vector3(11, 0, -48), Vector3(3.17, 1.65, 11.49)]]
## In the air in front of lit signs and the haze around them.
const BRIGHT: Array[Array] = [
	[Vector3(-27.6, 5.7, 38.75), Vector3(-18, 1.65, 44)], [Vector3(-28, 5.5, 47.35), Vector3(-18, 1.65, 45)],
	[Vector3(28, 5.7, 40.85), Vector3(20, 1.65, 30)], [Vector3(10.5, 7.2, 27.05), Vector3(0, 5.7, 24)]]
const NAMES: Array[String] = ["red", "blue", "green", "yellow", "purple", "teal", "pink", "grey", "team red", "team blue"]
## The least that a player may differ from what is behind them, in any dark spot.
const LEAST: float = 12.0
## The most of that which shafts of light and haze may take.
const MOST_LOST: float = 1.0

var _net: Node
var _camera: Camera3D = Camera3D.new()
var _player: Player
var _label: Label3D
var _looks: WorldEnvironment


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = SIZE
	_go.call_deferred()


func _go() -> void:
	var words := OS.get_cmdline_user_args()
	var folder := ""
	for word: String in words:
		folder = word if "/" in word else folder
	Engine.max_fps = 120
	_net = root.get_node(^"Net")
	_net.set(&"announce", false)
	_net.set(&"started", true)
	_net.set(&"weather", 1 if words.has("rain") else 0)
	GameSettings.choose(GameSettings.QUALITY, GameSettings.Quality.HIGH)
	change_scene_to_file("res://world/neon.tscn")
	for i: int in 20:
		await process_frame
	for layer: Node in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var own := current_scene.get_node(^"TestRig/Player") as Node3D
	own.process_mode = Node.PROCESS_MODE_DISABLED
	own.visible = false
	# Or the targets that shoot back would hit the one who is measured.
	for target: Node in current_scene.find_children("*", "ShootingDummy", true, false):
		target.free()
	_looks = current_scene.get_node(^"TestRig/WorldEnvironment")
	_camera.far = 2000.0
	_camera.fov = 75.0
	current_scene.add_child(_camera)
	_camera.make_current()
	var poses := load("res://tests/body_pictures.gd") as GDScript
	var pose: Dictionary = {kit = WeaponHolder.Kit.GUN}
	_player = poses.call(&"new_person", current_scene, 0, pose, _net)
	for i: int in 40:
		poses.call(&"hold", _player, pose, i)
		await physics_frame
	_label = _player.find_children("*", "Label3D", true, false)[0]
	_label.visible = false
	print("%s, %s" % ["RAIN" if words.has("rain") else "CLEAR", "air" if words.has("air") else "beams" if words.has("beams") else "dark spots"])
	if words.has("air"):
		await _compare_air(DARK + BRIGHT, folder)
	elif words.has("beams"):
		await _compare_air(BRIGHT + _behind_beams(), folder)
	else:
		await _compare_colors(folder)
	quit()


func _compare_colors(folder: String) -> void:
	var own: Array[Array] = []
	var ring: Array[Array] = []
	for i: int in NAMES.size():
		own.append([])
		ring.append([])
	for k: int in DARK.size():
		var space := await _stand(DARK[k][0], DARK[k][1])
		var empty := await _take(space, false)
		var mask := await _mask(space)
		var sheet: Array[Image] = [empty]
		for i: int in NAMES.size():
			_wear(i)
			var seen := await _take(space, true)
			sheet.append(seen)
			var apart := _apart(seen, empty, mask)
			own[i].append(apart.x)
			ring[i].append(apart.y)
		_player.process_mode = Node.PROCESS_MODE_INHERIT
		if folder:
			_save(sheet, "%s/spot%d.png" % [folder, k])
	var worst := INF
	for pair: Array in [["own", own], ["ring", ring]]:
		print("%-10s %s   least  usual" % [pair[0], "".join(DARK.map(func(one: Array) -> String: return "%5.0fm" % (one[0] as Vector3).distance_to(one[1])))])
		for i: int in NAMES.size():
			var row: Array = pair[1][i]
			print("%-10s %s   %5.1f  %5.1f" % [NAMES[i], "".join(row.map(func(one: float) -> String: return "%6.1f" % one)), row.min(),
					row.reduce(func(a: float, b: float) -> float: return a + b) / row.size()])
			worst = minf(worst, row.min() if pair[0] == "own" else worst)
	print("%s  every colour differs by %.1f in every dark spot (%.1f)" % ["ok  " if worst >= LEAST else "FAIL", LEAST, worst])


## The same player in the same place, with parts of the picture turned off.
func _compare_air(spots: Array[Array], folder: String) -> void:
	var look := _looks.environment
	var ways: Dictionary[String, Callable] = {
		"high": func() -> void: pass,
		"no fog in air": func() -> void: look.volumetric_fog_enabled = false,
		"no beams": func() -> void: current_scene.find_child("Beams", true, false).visible = false,
		"no glow": func() -> void: look.glow_enabled = false,
		"medium": func() -> void: GameSettings.choose(GameSettings.QUALITY, GameSettings.Quality.MEDIUM),
		"low": func() -> void: GameSettings.choose(GameSettings.QUALITY, GameSettings.Quality.LOW)}
	if not spots.has(DARK[0]):
		ways = {"high": ways["high"], "no beams": ways["no beams"]}
	print("%-14s %s   (average of all colours, then the most that one colour changes)" % ["own", "".join(spots.map(func(one: Array) -> String: return "%12.0fm" % (one[0] as Vector3).distance_to(one[1])))])
	var results: Dictionary[String, Array] = {}
	for way: String in ways:
		results[way] = []
	for spot: Array in spots:
		var space := await _stand(spot[0], spot[1])
		var sheet: Array[Image] = []
		for way: String in ways:
			GameSettings.choose(GameSettings.QUALITY, GameSettings.Quality.HIGH)
			current_scene.get_node(^"TestRig/Atmosphere").call(&"_follow_quality")
			(current_scene.find_child("Beams", true, false) as Node3D).visible = true
			(ways[way] as Callable).call()
			# Fog in the air needs a while to settle.
			for i: int in 40:
				await process_frame
			# For each again: how smooth edges are differs too.
			var mask := await _mask(space)
			var empty := await _take(space, false)
			var all: Array[float] = []
			for i: int in NAMES.size():
				_wear(i)
				all.append(_apart(await _take(space, true), empty, mask).x)
			results[way].append(all)
			sheet.append_array([empty, await _take(space, true)])
		if folder:
			_save(sheet, "%s/air%d.png" % [folder, results["high"].size() - 1])
	for way: String in ways:
		var line := ""
		for k: int in spots.size():
			var all: Array = results[way][k]
			var most := 0.0
			for i: int in all.size():
				most = maxf(most, absf(all[i] - results["high"][k][i]))
			line += "%7.1f (%3.1f)" % [all.reduce(func(a: float, b: float) -> float: return a + b) / all.size(), most]
		print("%-14s %s" % [way, line])
	var lost: Array[float] = []
	for k: int in spots.size():
		lost.append(-INF)
		for i: int in NAMES.size():
			lost[k] = maxf(lost[k], results["no beams"][k][i] - results["high"][k][i])
	print("%-14s %s" % ["lost to beams", "".join(lost.map(func(one: float) -> String: return "%7.1f      " % one))])
	print("%s  beams take at most %.1f from any colour (%.1f)" % ["ok  " if lost.max() <= MOST_LOST else "FAIL", MOST_LOST, lost.max()])
	GameSettings.choose(GameSettings.QUALITY, GameSettings.Quality.HIGH)


## Places a metre behind shafts and haze that an eye 9 m away sees through them.
func _behind_beams() -> Array[Array]:
	var found: Array[Array] = []
	var many := (current_scene.find_child("Beams", true, false) as MultiMeshInstance3D).multimesh
	var space: PhysicsDirectSpaceState3D = (current_scene as Node3D).get_world_3d().direct_space_state
	for i: int in range(0, many.instance_count, 5):
		var spot := many.get_instance_transform(i).origin
		var floor_: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.DOWN * 0.4, spot + Vector3.DOWN * 5.0))
		if floor_.is_empty():
			continue
		var feet: Vector3 = floor_.position
		for turn: int in 8:
			var way := Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0)
			var at := feet + way
			var eye := feet - way * 8.0 + Vector3.UP * 1.65
			var ground: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * 0.3))
			if ground and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at + Vector3.UP * 0.4)).is_empty() \
					and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at + Vector3.UP * 1.8)).is_empty():
				found.append([at, eye])
				break
		if found.size() == 10:
			break
	return found


## Puts the player and the eye in place and stops the time. Returns the part of the
## picture around the player.
func _stand(at: Vector3, eye: Vector3) -> Rect2i:
	Engine.time_scale = 1.0
	_player.global_position = at
	_player.previous_position = at
	_player.motor.data.position = at
	_player.input.yaw = atan2(at.x - eye.x, at.z - eye.z) + 0.5
	_camera.look_at_from_position(eye, at + Vector3.UP)
	for i: int in 30:
		await process_frame
	Engine.time_scale = 0.0
	for i: int in 30:
		await process_frame
	var head := _camera.unproject_position(at + Vector3.UP * 1.9)
	var feet := _camera.unproject_position(at)
	var high := maxf(feet.y - head.y, 12.0)
	return Rect2i(Vector2i(Vector2(head.x - high * 0.9, head.y - high * 0.3)), Vector2i(Vector2(high * 1.8, high * 1.6))).intersection(Rect2i(Vector2i.ZERO, SIZE))


func _wear(i: int) -> void:
	_net.set(&"game_mode", 1 if i >= 8 else 0)
	var line: Dictionary = (_net.get(&"roster") as Dictionary)[100]
	line.color = i % 8
	line.team = i - 7 if i >= 8 else 0


func _take(space: Rect2i, shown: bool) -> Image:
	for part: MeshInstance3D in _parts():
		part.transparency = 0.0
		part.layers = 1 if shown else 0
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	return picture.get_region(space)


func _parts() -> Array[Node]:
	return _player.find_children("*", "MeshInstance3D", true, false)


## White where the player covers the whole dot: where black and grey paint differ.
func _mask(space: Rect2i) -> Image:
	var pictures: Array[Image] = []
	var olds: Dictionary[MeshInstance3D, Material] = {}
	for part: MeshInstance3D in _parts():
		olds[part] = part.material_override
	for shade: float in [0.0, 0.5]:
		var flat := StandardMaterial3D.new()
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flat.albedo_color = Color(shade, shade, shade)
		for part: MeshInstance3D in olds:
			part.material_override = flat
		pictures.append(await _take(space, true))
	for part: MeshInstance3D in olds:
		part.material_override = olds[part]
	var most := 0.0
	var mask := Image.create_empty(space.size.x, space.size.y, false, Image.FORMAT_L8)
	for step: int in 2:
		for y: int in space.size.y:
			for x: int in space.size.x:
				var change := pictures[1].get_pixel(x, y).g - pictures[0].get_pixel(x, y).g
				if step == 0:
					most = maxf(most, change)
				elif change > most * 0.6:
					mask.set_pixel(x, y, Color.WHITE)
	return mask


## x is "own" and y is "ring", see above.
func _apart(seen: Image, empty: Image, mask: Image) -> Vector2:
	var sum := 0.0
	var count := 0
	var mean := Vector3.ZERO
	var around := Vector3.ZERO
	var around_count := 0
	for y: int in mask.get_height():
		for x: int in mask.get_width():
			var behind := _lab(empty.get_pixel(x, y))
			if mask.get_pixel(x, y).r > 0.5:
				var here := _lab(seen.get_pixel(x, y))
				sum += here.distance_to(behind)
				mean += here
				count += 1
			else:
				around += behind
				around_count += 1
	return Vector2(sum / maxi(count, 1), (mean / maxi(count, 1)).distance_to(around / maxi(around_count, 1))) * 100.0


static func _lab(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	var l := pow(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
			1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
			0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


func _save(pictures: Array[Image], path: String) -> void:
	var tile := Vector2i(300, 267)
	var sheet := Image.create_empty(tile.x * 4, tile.y * ceili(pictures.size() / 4.0), false, Image.FORMAT_RGB8)
	for i: int in pictures.size():
		var picture := pictures[i].duplicate() as Image
		picture.resize(tile.x, tile.y, Image.INTERPOLATE_NEAREST if picture.get_width() < tile.x / 2 else Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, tile), Vector2i(i % 4, i / 4) * tile)
	sheet.save_png(path)
