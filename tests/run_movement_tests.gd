extends SceneTree
## Plays scripted input through the real player and checks the results.
## Run one group or all of them, from the project folder:
##   godot --headless --path . -s tests/run_movement_tests.gd -- basics slide mantle room

const JUMP: int = InputCommand.Action.JUMP
const CROUCH: int = InputCommand.Action.CROUCH
const FORWARD: Vector2 = Vector2(0, 1)
const NONE: Vector2 = Vector2.ZERO

var _world: Node3D
var _player: Player
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var groups: Dictionary[String, Callable] = {
		"basics": _basics, "slide": _slide, "mantle": _mantle, "room": _room}
	var wanted := OS.get_cmdline_user_args()
	for group: String in groups:
		if wanted.is_empty() or wanted.has(group):
			await groups[group].call()
	print("FAILED: %d" % _failures if _failures else "ALL PASSED")
	quit(1 if _failures else 0)


# --- Groups ---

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
			_step(FORWARD)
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
	_steps(60, FORWARD)
	_check("mantle from a standstill at the wall", _player.global_position.y > 2.45, _player.global_position)

	# A ceiling right above the ledge leaves no room.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -8), Vector3(8, 2, 8)),
			_box(Vector3(0, 2.6, -8), Vector3(8, 1, 8))], Vector3(0, 0.02, 0))
	_steps(18, FORWARD)
	_step(FORWARD, JUMP)
	var tried := false
	for i: int in 60:
		_step(FORWARD)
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


## Random play in the real test room: nothing may break or leave the map.
func _room() -> void:
	for test_seed: int in 6:
		_clear()
		_world = (load("res://world/movement_test_room.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_player = _world.get_node(^"Player")
		_player.set_physics_process(false)
		await physics_frame
		await physics_frame
		var random := RandomNumberGenerator.new()
		random.seed = test_seed
		_player.motor.teleport(Vector3(random.randf_range(-34, 34), 12, random.randf_range(-34, 34)))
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
			if not at.is_finite() or at.y < -0.05 or absf(at.x) > 40.0 or absf(at.z) > 40.0:
				problem = "left the map at %s" % at
			elif at.distance_to(before) > 0.75:
				problem = "teleported %s -> %s" % [before, at]
			elif not _player.motor.has_room(at + Vector3.UP * 0.02, _player.motor.data.body_height) and not _state("Mantle"):
				problem = "stuck inside a block at %s" % at
			if problem:
				problem += " (tick %d, %s)" % [i, _player.motor.state_name()]
				break
		_check("random play, seed %d" % test_seed, problem.is_empty(),
				problem if problem else "fastest %.1f m/s, %s" % [fastest, seen])


# --- Helpers ---

func _check(title: String, passed: bool, detail: Variant) -> void:
	if not passed:
		_failures += 1
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", title, detail])


func _speed() -> float:
	return MovementMotor.flatten(_player.motor.data.velocity).length()


func _state(state: String) -> bool:
	return _player.motor.state_name() == state


func _step(move: Vector2, buttons: int = 0, yaw: float = 0.0) -> void:
	var command := InputCommand.new()
	command.move = move
	command.buttons = buttons
	command.yaw = yaw
	_player.simulate_tick(command)


func _steps(count: int, move: Vector2, buttons: int = 0) -> void:
	for i: int in count:
		_step(move, buttons)


func _box(position: Vector3, size: Vector3) -> GrayboxBlock:
	var block := GrayboxBlock.new()
	block.position = position
	block.size = size
	return block


func _flat_world() -> void:
	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200))], Vector3(0, 0.02, 0))
	_steps(5, NONE)


## The ramp starts 3 m ahead of the player.
func _ramp_world(height: float, length: float, uphill: bool) -> void:
	var ramp := _box(Vector3(0, 0, -3.0 - length * 0.5), Vector3(8, height, length))
	ramp.kind = GrayboxBlock.Kind.RAMP
	var blocks: Array[GrayboxBlock] = [ramp, _box(Vector3(0, -1, 0), Vector3(200, 1, 200))]
	if not uphill:
		ramp.rotation.y = PI
		blocks.append(_box(Vector3(0, 0, 2), Vector3(8, height, 10)))
	await _new_world(blocks, Vector3(0, 0.02 if uphill else height + 0.02, 0))
	_steps(3, NONE)


func _new_world(blocks: Array[GrayboxBlock], spawn: Vector3) -> void:
	_clear()
	_world = Node3D.new()
	root.add_child(_world)
	for block: GrayboxBlock in blocks:
		_world.add_child(block)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate()
	_player.position = spawn
	_world.add_child(_player)
	_player.set_physics_process(false)
	await physics_frame
	await physics_frame


func _clear() -> void:
	if _world:
		_world.free()
		_world = null
