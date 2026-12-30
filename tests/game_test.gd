class_name GameTest
extends SceneTree
## Shared helpers: small worlds, scripted input and pass/fail checks.
## Run a test script from the project folder, with group names or none for all:
##   godot --headless --path . -s tests/run_movement_tests.gd -- basics slide

const JUMP: int = InputCommand.Action.JUMP
const CROUCH: int = InputCommand.Action.CROUCH
const FORWARD: Vector2 = Vector2(0, 1)
const NONE: Vector2 = Vector2.ZERO

var _world: Node3D
var _player: Player
var _failures: int = 0
var _shots: Array[ShotResult] = []


func _initialize() -> void:
	_run.call_deferred()


## Overridden by each test script: group name to test function.
func _groups() -> Dictionary[String, Callable]:
	return {}


func _run() -> void:
	var groups := _groups()
	var wanted := OS.get_cmdline_user_args()
	for group: String in groups:
		if wanted.is_empty() or wanted.has(group):
			await groups[group].call()
	_clear()
	await process_frame
	print("FAILED: %d" % _failures if _failures else "ALL PASSED")
	quit(1 if _failures else 0)


# --- Helpers ---

func _check(title: String, passed: bool, detail: Variant) -> void:
	if not passed:
		_failures += 1
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", title, detail])


func _speed() -> float:
	return MovementMotor.flatten(_player.motor.data.velocity).length()


func _state(state: String) -> bool:
	return _player.motor.state_name() == state


func _step(move: Vector2, buttons: int = 0, yaw: float = 0.0, pitch: float = 0.0) -> void:
	var command := InputCommand.new()
	command.move = move
	command.buttons = buttons
	command.yaw = yaw
	command.pitch = pitch
	command.tick = _player.current_tick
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


func _load_map(path: String, at: Vector3) -> void:
	_clear()
	_world = (load(path) as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	_player.set_physics_process(false)
	await physics_frame
	await physics_frame
	_player.motor.teleport(at)
	_steps(3, NONE)


## Flat floor with one stationary dummy straight ahead.
func _range(distance: float, extra: Array[GrayboxBlock] = []) -> void:
	var blocks: Array[GrayboxBlock] = [_box(Vector3(0, -1, 0), Vector3(200, 1, 200))]
	blocks.append_array(extra)
	await _new_world(blocks, Vector3(0, 0.02, 0))
	var dummy := (load("res://world/target_dummy.tscn") as PackedScene).instantiate() as TargetDummy
	dummy.name = "Dummy"
	dummy.position = Vector3(0, 0.01, -distance)
	_world.add_child(dummy)
	dummy.set_physics_process(false)
	await physics_frame
	await physics_frame
	_shots = []
	_player.weapons.fired.connect(func(shot: ShotResult) -> void: _shots.append(shot))
	_steps(5, NONE)


func _dummy() -> TargetDummy:
	return _world.get_node(^"Dummy")


## Steps any player, for tests with more than one.
func _drive(player: Player, move: Vector2, buttons: int, yaw: float, pitch: float = 0.0) -> void:
	var command := InputCommand.new()
	command.tick = player.current_tick
	command.move = move
	command.buttons = buttons
	command.yaw = yaw
	command.pitch = pitch
	player.simulate_tick(command)
