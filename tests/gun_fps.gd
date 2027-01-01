extends SceneTree
## Frame time with each gun in the hands, still and while it fires or charges, at 1080p.
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 55 -Arguments "-s tests/gun_fps.gd -- thornwick"
## Only counts if nothing else uses the graphics card meanwhile.

const KITS: Array[int] = [0, 7, 12, 9, 10, 0]


var _player: Variant
var _press: int = 0


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	_go.call_deferred()


func _go() -> void:
	# Any earlier and the project's own window size replaces it.
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var net := root.get_node(^"Net")
	net.announce = false
	net.started = true
	change_scene_to_file("res://world/%s.tscn" % OS.get_cmdline_user_args()[0])
	for i: int in 90:
		await process_frame
	_player = current_scene.find_children("*", "Player", true, false)[0]
	_player.set_physics_process(false)
	physics_frame.connect(_drive)
	_player.get(&"motor").teleport((current_scene.get_node(^"MatchPoints") as MatchPoints).spawns[0])
	for kit: int in KITS:
		var build: RefCounted = load("res://player/avatar_build.gd").starting()
		build.kits.assign([kit, 1])
		_player.call(&"use_build", build)
		_press = load("res://player/classes.gd").LOADOUT_ACTIONS[load("res://player/classes.gd").AVATAR]
		await physics_frame
		await physics_frame
		_player.call(&"use_build", build)
		_press = 0
		for i: int in 200:
			await process_frame
		var weapons: Variant = _player.get(&"weapons")
		var line := "%s:" % weapons.kit_name()
		for busy: bool in [false, true]:
			_press = InputCommand.Action.FIRE if busy else 0
			var times: Array[float] = []
			var shots: int = weapons.data.total_shots
			var last := Time.get_ticks_usec()
			var end := last + 3000000
			while last < end:
				await process_frame
				var now := Time.get_ticks_usec()
				times.append((now - last) / 1000.0)
				last = now
			times.sort()
			line += "  %s %.2f ms, slowest 1%% %.2f ms, %d shots;" % ["firing" if busy else "still", times[times.size() / 2],
					times[int(times.size() * 0.99)], weapons.data.total_shots - shots]
		_press = 0
		print("%s %dk triangles" % [line, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	quit()


func _drive() -> void:
	var command := InputCommand.new()
	# Lets go now and then, for the guns that want every shot pressed.
	command.buttons = _press if _player.current_tick % 62 or _press != InputCommand.Action.FIRE else 0
	command.tick = _player.current_tick
	_player.simulate_tick(command)
