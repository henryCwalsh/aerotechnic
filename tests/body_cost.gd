extends "res://tests/body_pictures.gd"
## What eight other players cost to draw, from near and far. Hidden:
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 55 -Arguments "-s tests/body_cost.gd"
## Everything is per player, with the empty world taken away. The sun's shadow
## counts too, and is most of it.

const HOW_MANY: int = 8
const FRAMES: int = 300


func _go() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var net := root.get_node(^"Net")
	net.set(&"announce", false)
	var world := _new_world()
	for i: int in HOW_MANY:
		var one := _new_person(world, i, POSES["rifle"], net)
		_people.append(one)
	for i: int in 40:
		for one: Node3D in _people:
			_hold(one as Player, POSES["rifle"], i)
		await physics_frame
		await process_frame
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_camera.fov = VIEW
	for distance: float in [2.0, 5.0, 10.0, 15.0, 30.0]:
		# In a row, all on screen and all about this far away.
		var ring := distance
		_camera.look_at_from_position(Vector3(0, EYE, 0), Vector3(0, 1.0, -distance))
		for i: int in HOW_MANY:
			var angle := deg_to_rad(lerpf(-38.0, 38.0, i / float(HOW_MANY - 1)))
			_people[i].global_position = Vector3(sin(angle) * ring, 0, -cos(angle) * ring)
			(_people[i] as Player).previous_position = _people[i].global_position
			(_people[i] as Player).motor.data.position = _people[i].global_position
		var with := await _measure(true)
		var without := await _measure(false)
		var line := "%4.0f m  per player:" % distance
		for i: int in 4:
			line += "  %s %d" % [["draws", "triangles", "shadow draws", "shadow triangles"][i], roundi((with[i] - without[i]) / HOW_MANY)]
		print(line, "  | all eight: gpu %.2f ms, cpu %.2f ms, whole frame %.2f ms" % [with[4] - without[4], with[5] - without[5], with[6] - without[6]])
	quit()


func _measure(shown: bool) -> Array[float]:
	for one: Node3D in _people:
		one.visible = shown
		one.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	var sums: Array[float] = [0, 0, 0, 0, 0, 0, 0]
	var view := root.get_viewport_rid()
	var since := 0
	for i: int in 20 + FRAMES:
		await process_frame
		if i < 20:
			since = Time.get_ticks_usec()
			continue
		var kinds: Array[int] = [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]
		for k: int in 2:
			sums[k * 2] += RenderingServer.viewport_get_render_info(view, kinds[k], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			sums[k * 2 + 1] += RenderingServer.viewport_get_render_info(view, kinds[k], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		sums[4] += RenderingServer.viewport_get_measured_render_time_gpu(view)
		sums[5] += RenderingServer.viewport_get_measured_render_time_cpu(view)
		sums[6] += (Time.get_ticks_usec() - since) / 1000.0
		since = Time.get_ticks_usec()
	for i: int in sums.size():
		sums[i] /= FRAMES
	return sums
