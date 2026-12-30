extends GameTest
## Plays scripted input through the real player and checks movement.
## Groups: basics slide mantle routes room arena


func _groups() -> Dictionary[String, Callable]:
	return {
		"basics": _basics, "slide": _slide, "mantle": _mantle, "bunnyhop": _bunny_hop, "routes": _routes,
		"room": _random_play.bind("res://world/movement_test_room.tscn", Vector2(40, 40)),
		"arena": _random_play.bind("res://world/arena.tscn", Vector2(26, 32))}


func _basics() -> void:
	await _flat_world()
	var ticks := 0
	while _speed() < 7.99 and ticks < 60:
		_step(FORWARD)
		ticks += 1
	_check("reaches run speed", ticks <= 8, "%d ticks" % ticks)
	_steps(60, FORWARD)
	_check("holds run speed", absf(_speed() - 8.0) < 0.01, _speed())
	_steps(12, NONE)
	_check("stops", _speed() < 0.01, _speed())

	var floor_y := _player.global_position.y
	var top := 0.0
	_step(NONE, JUMP)
	for i: int in 60:
		_step(NONE, JUMP)
		top = maxf(top, _player.global_position.y - floor_y)
	_check("jump height", absf(top - 1.2) < 0.02, top)
	_check("holding jump does not repeat", _state("Ground"), _player.motor.state_name())

	_steps(20, FORWARD)
	_step(FORWARD, JUMP)
	_steps(20, Vector2(1, 0))
	_check("air control turns", _player.motor.data.velocity.x > 4.0, _player.motor.data.velocity)
	_check("air control adds no speed", _speed() <= 8.01, _speed())

	for press_early: int in [4, 10]:
		await _flat_world()
		_step(NONE, JUMP)
		var air := 0
		while _state("Air"):
			_step(NONE)
			air += 1
		_step(NONE, JUMP)
		_steps(air - press_early, NONE)
		_step(NONE, JUMP)
		_steps(press_early + 3, NONE)
		var jumped := _player.motor.data.velocity.y > 0.0
		_check("jump buffered %d ticks early -> %s" % [press_early, press_early == 4],
				jumped == (press_early == 4), jumped)

	for late: int in [1, 5, 9]:
		await _new_world([_box(Vector3(0, 0, 0), Vector3(6, 3, 6)), _box(Vector3(0, -1, 0), Vector3(90, 1, 90))], Vector3(0, 3.02, 0))
		_steps(3, NONE)
		while not _state("Air"):
			_step(FORWARD)
		_steps(late, FORWARD)
		_step(FORWARD, JUMP)
		var jumped := _player.motor.data.velocity.y > 5.0
		_check("coyote jump %d ticks late -> %s" % [late, late < 6], jumped == (late < 6), jumped)

	# Up and down a 25 degree ramp at run speed.
	for uphill: bool in [true, false]:
		await _ramp_world(6.0, 12.87, uphill)
		_steps(20, FORWARD)
		var airborne := 0
		var slowest := 99.0
		for i: int in 60:
			_step(FORWARD)
			airborne += int(not _player.motor.data.grounded)
			slowest = minf(slowest, _player.motor.data.velocity.length())
		_check("ramp run stays grounded, uphill=%s" % uphill, airborne == 0, airborne)
		_check("ramp run keeps speed", slowest > 7.9, slowest)
	await _ramp_world(4.0, 3.13, true)
	_steps(120, FORWARD)
	_check("52 degree ramp blocks you", _player.global_position.y < 0.3, _player.global_position)

	# Running across floor seams must not catch.
	var tiles: Array[GrayboxBlock] = []
	for i: int in 30:
		tiles.append(_box(Vector3(0, -1, -i * 2.0), Vector3(4, 1, 2)))
	await _new_world(tiles, Vector3(0, 0.02, 0))
	_steps(20, FORWARD)
	var slowest_seam := 99.0
	for i: int in 200:
		_step(FORWARD)
		slowest_seam = minf(slowest_seam, _speed())
	_check("floor seams are smooth", slowest_seam > 7.99, slowest_seam)

	# Running diagonally into a wall slides along it.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -4), Vector3(60, 4, 1))], Vector3(0, 0.02, 0))
	_steps(90, Vector2(1, 1))
	_check("wall slides", _player.motor.data.velocity.x > 5.0, _player.motor.data.velocity)


