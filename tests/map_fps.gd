extends SceneTree
## Frames per second on a map at 1080p, from every spawn and some high places.
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 55 -Arguments "-s tests/map_fps.gd -- thornwick"
## Give "144" as well to hold it to that many and count the frames that come late.
## "rain" is for the map in the rain.
## Only counts if nothing else uses the graphics card meanwhile.


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	_go.call_deferred()


func _go() -> void:
	# Any earlier and the project's own window size replaces it.
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var words := OS.get_cmdline_user_args()
	var cap := 0
	for word: String in words.slice(1):
		cap = maxi(cap, int(word))
	Engine.max_fps = cap
	var net := root.get_node(^"Net")
	net.announce = false
	net.started = true
	net.weather = 1 if words.has("rain") else 0
	change_scene_to_file("res://world/%s.tscn" % words[0])
	for i: int in 60:
		await process_frame
	var camera := Camera3D.new()
	camera.far = 2000.0
	current_scene.add_child(camera)
	camera.make_current()
	var spots: Array[Vector3] = (current_scene.get_node(^"MatchPoints") as MatchPoints).spawns.duplicate()
	spots.append_array([Vector3(0, 14, 40), Vector3(24, 20, 0), Vector3(-26, 16, -20), Vector3(0, 30, 50)])
	var lows: Array[String] = []
	var worst := INF
	var late := 0
	var frames := 0
	for spot: Vector3 in spots:
		camera.look_at_from_position(spot + Vector3.UP * 1.7, Vector3(0, 5, 0))
		for i: int in 15:
			await process_frame
		var times: Array[float] = []
		var last := Time.get_ticks_usec()
		var end := last + 1300000
		while last < end:
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			frames += 1
			if cap and now - last > 1200000 / cap:
				late += 1
			last = now
		times.sort()
		var usual := 1000.0 / times[times.size() / 2]
		var slow := 1000.0 / times[int(times.size() * 0.99)]
		worst = minf(worst, slow)
		lows.append("%s: %.0f fps, slowest 1%% %.0f, %d draw calls, %dk triangles" % [spot.snapped(Vector3.ONE * 0.1), usual, slow,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	print("\n".join(lows))
	print("WORST %.0f fps" % worst)
	if cap:
		print("LATE by more than a fifth: %d of %d frames" % [late, frames])
	quit()
