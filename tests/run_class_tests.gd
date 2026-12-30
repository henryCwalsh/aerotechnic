extends GameTest
## Checks that a class without a move cannot use it, and that the rest still works.
## Groups: moves switching maps

const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const SWAP: int = InputCommand.Action.SWAP_KIT
const ARENA: String = "res://world/arena.tscn"
const NEW: String = "res://classes/new_class.tres"
const ORIGINAL: String = "res://classes/original.tres"


func _groups() -> Dictionary[String, Callable]:
	return {"moves": _moves, "switching": _switching, "maps": _maps}


func _moves() -> void:
	for path: String in [ORIGINAL, NEW]:
		var has := path == ORIGINAL
		var title := path.get_file().get_basename()

		await _flat_world()
		_use(path)
		var start := _player.global_position
		_step(NONE, DASH)
		var moved := start.distance_to(_player.global_position)
		_check("%s: blink is %s" % [title, has], (moved > 5.0) == has, "%.2f m" % moved)

		await _wall_world()
		_use(path)
		_check("%s: wall run is %s" % [title, has], _try_wall_run() == has, _player.motor.state_name())

		await _wall_ahead()
		_use(path)
		_step(NONE, GRAPPLE)
		_check("%s: grapple is %s" % [title, has], _state("Grapple") == has, _player.motor.state_name())

		await _flat_world()
		_use(path)
		_steps(1, NONE, JUMP)
		_steps(15, NONE)
		_steps(5, NONE, JUMP)
		_check("%s: hover is %s" % [title, has], _state("Hover") == has, _player.motor.state_name())

		await _flat_world()
		_use(path)
		_draw_sword()
		_step(NONE, DASH)
		_check("%s: still dashes" % title, _state("Dash"), _player.motor.state_name())

		await _flat_world()
		_use(path)
		_steps(40, FORWARD)
		_steps(3, FORWARD, CROUCH)
		_check("%s: still slides" % title, _state("Slide"), _player.motor.state_name())


func _switching() -> void:
	await _wall_world()
	_use(ORIGINAL)
	_try_wall_run()
	_use(NEW)
	_step(FORWARD)
	_check("changing class ends a wall run", not _state("Wall Run"), _player.motor.state_name())
	await _wall_ahead()
	_use(ORIGINAL)
	_step(NONE, GRAPPLE)
	_use(NEW)
	_step(NONE)
	_check("changing class ends a grapple", not _state("Grapple"), _player.motor.state_name())


func _maps() -> void:
	_clear()
	_world = (load(ARENA) as PackedScene).instantiate()
	root.add_child(_world)
	await physics_frame
	var rig := _world.get_node(^"TestRig")
	_player = rig.get_node(^"Player")
	_check("maps start with the new class", not _player.abilities.mobility.wall_run, _player.abilities.mobility.display_name)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	key.pressed = true
	rig._unhandled_input(key)
	_check("V changes to the original class", _player.abilities.mobility.wall_run, _player.abilities.mobility.display_name)
	rig._reload_tuning()
	_check("reloading tuning keeps the class", _player.abilities.mobility.wall_run, _player.abilities.mobility.display_name)
	rig._unhandled_input(key)
	_check("V goes back again", not _player.abilities.mobility.wall_run, _player.abilities.mobility.display_name)


func _use(path: String) -> void:
	_player.set_class(load(path))


func _draw_sword() -> void:
	_step(NONE, SWAP)
	_steps(25, NONE)


func _wall_world() -> void:
	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)),
			_box(Vector3(1.1, 0, -40), Vector3(1, 8, 100))], Vector3(0, 0.02, 0))
	_draw_sword()


func _wall_ahead() -> void:
	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)),
			_box(Vector3(0, 0, -15), Vector3(20, 10, 1))], Vector3(0, 0.02, 0))
	_draw_sword()


func _try_wall_run() -> bool:
	_steps(15, FORWARD)
	_step(FORWARD, JUMP)
	for i: int in 60:
		_step(FORWARD)
		if _state("Wall Run"):
			return true
	return false