## Every press from 20 ticks before landing to 12 after, with both weapons.
func _bunny_hop() -> void:
	for sword: bool in [false, true]:
		await _running(sword)
		_step(FORWARD, JUMP)
		var air := 0  # Ticks from the jump to the one before landing.
		_step(FORWARD)
		while not _player.motor.data.grounded:
			_step(FORWARD)
			air += 1
		var hops: Array[int] = []
		var hovers: Array[int] = []
		var nothing: Array[int] = []
		for offset: int in range(-20, 13):
			await _running(sword)
			var count := [0]
			_player.abilities.bunny_hopped.connect(func() -> void: count[0] += 1)
			var hovered := false
			_step(FORWARD, JUMP)
			for i: int in air + 20:
				_step(FORWARD, JUMP if i == air + offset else 0)
				hovered = hovered or _state("Hover")
			if count[0] == 1:
				hops.append(offset)
			elif hovered:
				hovers.append(offset)
			else:
				nothing.append(offset)
		_check("%s: hops from 7 ticks before landing to 6 after" % ["katana" if sword else "rifle"],
				hops == Array(range(-7, 7), TYPE_INT, &"", null), hops)
		if not sword:
			_check("an earlier press hovers, never nothing", hovers == Array(range(-20, -7), TYPE_INT, &"", null), hovers)

	await _running(true)
	_step(FORWARD, JUMP)
	var speeds: Array[float] = []
	for i: int in 9:
		speeds.append(snappedf(_hop_once(4), 0.01))
	_check("each hop adds 0.8 m/s", absf(speeds[0] - 8.8) < 0.02 and absf(speeds[3] - 11.2) < 0.02, speeds)
	_check("up to 13 m/s, however many", speeds[6] == 13.0 and speeds[8] == 13.0, speeds[8])
	while _state("Air"):
		_step(FORWARD)
	_steps(30, FORWARD)
	_check("missing one slows you like any running", _speed() < 10.3 and _speed() > 9.5, _speed())

	await _running(true)
	_step(FORWARD, JUMP)
	_hop_once(-4)
	_check("a late press gives the speed back", absf(_speed() - 8.8) < 0.02, _speed())

	await _running(true)
	_step(FORWARD, JUMP)
	_steps(200, FORWARD, JUMP)
	_check("holding space does not hop", _state("Ground") and _speed() < 8.01, _speed())

	await _running(true)
	_step(FORWARD, JUMP)
	_player.motor.data.velocity.z = -16.0
	_hop_once(3)
	_check("faster than the cap is kept, not raised", absf(_speed() - 16.0) < 0.05, _speed())

	await _flat_world()
	_step(NONE, JUMP)
	_hop_once(3, NONE)
	_check("jumping on the spot stays on the spot", _speed() < 0.01, _speed())

	# Turning back right after landing must not bring the old speed along.
	await _running(true)
	_step(FORWARD, JUMP)
	while not _player.motor.data.grounded:
		_step(FORWARD)
	_steps(5, Vector2(0, -1))
	_step(Vector2(0, -1), JUMP)
	_check("pulling back to stop is not a hop", _speed() < 3.0, _player.motor.data.velocity)

	await _running(true)
	_player.set_class(load("res://classes/new_class.tres"))
	_steps(30, FORWARD)
	var junkrat := [0]
	_player.abilities.bunny_hopped.connect(func() -> void: junkrat[0] += 1)
	_step(FORWARD, JUMP)
	_hop_once(3)
	_hop_once(-3)
	_check("not for Junkrat", junkrat[0] == 0 and _speed() < 8.01, _speed())


