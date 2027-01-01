extends GameTest
## The minimap, the large map and their settings. See game_test.gd for how to run.
## Groups: pictures places edge fired mapkey corners mapsettings goals spectate

const MAKER: GDScript = preload("res://art/minimap_pictures.gd")
## Copies of MatchRules' numbers: that script needs "Net", which does not exist yet.
enum Mode { FREE_FOR_ALL, TEAM_FIGHT, HILL, FLAGS, CORE, BEDLAM, BOMB, ZONES, TAGS, CROWN, ARSENAL, OUTBREAK, GUN_GAME, BREACH }
const HOW: String = "See the head of art/minimap_pictures.gd."

## Without types, for the same reason.
var _net: Node
var _map: Variant
var _hud: Node
var _settings: Variant
var _views: Variant


func _groups() -> Dictionary[String, Callable]:
	return {"pictures": _pictures, "places": _places, "edge": _edge, "fired": _fired, "mapkey": _key, "corners": _corners, "mapsettings": _saved, "goals": _goals, "spectate": _spectate}


func _run() -> void:
	_net = root.get_node(^"Net")
	_settings = load("res://ui/game_settings.gd")
	_views = load("res://ui/map_view.gd")
	root.size = Vector2i(1600, 900)
	await super()


func _open(path: String) -> void:
	_clear()
	_net.started = true
	_settings.reset_minimap()
	_world = (load(path) as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	_hud = _world.get_node(^"TestRig/HudLayer")
	_map = _hud.get_node(^"Minimap")
	_player.set_physics_process(false)
	await physics_frame
	await process_frame
	_player.use_build(AvatarPresets.make("All-rounder"))
	_hud.get_node(^"BuyScreen")._offered = false
	_hud.get_node(^"BuyScreen").put_away()
	await _frames(2)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _press(code: int) -> void:
	for down: bool in [true, false]:
		var event := AvatarKeys._event(code)
		event.set(&"pressed", down)
		root.push_input(event)
	await _frames(1)


func _stand(at: Vector3, yaw: float = 0.0) -> void:
	_player.motor.teleport(at)
	_player.previous_position = at
	_player.motor.data.grounded = true
	_player.input.yaw = yaw


func _of(icon: int) -> Array:
	return _map.small.things.filter(func(one: Variant) -> bool: return one.icon == icon)


func _icon(title: String) -> int:
	return _views.Icon[title]


## Every map has its pictures, and they still show what the map looks like.
func _pictures() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for i: int in Maps.ALL.size():
		var scene := Maps.scene_of(i)
		var made := MapPicture.of(scene)
		_check("%s has pictures for the minimap" % Maps.ALL[i].name, made != null and MAKER.FLOORS.has(scene) and made.pictures.size() == made.floors.size(), HOW)
		if made == null or not MAKER.FLOORS.has(scene):
			continue
		_clear()
		_world = MAKER.open(scene)
		root.add_child(_world)
		for frame: int in 3:
			await physics_frame
		var steps: Array = MAKER.FLOORS[scene]
		_check("%s: the same part of the world" % scene, made.area.is_equal_approx(MAKER.area_of(_world)) and made.floors == PackedFloat32Array(steps.slice(0, -1)), made.area)
		var images: Array = made.pictures.map(func(one: Texture2D) -> Image: return one.get_image())
		var size: Vector2 = images[0].get_size()
		_check("%s: as sharp as it should be" % scene, size.is_equal_approx((made.area.size * MAKER.PIXELS_PER_METER).round()), size)
		# Anywhere on the map a picture is what the script would make of it today.
		var space := _world.get_world_3d().direct_space_state
		var wrong := 0
		var looked := 0
		for n: int in 300:
			var pixel := Vector2i(random.randi_range(1, int(size.x) - 2), random.randi_range(1, int(size.y) - 2))
			var columns: Array[PackedFloat32Array] = []
			for side: Vector2i in [Vector2i.ZERO] + MAKER.SIDES:
				columns.append(MAKER.look_down(space, made.area.position + (Vector2(pixel + side) + Vector2(0.5, 0.5)) / MAKER.PIXELS_PER_METER, steps))
			for level: int in images.size():
				var sides := PackedFloat32Array()
				for side: int in range(1, 5):
					sides.append(columns[side][level])
				var seen: Color = images[level].get_pixelv(pixel)
				var wanted: Color = MAKER.pixel_color(columns[0][level], sides, steps[level])
				looked += 1
				if absf(seen.a - wanted.a) > 0.02 or wanted.a > 0.0 and absf(seen.g - wanted.g) > 0.02:
					wrong += 1
		_check("%s: they are up to date" % scene, wrong <= looked * 0.01, "%d of %d are off. %s" % [wrong, looked, HOW])
		# Where things happen is floor in the picture of that floor.
		var points := _world.get_node(^"MatchPoints") as MatchPoints
		var bad: Array = (points.spawns + points.home_spawns_1 + points.home_spawns_2 + points.hills + points.zones + points.sites_1 + points.sites_2).filter(func(one: Vector3) -> bool:
			var spot := Vector2i((made.share_of(one) * size).floor())
			return (images[made.floor_at(one.y)] as Image).get_pixelv(spot).a < 0.9)
		_check("%s: spawns and goals are on its floors" % scene, bad.is_empty(), bad)


## You are in the middle at the right place of the picture, and the arrow and the map
## turn the right way, on every map.
func _places() -> void:
	for i: int in Maps.ALL.size():
		await _open(Maps.path_of(i))
		var problems: Array[String] = []
		var points: Array[Vector3] = (_world.get_node(^"MatchPoints") as MatchPoints).spawns
		for n: int in mini(4, points.size()):
			var yaw := 0.7 + n * 1.4
			for turning: int in 2:
				_settings.choose(_settings.MINIMAP_TURNING, turning)
				_stand(points[n], yaw)
				await _frames(2)
				var view: Variant = _map.small
				if not view.visible or view.picture == null:
					problems.append("hidden")
					continue
				var you: Variant = _of(_icon("YOU"))[0]
				if view.spot_of(you.place).distance_to(view.size * 0.5) > 0.6:
					problems.append("%s is at %s" % [points[n], view.spot_of(you.place)])
				if view.level != view.picture.floor_at(points[n].y):
					problems.append("floor %d at %s" % [view.level, points[n]])
				# A step forwards goes where the arrow points.
				var step := Vector3(-sin(yaw), 0.0, -cos(yaw))
				var way: Vector2 = (view.spot_of(you.place + step * 5.0) - view.size * 0.5).normalized()
				var arrow: Vector2 = Vector2.UP.rotated(view.turn - you.yaw)
				if way.distance_to(arrow) > 0.01 or turning == 0 and way.distance_to(Vector2.UP) > 0.01 or turning == 1 and view.turn != 0.0:
					problems.append("looks %s, arrow %s" % [way, arrow])
				# What the picture is asked for under that step is the place of that step.
				var spot: Vector2 = view.spot_of(you.place + step * 5.0) / view.size - Vector2(0.5, 0.5)
				var look: ShaderMaterial = view._look
				var share: Vector2 = look.get_shader_parameter(&"middle") + look.get_shader_parameter(&"across") * spot.x + look.get_shader_parameter(&"down") * spot.y
				if share.distance_to(view.picture.share_of(you.place + step * 5.0)) > 0.001:
					problems.append("picture off by %s" % [share - view.picture.share_of(you.place + step * 5.0)])
		_check("%s: your place and direction" % Maps.ALL[i].name, problems.is_empty(), problems)
	# A jump does not change the floor, walking up does.
	var picture := MapPicture.of("foundry")
	_check("a jump stays on its floor", picture.floor_at(3.9, 0, true) == 0 and picture.floor_at(3.9, 0, false) == 1 and picture.floor_at(3.1, 1, false) == 1 and picture.floor_at(2.5, 1, true) == 0, picture.floors)


## Far things sit on the edge in the right direction, in both shapes.
func _edge() -> void:
	var view: Variant = _views.new()
	root.add_child(view)
	view.picture = MapPicture.of("arena")
	view.size = Vector2(200, 200)
	view.meters = 50.0
	for shape: bool in [true, false]:
		view.is_round = shape
		for turn: float in [0.0, 1.1]:
			view.turn = turn
			var bad: Array = []
			for i: int in 24:
				var way := Vector2.from_angle(TAU * i / 24.0)
				var spot: Vector2 = view.spot_of(Vector3(way.x, 0.0, way.y) * 40.0)
				var held: Vector2 = view.held_in(spot, 10.0)
				var from := held - Vector2(100, 100)
				var on_edge := is_equal_approx(from.length(), 90.0) if shape else is_equal_approx(maxf(absf(from.x), absf(from.y)), 90.0)
				if not on_edge or from.normalized().distance_to(way.rotated(turn)) > 0.01:
					bad.append([way, from])
			_check("on the edge, %s, turned %.1f" % ["round" if shape else "square", turn], bad.is_empty(), bad)
	var near: Vector2 = view.spot_of(Vector3(5, 0, 0))
	_check("near things stay where they are", view.held_in(near, 10.0) == near, near)
	view.feet = 4.0
	_check("a sign for another floor", view.floor_sign(Vector3(0, 8, 0)) == 1 and view.floor_sign(Vector3.ZERO) == -1 and view.floor_sign(Vector3(0, 5.5, 0)) == 0, "")
	view.free()


## Alone, the targets that shoot show for a moment after each shot, and no others.
func _fired() -> void:
	await _open("res://world/arena.tscn")
	await _frames(40)
	var shooters := get_nodes_in_group(&"shooters")
	_check("there is someone who shoots", shooters.size() > 0, shooters.size())
	for one: Variant in shooters:
		one.enabled = false
	var seconds: float = _map.TUNING.fired_time
	await _wait(seconds + 0.3)
	_check("nobody shows before a shot", _of(_icon("ENEMY")).is_empty(), _of(_icon("ENEMY")).size())
	shooters[0]._fire()
	await _frames(2)
	var shown := _of(_icon("ENEMY"))
	_check("the one who fired shows, where they are", shown.size() == 1 and shown[0].place.distance_to(shooters[0].global_position) < 0.01, shown.size())
	await _wait(seconds * 0.7)
	_check("for a while", _of(_icon("ENEMY")).size() == 1, seconds)
	await _wait(seconds * 0.4)
	_check("and not longer", _of(_icon("ENEMY")).is_empty(), seconds)
	_check("about a second", seconds > 0.7 and seconds < 1.5, seconds)
	shooters[0]._fire()
	shooters[0].health.apply_damage(100.0)
	await _frames(2)
	_check("nobody who is down", _of(_icon("ENEMY")).is_empty(), "")


func _wait(seconds: float) -> void:
	for i: int in Ticks.from_seconds(seconds):
		await physics_frame
	await process_frame


func _key() -> void:
	AvatarKeys.reset_all()
	await _open("res://world/foundry.tscn")
	_check("N is the key", AvatarKeys.codes_of(&"open_map") == [KEY_N], AvatarKeys.codes_of(&"open_map"))
	_check("only the small map at first", _map.small.visible and not _map.large.is_visible_in_tree(), "")
	var mouse := Input.mouse_mode
	await _press(KEY_N)
	_check("N opens the large map in place of the small one", _map.large.is_visible_in_tree() and not _map.small.visible, "")
	_check("it does not take the mouse or stop you", Input.mouse_mode == mouse and not _player.input.is_still and not _player.input.bindings.has(&"open_map"), "")
	var area: Rect2 = _map.large.picture.area
	var corner: Vector2 = _map.large.spot_of(Vector3(area.position.x, 0.0, area.position.y))
	_check("the whole level is on it", corner.length() < 1.0 and _map.large.spot_of(Vector3(area.end.x, 0.0, area.end.y)).distance_to(_map.large.size) < 1.0, corner)
	_check("and it fits the screen", Rect2(Vector2.ZERO, _map.size).encloses(_map.large.get_global_rect().grow(12.0)), _map.large.get_global_rect())
	await _press(KEY_N)
	# Opened in the middle of a jump upstairs: the height alone does not tell the floor.
	var home := _player.global_position
	var upstairs: float = _map.large.picture.floors[1]
	_stand(Vector3(home.x, upstairs + 1.8, home.z))
	await _frames(2)
	_stand(Vector3(home.x, upstairs + 1.0, home.z))
	_player.motor.data.grounded = false
	await _press(KEY_N)
	_check("it opens on the floor you are on", _map.large.level == 1 and _map.small.level == 1, [_map.large.level, _map.small.level, _player.global_position.y])
	_stand(home)
	await _press(KEY_N)
	_check("N closes it", not _map.large.is_visible_in_tree() and _map.small.visible, "")
	await _press(KEY_N)
	await _press(KEY_ESCAPE)
	var menu: Variant = _hud.get_node(^"MultiplayerMenu")
	_check("Esc closes it, and no more than that", not _map.large.is_visible_in_tree() and not menu.is_open(), menu.is_open())
	await _press(KEY_ESCAPE)
	_check("the next Esc is for the menu", menu.is_open(), "")
	await _press(KEY_N)
	_check("no map behind the menu", not _map.opened, "")
	menu.close()
	_settings.turn(_settings.MINIMAP, false)
	await _press(KEY_N)
	_check("it also works without the small map", _map.large.is_visible_in_tree(), "")
	await _press(KEY_M)
	_check("the menu puts it away", menu.is_open() and not _map.opened, "")
	menu.close()
	_settings.turn(_settings.MINIMAP, true)
	# Another key.
	AvatarKeys.change(&"open_map", KEY_J)
	await _press(KEY_N)
	_check("the old key does nothing", not _map.opened, "")
	await _press(KEY_J)
	_check("the new one opens it", _map.opened, "")
	AvatarKeys.set_up()
	_check("and is kept", AvatarKeys.codes_of(&"open_map") == [KEY_J], AvatarKeys.codes_of(&"open_map"))
	# Someone who used N before there was a map.
	AvatarKeys.reset_all()
	var saved := AvatarBuild.settings()
	saved.set_value(AvatarKeys.SECTION, &"avatar_ability_1", [KEY_N])
	AvatarBuild.write_settings(saved)
	AvatarKeys.set_up()
	_check("N stays with whoever had it", AvatarKeys.codes_of(&"avatar_ability_1") == [KEY_N] and AvatarKeys.codes_of(&"open_map").size() == 1
			and AvatarKeys.shared_with(&"open_map").is_empty(), AvatarKeys.codes_of(&"open_map"))
	AvatarKeys.reset_all()


## No corner covers another part of the screen, at any size on any screen.
func _corners() -> void:
	await _open("res://world/arena.tscn")
	var line: Array = _settings.SLIDERS[_settings.MINIMAP_SIZE]
	for area: Vector2 in [Vector2(1600, 900), Vector2(1440, 900), Vector2(1200, 900), Vector2(2100, 900)]:
		# What is there on a screen 900 high. Worst cases: every rounds icon, the bomb in
		# hand, points that just came, and the step of Gun Game.
		var parts: Dictionary[String, Rect2] = {
			"health and abilities": Rect2(area.x * 0.5 - 232.0, 770.0, 464.0, 130.0),
			"heal and points": Rect2(0.0, 786.0, 330.0, 114.0),
			"ammo and bomb": Rect2(area.x - 170.0, 764.0, 170.0, 136.0),
			"score": Rect2(area.x * 0.5 - 310.0, 0.0, 620.0, 130.0),
			"speed": Rect2(0.0, 0.0, 230.0, 62.0),
			"middle": Rect2(area * 0.5 - Vector2(120, 120), Vector2(240, 240)),
		}
		var bad: Array = []
		var smallest := INF
		for corner: int in 4:
			for side: float in [line[1], line[4], line[2]]:
				var box: Rect2 = _map.place_in(corner, side, area)
				smallest = minf(smallest, box.size.x)
				if not Rect2(Vector2.ZERO, area).encloses(box):
					bad.append("off the screen: %s" % box)
				for part: String in parts:
					if box.intersects(parts[part]):
						bad.append("%s over %s at %d" % [_map.Corner.keys()[corner], part, side])
		_check("nothing is covered on %s" % area, bad.is_empty() and smallest >= 110.0, bad)
	# The parts that make room.
	_settings.choose(_settings.MINIMAP_CORNER, _map.Corner.TOP_RIGHT)
	await _frames(2)
	_check("the kill feed goes below", _map.feed_from > _map.covers.end.y and _map.feed_from < 400.0, _map.feed_from)
	_settings.turn(_settings.MINIMAP, false)
	await _frames(2)
	_check("and back", _map.feed_from == 0.0 and not _map.covers.has_area(), _map.feed_from)
	_settings.turn(_settings.MINIMAP, true)
	_settings.choose(_settings.MINIMAP_CORNER, _map.Corner.TOP_LEFT)
	await _frames(1)
	var usual: Rect2 = _map.covers
	_settings.turn(_settings.SHOW_FPS, true)
	await _frames(1)
	_check("below the frames and the speed", _map.covers.position.y > usual.position.y + 20.0, _map.covers)
	_settings.turn(_settings.SHOW_FPS, false)
	_settings.turn(_settings.DEBUG_MENU, true)
	await _frames(3)
	var panel: Rect2 = (_map.debug.get_node(^"Panel") as Control).get_global_rect()
	_check("beside the debug menu", not _map.small.get_global_rect().intersects(panel) and panel.size.y > 100.0, panel)
	_settings.turn(_settings.DEBUG_MENU, false)
	await _frames(1)
	var out: Vector2 = _map.clear_of(_map.covers.get_center(), 800.0)
	_check("markers stay out of it", not _map.covers.has_point(out) and _map.clear_of(Vector2(800, 300), 800.0) == Vector2(800, 300), out)


## Every setting works at once, is kept and can be put back.
func _saved() -> void:
	await _open("res://world/arena.tscn")
	var menu: Variant = _hud.get_node(^"MultiplayerMenu")
	menu.open()
	menu.show_settings(true)
	menu.show_section("Minimap")
	await _frames(3)
	var page: Variant = menu._sections["Minimap"][0]
	var view: Variant = page.preview.view
	_check("the page has a preview", page.is_visible_in_tree() and view.visible and view.picture != null and view.things.size() > 3, view.things.size())
	var changed := {
		_settings.MINIMAP_SIZE: 260.0, _settings.MINIMAP_ZOOM: 90.0, _settings.MINIMAP_ICONS: 1.6, _settings.MINIMAP_OPACITY: 30.0,
		_settings.MINIMAP_CORNER: 3, _settings.MINIMAP_SHAPE: 1, _settings.MINIMAP_TURNING: 1, _settings.MINIMAP_FAST: false, _settings.MINIMAP_NAMES: true,
	}
	for key: StringName in changed:
		_settings._store(key, changed[key])
	await _frames(20)
	_check("the preview changes at once", view.size.x == 260.0 and is_equal_approx(view.meters, 90.0) and is_equal_approx(view.icon_size, 1.6) and is_equal_approx(view.opacity, 0.3)
			and not view.is_round and view.turn == 0.0 and view.names, [view.size, view.meters, view.icon_size])
	_check("and sits in the corner", view.position.x > 100.0 and view.position.y > 50.0 and Rect2(Vector2.ZERO, page.preview.size).encloses(Rect2(view.position, view.size)), view.position)
	menu.close()
	_stand(_player.global_position, 1.0)
	await _frames(20)
	var small: Variant = _map.small
	_check("so does the map in the game", small.size.is_equal_approx(Vector2(260, 260) * _map.size.y / 900.0) and is_equal_approx(small.meters, 90.0) and is_equal_approx(small.icon_size, 1.6)
			and is_equal_approx(small.opacity, 0.3) and not small.is_round and small.turn == 0.0 and small.names and small.position.x > _map.size.x * 0.6, small.size)
	# Written to a file and read again, like the next time the game starts.
	_settings.turn(_settings.MINIMAP, false)
	changed[_settings.MINIMAP] = false
	var file := "user://minimap_test.cfg"
	_settings._loaded().save(file)
	_settings._config = null
	_check("without the file it is all new", _settings.value(_settings.MINIMAP_SIZE) == 200.0, "")
	_settings._loaded().load(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	for key: StringName in _settings.MINIMAPS:
		var now: Variant = _settings.is_on(key) if _settings.SWITCHES.has(key) else _settings.choice(key) if _settings.CHOICES.has(key) else _settings.value(key)
		_check("%s is kept" % key, changed.has(key) and now == changed[key], now)
	_settings.slide(_settings.DAMAGE_SIZE, 1.5)
	_settings.reset_minimap()
	_check("reset", _settings.MINIMAPS.all(func(key: StringName) -> bool: return not _settings.has(key)) and _settings.is_on(_settings.MINIMAP), "")
	_check("and nothing else with it", _settings.value(_settings.DAMAGE_SIZE) == 1.5, "")
	_settings.reset_visuals()
	# Zooming out.
	_player.motor.data.velocity = Vector3(30, 0, 0)
	await _wait(1.5)
	var wide: float = _map.small.meters
	_check("fast zooms out", wide > 70.0 and wide <= 80.1, wide)
	_settings.turn(_settings.MINIMAP_FAST, false)
	await _wait(2.5)
	_check("unless it is off", _map.small.meters < 51.0, _map.small.meters)
	_settings.reset_minimap()


## In each mode the map has what the mode is about, at the right place.
func _goals() -> void:
	_net.announce = false
	_net.player_name = "Host"
	_net.host(48190)
	for case: Array in [[Mode.HILL, 0, "LETTER", 1], [Mode.FLAGS, 0, "FLAG", 2], [Mode.CORE, 5, "RING", 2], [Mode.BEDLAM, 5, "RING", 2], [Mode.BOMB, 8, "LETTER", 2],
			[Mode.ZONES, 3, "LETTER", 3], [Mode.CROWN, 0, "CROWN", 1], [Mode.BREACH, 3, "LETTER", 2]]:
		_net.start_match(case[0], case[1])
		for i: int in 600:
			await physics_frame
			if _net.match_.running and _net.match_.rules.mode == case[0] and current_scene:
				break
		_hud = current_scene.get_node(^"TestRig/HudLayer")
		_map = _hud.get_node(^"Minimap")
		_hud.get_node(^"BuyScreen")._offered = false
		_hud.get_node(^"BuyScreen").put_away()
		_hud.get_node(^"LoadoutScreen").hide()
		await _frames(30)
		var points: MatchPoints = _net.match_.points
		var rules: Variant = _net.match_.rules
		var wanted: Array = []
		match case[0]:
			Mode.HILL: wanted = [points.hills[0]]
			Mode.FLAGS: wanted = [points.flag_1, points.flag_2]
			Mode.ZONES: wanted = points.zones
			Mode.BOMB: wanted = [rules.bomb.site_place(0), rules.bomb.site_place(1)]
			Mode.BREACH: wanted = points.sites(3 - rules.breach.attackers)
			Mode.CORE: wanted = rules.core.hoops.values().map(func(hoop: Node3D) -> Vector3: return hoop.global_position)
			Mode.BEDLAM: wanted = rules.bedlam.bludgers[0].hoops.values().map(func(hoop: Node3D) -> Vector3: return hoop.global_position)
			Mode.CROWN: wanted = [rules.extra.place + Vector3.UP * 0.9]
		var shown := _of(_icon(case[2]))
		var right := shown.filter(func(one: Variant) -> bool: return wanted.any(func(at: Vector3) -> bool: return at.distance_to(one.place) < 0.1))
		_check("%s on the map" % Mode.keys()[case[0]], shown.size() == case[3] and right.size() == shown.size(), [shown.map(func(one: Variant) -> Vector3: return one.place), wanted])
		if case[2] == "LETTER" and case[3] > 1:
			_check("with their letters", shown[0].text == "A" and shown[1].text == "B", shown[1].text)
	_net.leave()
	await _frames(5)
	if current_scene:
		current_scene.free()


## While you are out it follows whoever you watch, or hides.
func _spectate() -> void:
	await _open("res://world/azulejo.tscn")
	var watcher: GDScript = load("res://world/spectator.gd")
	_check("you at first", _map.subject() == _player, "")
	watcher.active = true
	watcher.watched = 0
	await _frames(2)
	_check("nobody to watch, no map", _map.subject() == null and not _map.small.visible, "")
	var other := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	_world.add_child(other)
	other.set_physics_process(false)
	_net.match_.players[7] = other
	watcher.watched = 7
	other.motor.teleport(Vector3(3, 0, 4))
	other.previous_position = Vector3(3, 0, 4)
	await _frames(2)
	_check("the one you watch is in the middle", _map.small.visible and _map.small.middle.distance_to(Vector3(3, 0, 4)) < 0.1, _map.small.middle)
	watcher.active = false
	watcher.watched = 0
	_net.match_.players.clear()
	var replay: GDScript = load("res://player/view/death_replay.gd")
	# It would notice that nobody died.
	_world.get_node(^"TestRig/DeathReplay").process_mode = Node.PROCESS_MODE_DISABLED
	replay.playing = true
	await _frames(2)
	_check("none during the replay of a death", not _map.small.visible and _map.feed_from == 0.0, "")
	replay.playing = false
	await _frames(2)
	_check("and back after it", _map.small.visible, "")
