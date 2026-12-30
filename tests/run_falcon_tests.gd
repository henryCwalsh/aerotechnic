extends GameTest
## Checks the updraft and the grapple that throws you above its target.
## Groups: updraft throw ways loadout chaos

const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const CLASS: String = "res://classes/falcon.tres"


func _groups() -> Dictionary[String, Callable]:
	return {"updraft": _updraft, "throw": _throw, "ways": _ways, "loadout": _loadout, "chaos": _chaos}


func _become() -> void:
	_player.set_class(load(CLASS))
	_steps(30, NONE)


func _data() -> AbilityData:
	return _player.abilities.data


## Highest point of the feet until landing, waiting for the harpoon first.
func _fly(move: Vector2 = NONE, pitch: float = 0.0) -> float:
	var top := _player.global_position.y
	var flew := false
	for i: int in 400:
		_step(move, 0, 0.0, pitch)
		top = maxf(top, _player.global_position.y)
		flew = flew or not _player.motor.data.grounded
		if flew and _player.motor.data.grounded:
			break
	return top


func _updraft() -> void:
	await _flat_world()
	_become()
	_steps(40, FORWARD)
	var running := _speed()
	_step(NONE, DASH)
	_check("goes straight up, even from a run", running > 7.0 and _speed() < 0.01 and _player.motor.data.velocity.y > 15.0, _player.motor.data.velocity)
	_steps(5, NONE)
	_data().updraft_cooldown_ticks = 0
	var rising := _player.motor.data.velocity.y
	_step(NONE, DASH)
	_check("does nothing in the air", _player.motor.data.velocity.y < rising and _data().updraft_cooldown_ticks == 0, _player.motor.data.velocity.y)
	var top := _fly()
	_check("8 m high", absf(top - 8.0) < 0.15, "%.2f m" % top)
	_step(NONE, DASH)
	_fly()
	_steps(5, NONE)
	_step(NONE, DASH)
	_check("then recharges", _player.motor.data.grounded and _data().updraft_cooldown_ticks > 0, _data().updraft_cooldown_ticks)
	var ticks := 0
	while _data().updraft_cooldown_ticks > 0 and ticks < 600:
		_step(NONE)
		ticks += 1
	_step(NONE, DASH)
	_check("and works again", _state("Air"), "%d ticks later" % ticks)


## A ledge ahead, hooked just under its top.
func _throw() -> void:
	for case: Array in [[4.0, 8.0], [8.0, 10.0], [12.0, 9.0]]:
		var height: float = case[0]
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)),
				_box(Vector3(0, 0, -case[1] - 10.0), Vector3(20, height, 20))], Vector3(0, 0.02, 0))
		_become()
		var pitch := atan2(height - 0.2 - _player.motor.eye_position().y, case[1])
		var throws := [0]
		_player.abilities.grapple_thrown.connect(func() -> void: throws[0] += 1)
		_step(FORWARD, GRAPPLE, 0.0, pitch)
		var top := _fly(FORWARD, pitch)
		_steps(60, NONE)
		_check("%d m ledge: thrown well above it" % height, throws[0] == 1 and top > height + 3.0 and top < height + 4.5, "%.2f m, %d throws" % [top, throws[0]])
		_check("and lands on top", absf(_player.global_position.y - height) < 0.05, _player.global_position)


func _ways() -> void:
	await _range(12.0)
	_become()
	_steps(5, NONE)
	_step(NONE, GRAPPLE, 0.0, -0.05)
	var top := _fly(NONE, -0.05)
	_check("hooking an enemy throws you over them", top > 3.5, "%.2f m" % top)

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -20), Vector3(20, 10, 1))], Vector3(0, 0.02, 0))
	_become()
	_step(NONE, GRAPPLE, 0.0, 0.3)
	_steps(20, NONE)
	var pulled := _state("Grapple")
	_step(NONE, JUMP)
	_check("jump still lets go early, with no throw", pulled and _state("Air") and _player.motor.data.velocity.y < 14.1, _player.motor.data.velocity)

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -20), Vector3(20, 10, 1))], Vector3(0, 0.02, 0))
	_player.set_class(load("res://classes/original.tres"))
	_step(NONE, InputCommand.Action.TAKE_SWORD)
	_steps(30, NONE)
	var throws := [0]
	_player.abilities.grapple_thrown.connect(func() -> void: throws[0] += 1)
	_step(NONE, GRAPPLE, 0.0, 0.3)
	_steps(120, NONE)
	_check("the katana's grapple is unchanged", throws[0] == 0, throws[0])


func _loadout() -> void:
	await _range(30.0)
	_become()
	_check("carries only the sniper rifle", _player.weapons.data.kit == WeaponHolder.Kit.SNIPER and _player.weapons.data.ammo == 5, _player.weapons.kit_name())
	for button: int in [InputCommand.Action.SWAP_KIT, InputCommand.Action.TAKE_GUN, InputCommand.Action.TAKE_SWORD]:
		_step(NONE, button)
		_steps(25, NONE)
	_check("and nothing else", _player.weapons.data.kit == WeaponHolder.Kit.SNIPER, _player.weapons.kit_name())
	_steps(20, NONE, AIM)
	_step(NONE, AIM | FIRE, 0.0, -0.02)
	_check("the same 100 damage", _shots.size() == 1 and _shots[0].damage == 100.0, _shots.size())


func _chaos() -> void:
	for map: Array in [["res://world/arena.tscn", Vector2(26, 32), 9.0], ["res://world/movement_test_room.tscn", Vector2(40, 40), 7.0]]:
		for test_seed: int in 5:
			await _load_map(map[0], Vector3(0, 0.02, 29))
			_become()
			_chaos_run(map, test_seed, [JUMP, GRAPPLE], [CROUCH, FIRE, AIM, DASH])