func _running(sword: bool) -> void:
	await _flat_world()
	if sword:
		_step(NONE, InputCommand.Action.TAKE_SWORD)
	_steps(30, FORWARD)


## Flies on and presses jump this many ticks before landing, or after if
## negative. Returns the speed just after the hop.
func _hop_once(early: int, move: Vector2 = FORWARD) -> float:
	while _player.motor.data.velocity.y > 0.0 or not _player.motor.is_floor_within(
			-_player.motor.data.velocity.y * early / 60.0 + 11.0 * early * early / 3600.0) and early > 0:
		_step(move)
	while early <= 0 and not _player.motor.data.grounded:
		_step(move)
	if early < 0:
		_steps(-early - 1, move)
	_step(move, JUMP)
	for i: int in 10:
		if _player.motor.data.velocity.y > 2.0:
			break
		_step(move)
	return _speed()


func _slide() -> void:
	await _flat_world()
	_steps(20, FORWARD)
	_steps(2, FORWARD, CROUCH)
	_check("slide starts with boost", _state("Slide") and _speed() > 10.5, _speed())
	var start := _player.global_position
	var ticks := 0
	while _state("Slide") and ticks < 300:
		_step(FORWARD, CROUCH)
		ticks += 1
	_check("flat slide ends in crouch", _state("Crouch"), "%.2f s, %.1f m" % [
		ticks / 60.0, start.distance_to(_player.global_position)])

	await _flat_world()
	_steps(20, FORWARD)
	_steps(3, FORWARD, CROUCH)
	_step(FORWARD, CROUCH | JUMP)
	var takeoff := _speed()
	while _state("Air"):
		_step(FORWARD, CROUCH)
	_check("slide jump keeps speed", _speed() > takeoff - 0.2 and takeoff > 10.0, "%.2f -> %.2f" % [takeoff, _speed()])
	_check("landing with crouch slides again", _state("Slide"), _player.motor.state_name())

	await _ramp_world(6.0, 12.87, false)
	_steps(15, FORWARD)
	while _player.global_position.y > 5.8:
		_step(FORWARD)
	_steps(2, FORWARD, CROUCH)
	var before := _player.motor.data.velocity.length()
	_steps(35, FORWARD, CROUCH)
	var after := _player.motor.data.velocity.length()
	_check("slide speeds up downhill", after > before + 1.5, "%.2f -> %.2f" % [before, after])
	_check("downhill slide stays grounded", _state("Slide"), _player.motor.state_name())

	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 1.3, -9), Vector3(6, 1.5, 6))], Vector3(0, 0.02, 0))
	_steps(20, FORWARD)
	_steps(20, FORWARD, CROUCH)
	_steps(20, NONE)
	_check("cannot stand under a low ceiling", _state("Crouch"), "%s %s" % [_player.motor.state_name(), _player.global_position])
	_steps(150, FORWARD)
	_check("stands after leaving it", _state("Ground"), _player.motor.state_name())


