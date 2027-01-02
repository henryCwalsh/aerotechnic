extends SceneTree
## Pictures of the minimap in a made-up match, to see how it looks. Hidden:
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 90 -Arguments "-s tests/minimap_views.gd -- C:/out foundry:2 usual corner=3,size=320 map=1"
## First the folder, then the map and the number of the mode in MatchRules.MODES,
## and then a picture for each word. Settings are written like in GameSettings, without
## "minimap_". Others: map=1 opens the large map, spot=3 stands on that spawn, up=4 is that
## much above it, yaw=90 turns you, fps=1, debug=1, kills=1 fills the kill feed, page=1
## opens the settings, keys=1 the keybinds, wide=1200 is another window.
## "fps" as the folder measures frames with the map on and off instead.
## Nothing here is saved: your own settings stay as they are.

const MATES: Array[String] = ["Ann", "Robin", "Maximilian"]

var _net: Node
var _settings: Variant
var _rig: Node


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.size = Vector2i(1600, 900)
	_go.call_deferred()


func _go() -> void:
	var words := OS.get_cmdline_user_args()
	_net = root.get_node(^"Net")
	_settings = load("res://ui/game_settings.gd")
	_settings._config = ConfigFile.new()
	_net.announce = false
	_net.player_name = "You"
	_net.host(48290)
	var start := words[1].split(":")
	var number := 0
	for i: int in Maps.ALL.size():
		if Maps.scene_of(i) == start[0]:
			number = i
	_net.start_match(int(start[1]), number)
	for i: int in 2000:
		await process_frame
		if _net.match_.running and current_scene and _net.match_.rules.mode == int(start[1]) and not _net.loading.visible:
			break
	_rig = current_scene.get_node(^"TestRig")
	_part("BuyScreen")._offered = false
	_part("BuyScreen").put_away()
	_part("LoadoutScreen").hide()
	_add_others()
	await _frames(20)
	if words[0] == "fps":
		await _measure()
	else:
		for i: int in range(2, words.size()):
			await _take(words[i], "%s/%s_%s.png" % [words[0], start[0], words[i].replace("=", "").replace(",", "_")])
	_net.leave()
	quit()


func _part(title: String) -> Variant:
	return _rig.get_node(NodePath("HudLayer/" + title))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


## Three on your side and three against you, standing at spawns.
func _add_others() -> void:
	var spawns: Array = _net.match_.points.spawns
	for i: int in 6:
		var entry: Dictionary = _net.roster[1].duplicate()
		entry.name = MATES[i] if i < 3 else "Enemy %d" % i
		entry.team = _net.roster[1].team if i < 3 else 3 - int(_net.roster[1].team)
		entry.color = i + 1
		_net.roster[100 + i] = entry
		_net.match_._add_player(100 + i)
		_put(_net.match_.players[100 + i], spawns[(i * 2 + 1) % spawns.size()], i * 1.1)


func _put(one: Player, at: Vector3, yaw: float) -> void:
	one.motor.teleport(at)
	one.previous_position = at
	one.input.yaw = yaw


func _take(word: String, path: String) -> void:
	_settings._config = ConfigFile.new()
	var spot := 0
	var up := 0.0
	var yaw := 20.0
	var large := false
	var page := ""
	root.size = Vector2i(1600, 900)
	for part: String in word.split(","):
		var pair := part.split("=")
		if pair.size() < 2:
			continue
		match pair[0]:
			"spot": spot = int(pair[1])
			"up": up = float(pair[1])
			"yaw": yaw = float(pair[1])
			"map": large = true
			"page": page = "Minimap"
			"keys": page = "Keybinds"
			"wide": root.size = Vector2i(int(pair[1]), 900)
			"fps": _settings._config.set_value(_settings.SECTION, _settings.SHOW_FPS, true)
			"debug": _settings._config.set_value(_settings.SECTION, _settings.DEBUG_MENU, true)
			"kills":
				for i: int in 5:
					_part("KillFeed").add(MATES[i % 3], "Enemy %d" % i, "gun", i % 2 == 0, i == 1)
			_:
				var key := StringName("minimap_" + pair[0])
				var value: Variant = float(pair[1])
				if _settings.SWITCHES.has(key):
					value = pair[1] == "1"
				elif _settings.CHOICES.has(key):
					value = int(pair[1])
				_settings._config.set_value(_settings.SECTION, key, value)
	var you: Player = _net.match_.local
	var menu: Variant = _part("MultiplayerMenu")
	if page:
		menu.open()
		menu.show_settings(true)
		menu.show_section(page)
	_part("Minimap").opened = large
	for i: int in 40:
		_put(you, _net.match_.points.spawns[spot] + Vector3.UP * up, deg_to_rad(yaw))
		you.motor.data.velocity = Vector3.ZERO
		if i == 20:
			for id: int in [103, 104]:
				_part("Minimap")._on_fired(_net.match_.players[id].get_instance_id())
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
	if page:
		menu.close()
		menu._page = &""


## The same view with the map on and off, by turns, at 1080p.
func _measure() -> void:
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var you: Player = _net.match_.local
	_put(you, _net.match_.points.spawns[0], 0.4)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var times: Dictionary[String, Array] = {"off": [], "small": [], "large": []}
	var screen: Dictionary[String, float] = {"off": 0.0, "small": 0.0, "large": 0.0}
	for turn: int in 6:
		for what: String in times:
			_settings._config.set_value(_settings.SECTION, _settings.MINIMAP, what == "small")
			_part("Minimap").opened = what == "large"
			await _frames(30)
			var last := Time.get_ticks_usec()
			var end := last + 900000
			var count := 0
			var sum := 0.0
			while last < end:
				await process_frame
				var now := Time.get_ticks_usec()
				times[what].append((now - last) / 1000.0)
				last = now
				count += 1
				sum += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			screen[what] += sum / count / 6.0
	for what: String in times:
		var all := times[what]
		all.sort()
		print("%s: %.0f fps, %.3f ms a frame, slowest 1%% %.0f fps, graphics card %.3f ms" % [what, 1000.0 / all[all.size() / 2], all[all.size() / 2], 1000.0 / all[int(all.size() * 0.99)], screen[what]])
