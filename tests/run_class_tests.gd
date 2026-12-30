extends GameTest
## Checks that a class without a move cannot use it, and that the rest still works.
## Groups: moves switching loadouts maps

const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const SWAP: int = InputCommand.Action.SWAP_KIT
const ARENA: String = "res://world/arena.tscn"
const NEW: String = "res://classes/new_class.tres"
const ORIGINAL: String = "res://classes/original.tres"


func _groups() -> Dictionary[String, Callable]:
	return {"moves": _moves, "switching": _switching, "loadouts": _loadouts, "maps": _maps}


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
		_steps(20, NONE)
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
		_check("%s: dash is %s" % [title, has], _state("Dash") == has, _player.motor.state_name())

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
	_steps(20, NONE)
	var pulling := _state("Grapple")
	_use(NEW)
	_step(NONE)
	_check("changing class ends a grapple", pulling and not _state("Grapple") and _player.abilities.data.harpoon == AbilityData.Harpoon.STOWED, _player.motor.state_name())


func _maps() -> void:
	_clear()
	_world = (load(ARENA) as PackedScene).instantiate()
	root.add_child(_world)
	await physics_frame
	_player = _world.get_node(^"TestRig/Player")
	_check("the game starts with the original class", _player.abilities.mobility.wall_run and _player.weapons.rifle is not Shotgun, _player.abilities.mobility.display_name)
	# Every card on the class screen leads to its own weapon and moves.
	for i: int in [2, 1, 3, 0, 2, 3, 0]:
		Classes.chosen = i
		await _wait_ticks(60)
		var wanted: Dictionary = Classes.ALL[i]
		var data := _player.weapons.data
		_check("%s card" % wanted.name, data.kit == wanted.kit and _player.weapons.rifle is Shotgun == (i == 2)
				and _player.abilities.mobility == Classes.LOADOUTS[wanted.loadout]
				and data.ammo == _player.weapons.gun().tuning.magazine_size, "%s, %d loaded" % [_player.weapons.kit_name(), data.ammo])
	Classes.chosen = 2
	await _wait_ticks(60)
	_world.get_node(^"TestRig")._reload_tuning()
	_check("reloading tuning keeps the class", _player.weapons.rifle is Shotgun and _player.abilities.mobility.satchels, _player.abilities.mobility.display_name)
	_player.respawn()
	await _wait_ticks(5)
	_check("respawning keeps the class", _player.weapons.rifle is Shotgun and _player.weapons.data.ammo == 6, _player.weapons.data.ammo)
	Classes.chosen = -1


func _wait_ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _loadouts() -> void:
	await _flat_world()
	for case: Array in [[InputCommand.Action.TAKE_BOW, WeaponHolder.Kit.BOW], [InputCommand.Action.TAKE_LAUNCHER, WeaponHolder.Kit.LAUNCHER],
			[InputCommand.Action.TAKE_SWORD, WeaponHolder.Kit.SWORD]]:
		_use(ORIGINAL)
		_step(NONE, case[0])
		_steps(25, NONE)
		_check("original takes out the %s" % _player.weapons.kit_name(), _player.weapons.data.kit == case[1], _player.weapons.kit_name())
		_use(NEW)
		_check("the new class puts it away", _player.weapons.data.kit == WeaponHolder.Kit.GUN, _player.weapons.kit_name())
		_steps(25, NONE)
		_step(NONE, case[0])
		_check("and cannot take it out", _player.weapons.data.kit == WeaponHolder.Kit.GUN, _player.weapons.kit_name())
	_use(ORIGINAL)
	_step(NONE, InputCommand.Action.TAKE_SNIPER)
	_steps(25, NONE)
	_check("only classes with a sniper rifle can take it out", _player.weapons.data.kit == WeaponHolder.Kit.GUN, _player.weapons.kit_name())
	_use(NEW)
	_step(NONE, SWAP)
	_steps(25, NONE)
	_check("swap goes to the sniper rifle", _player.weapons.data.kit == WeaponHolder.Kit.SNIPER, _player.weapons.kit_name())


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