func _mantle() -> void:
	for height: float in [0.5, 1.0, 1.5, 2.0, 2.5, 3.2]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -8), Vector3(8, height, 8))], Vector3(0, 0.02, 0))
		_steps(18, FORWARD)
		var mantled := false
		var slowest := 99.0
		_step(FORWARD, JUMP)
		for i: int in 45:
			_step(FORWARD, _climb())
			mantled = mantled or _state("Mantle")
			if _player.global_position.y > height - 0.05:
				slowest = minf(slowest, _speed())
		var on_top := _player.global_position.y > height - 0.05
		_check("%.1f m ledge reachable -> %s" % [height, height < 3.0], on_top == (height < 3.0),
				"mantled=%s, slowest on top %.1f m/s" % [mantled, slowest])

	# Standing still against the wall, then jumping while holding forward.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -8), Vector3(8, 2.5, 8))], Vector3(0, 0.02, 0))
	_steps(60, FORWARD)
	_step(FORWARD, JUMP)
	for i: int in 60:
		_step(FORWARD, _climb())
	_check("mantle from a standstill at the wall", _player.global_position.y > 2.45, _player.global_position)

	# Holding forward is not enough, and looking at the ledge without it is.
	for run: int in 2:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -8), Vector3(8, 2.2, 8))], Vector3(0, 0.02, 0))
		_steps(60, FORWARD)
		_step(NONE, JUMP)
		for i: int in 60:
			_step(FORWARD if run == 0 else NONE, 0 if run == 0 else _climb())
		_check("forward alone does not climb" if run == 0 else "jump at a ledge climbs without forward",
				(_player.global_position.y > 2.1) == (run == 1), _player.global_position)
	# From the ground: one press for a ledge that a jump would not reach.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -8), Vector3(8, 1.5, 8))], Vector3(0, 0.02, 0))
	_steps(60, FORWARD)
	_step(NONE, JUMP)
	_check("one press climbs a chest-high ledge", _state("Mantle"), _player.motor.state_name())
	_steps(40, NONE)
	_check("and ends on top", absf(_player.global_position.y - 1.5) < 0.05, _player.global_position)

	# A ceiling right above the ledge leaves no room.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -8), Vector3(8, 2, 8)),
			_box(Vector3(0, 2.6, -8), Vector3(8, 1, 8))], Vector3(0, 0.02, 0))
	_steps(18, FORWARD)
	_step(FORWARD, JUMP)
	var tried := false
	for i: int in 60:
		_step(FORWARD, JUMP if i % 4 == 0 else 0)
		tried = tried or _state("Mantle")
	_check("no mantle into a tight gap", not tried, _player.global_position)

	# Restoring a saved state and replaying the same input must match exactly.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -8), Vector3(8, 2, 8))], Vector3(0, 0.02, 0))
	_steps(10, FORWARD)
	var saved := _player.motor.data.copy()
	var ends: Array[Vector3] = []
	for run: int in 2:
		_player.motor.restore(saved)
		_steps(8, FORWARD)
		_step(FORWARD, JUMP)
		_steps(50, FORWARD)
		_steps(40, Vector2(0.5, 1), CROUCH)
		ends.append(_player.global_position)
	_check("replay from saved state matches", ends[0].distance_to(ends[1]) < 0.0001, ends[0].distance_to(ends[1]))


## Checks that intended routes through the real maps work.
func _routes() -> void:
	var room := "res://world/movement_test_room.tscn"
	# Start on a gap platform, run (and maybe slide), then jump at its edge.
	await _route("4 m gap, running jump", room, Vector3(35, 2, 18), 0.0, 12.4, false, Vector3(35, 2, 4), true)
	await _route("6 m gap, running jump", room, Vector3(35, 2, 7), 0.0, 0.4, false, Vector3(35, 2, -10), true)
	await _route("8 m gap, running jump", room, Vector3(35, 2, -7), 0.0, -13.6, false, Vector3(35, 2, -26), false)
	await _route("8 m gap, slide jump", room, Vector3(35, 2, -7), 0.0, -13.6, true, Vector3(35, 2, -26), true)

	var arena := "res://world/arena.tscn"
	await _route("block A to house roof", arena, Vector3(-4, 2.4, 16.5), 0.0, 11.2, false, Vector3(-4, 3.6, 3), true)
	await _route("block B to house roof", arena, Vector3(4, 4.2, 13.5), 0.0, 10.2, false, Vector3(4, 3.6, 3), true)
	await _route("crate to block B", arena, Vector3(1.2, 1.6, 11.5), -90.0, 2.2, false, Vector3(6, 4.2, 11.5), true)
	await _route("ground to block A", arena, Vector3(-5, 0, 21), 0.0, 18.0, false, Vector3(-5, 2.4, 14), true)
	await _route("ground to alley middle", arena, Vector3(-22, 0, 8), 0.0, 4.5, false, Vector3(-22, 2.4, 0), true)
	await _route("wall-run gap, no wall run yet", arena, Vector3(-22, 2.4, 24), 0.0, 20.3, true, Vector3(-22, 2.4, 0), false)

	await _load_map(arena, Vector3(-9.5 - 5.0, 0.02, 0))
	_steps_facing(75, -90.0)
	_check("ramp to house roof", _player.global_position.y > 3.55, _player.global_position)

	await _load_map(arena, Vector3(25, 0.02, 31))
	var ticks := 0
	while _player.global_position.z > -31.0 and ticks < 900:
		_step(FORWARD)
		ticks += 1
	_check("open lane is clear end to end", ticks < 500, "%.1f s to run it" % (ticks / 60.0))


