extends "res://tests/body_pictures.gd"
## What each part of a map's look costs at 1080p, and how many frames a crowd leaves.
## Each part is switched off and on again in the same run. Hidden:
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 90 -Arguments "-s tests/look_cost.gd -- neon rain"
## The file of another model of the map is compared with its own. "crowd 5" shows
## five players with guns before the eye instead.
## Only counts if nothing else uses the graphics card meanwhile.

const ROUNDS: int = 3
const STEP: int = 180000

var _air: Variant


func _go() -> void:
	# Any earlier and the project's own window size replaces it.
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var words := OS.get_cmdline_user_args()
	var net := root.get_node(^"Net")
	net.set(&"announce", false)
	net.set(&"started", true)
	net.set(&"weather", 1 if words.has("rain") else 0)
	change_scene_to_file("res://world/%s.tscn" % words[0])
	for i: int in 60:
		await process_frame
	var map := current_scene
	_air = map.find_children("*", "Atmosphere", true, false)[0]
	map.add_child(_camera)
	_camera.far = 2000.0
	_camera.fov = 90.0
	_camera.make_current()
	var spawns := (map.get_node(^"MatchPoints") as MatchPoints).spawns
	var spots: Array[Vector3] = [spawns[2], spawns[4], spawns[6], spawns[10], spawns[12], spawns[14]]
	if words.has("crowd"):
		await _crowd(map, spots, net)
	else:
		await _parts(map, spots, words)
	quit()


func _parts(map: Node, spots: Array[Vector3], words: PackedStringArray) -> void:
	var look: Environment = _air.world.environment
	var beams: Node3D = _air.find_child("Beams", false, false)
	var mirror: Variant = _air.get("_mirror")
	var parts: Dictionary[String, Callable] = {
		"nothing (noise)": func(_on: bool) -> void: pass,
		"bloom": func(on: bool) -> void: look.glow_enabled = on,
		"grading": func(on: bool) -> void: look.adjustment_enabled = on,
		"fog and beams": func(on: bool) -> void:
			look.fog_enabled = on
			look.volumetric_fog_enabled = on and not _air._fogs.is_empty()
			if beams:
				beams.visible = on,
	}
	if mirror:
		parts["mirror"] = func(on: bool) -> void:
			mirror.set_process(on)
			if not on:
				mirror.show_to(null)
	for word: String in words:
		if word.ends_with(".glb"):
			var own := map.get_node(^"Look") as Node3D
			var other := MapModel.new()
			other.add_child((load(word) as PackedScene).instantiate())
			map.add_child(other)
			other.global_transform = own.global_transform
			parts["shapes (new against old)"] = func(on: bool) -> void:
				own.visible = on
				other.visible = not on
			own.visible = true
			other.visible = false
	for title: String in parts:
		var sums := [0.0, 0.0]
		var most := -INF
		for spot: Vector3 in spots:
			_camera.look_at_from_position(spot + Vector3.UP * 1.7, Vector3(0, 3, 0))
			var here := [0.0, 0.0]
			for i: int in ROUNDS:
				for on: int in 2:
					parts[title].call(on == 1)
					here[on] += await _usual() / ROUNDS
			sums[0] += here[0] / spots.size()
			sums[1] += here[1] / spots.size()
			most = maxf(most, here[1] - here[0])
		print("%-26s %+.2f ms, most %+.2f  (%.2f to %.2f)" % [title, sums[1] - sums[0], most, sums[0], sums[1]])


func _crowd(map: Node, spots: Array[Vector3], net: Node) -> void:
	var words := OS.get_cmdline_user_args()
	var many := maxi(2, int(words[words.find("crowd") + 1]) if words.size() > words.find("crowd") + 1 else 11)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i: int in many:
		_people.append(new_person(map, i, POSES["rifle"], net))
	for spot: Vector3 in spots:
		_camera.look_at_from_position(spot + Vector3.UP * 1.7, Vector3(0, 1.5, 0))
		var ahead := -_camera.global_basis.z * Vector3(1, 0, 1)
		for i: int in many:
			var one := _people[i] as Player
			one.global_position = spot + ahead.rotated(Vector3.UP, deg_to_rad(lerpf(-36.0, 36.0, i / float(many - 1)))) * (3.0 + i % 4 * 3.0)
		for i: int in 20:
			for one: Node3D in _people:
				hold(one as Player, POSES["rifle"], i)
			await physics_frame
		var times := await _frames(1200000)
		var view := root.get_viewport_rid()
		if _air.get("_mirror"):
			var small: RID = _air.get("_mirror").picture.get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(small, true)
			await _frames(100000)
			print("   mirror: %d draw calls, %dk triangles, graphics card %.2f ms, processor %.2f ms; main %d + %d shadow draw calls" % [
					RenderingServer.viewport_get_render_info(small, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
					RenderingServer.viewport_get_render_info(small, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
					RenderingServer.viewport_get_measured_render_time_gpu(small), RenderingServer.viewport_get_measured_render_time_cpu(small),
					RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
					RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		print("%s: %.0f fps, slowest 1%% %.0f  | main picture: graphics card %.2f ms, processor %.2f ms, scripts %.2f ms, physics step %.2f ms" % [spot.snapped(Vector3.ONE * 0.1), 1000.0 / times[times.size() / 2], 1000.0 / times[int(times.size() * 0.99)],
				RenderingServer.viewport_get_measured_render_time_gpu(view), RenderingServer.viewport_get_measured_render_time_cpu(view),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])


func _usual() -> float:
	for i: int in 8:
		await process_frame
	var times := await _frames(STEP)
	return times[times.size() / 2]


func _frames(long: int) -> Array[float]:
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	var end := last + long
	while last < end:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	return times