## Runs from start, jumps at the given edge, and checks where the player lands.
func _route(title: String, map: String, start: Vector3, yaw_degrees: float, edge: float,
		slide: bool, goal: Vector3, expected: bool) -> void:
	await _load_map(map, start + Vector3.UP * 0.02)
	var axis := Vector3.AXIS_Z if is_zero_approx(yaw_degrees) else Vector3.AXIS_X
	var yaw := deg_to_rad(yaw_degrees)
	var distance := absf(start[axis] - edge)
	for i: int in 180:
		var travelled := absf(_player.global_position[axis] - start[axis])
		if travelled >= distance:
			break
		# Slide only for the last stretch before the edge.
		_step(FORWARD, CROUCH if slide and distance - travelled < 1.5 else 0, yaw)
	_step(FORWARD, JUMP, yaw)
	var reached := false
	for i: int in 90:
		_step(FORWARD, _climb(yaw), yaw)
		var at := _player.global_position
		if _player.motor.data.grounded and absf(at.y - goal.y) < 0.1 and at.distance_to(goal) < 4.5:
			reached = true
			break
	_check("%s -> %s" % [title, "reachable" if expected else "not reachable"], reached == expected, _player.global_position)


func _steps_facing(count: int, yaw_degrees: float) -> void:
	for i: int in count:
		_step(FORWARD, 0, deg_to_rad(yaw_degrees))


## Random input on a real map: nothing may break or leave the map.
func _random_play(map: String, half_size: Vector2) -> void:
	for test_seed: int in 6:
		await _load_map(map, Vector3(0, 12, 0))
		var random := RandomNumberGenerator.new()
		random.seed = test_seed
		_player.motor.teleport(Vector3(
				random.randf_range(2 - half_size.x, half_size.x - 2), 11,
				random.randf_range(2 - half_size.y, half_size.y - 2)))
		var yaw := 0.0
		var move := FORWARD
		var buttons := 0
		var problem := ""
		var fastest := 0.0
		var seen: Dictionary[String, int] = {}
		for i: int in 6000:
			if i % 12 == 0:
				yaw += random.randf_range(-0.6, 0.6)
				move = FORWARD if random.randf() < 0.75 else Vector2(random.randf_range(-1, 1), random.randf_range(-1, 1))
				buttons = (JUMP if random.randf() < 0.35 else 0) | (CROUCH if random.randf() < 0.35 else 0)
			var before := _player.global_position
			_step(move, buttons, yaw)
			var at := _player.global_position
			seen[_player.motor.state_name()] = seen.get(_player.motor.state_name(), 0) + 1
			fastest = maxf(fastest, _speed())
			if not at.is_finite() or at.y < -0.05 or absf(at.x) > half_size.x or absf(at.z) > half_size.y:
				problem = "left the map at %s" % at
			elif at.distance_to(before) > 0.75:
				problem = "teleported %s -> %s" % [before, at]
			elif _is_stuck(at) and not _state("Mantle"):
				problem = "stuck inside a block at %s" % at
			if problem:
				problem += " (tick %d, %s)" % [i, _player.motor.state_name()]
				break
		_check("random play, seed %d" % test_seed, problem.is_empty(),
				problem if problem else "fastest %.1f m/s, %s" % [fastest, seen])
