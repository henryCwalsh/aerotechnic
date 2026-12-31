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
	_check("the game starts with the original class", _player.abilities.mobility.wall_run and _player.weapons.holds_rifle(), _player.abilities.mobility.display_name)
	var build := AvatarBuild.new()
	build.kits = Loadouts.saved()
	_player.use_build(build)
	Classes.picked = true
	await _wait_ticks(60)
	_check("with weapons picked they play their own build", _player.is_avatar() and _player.weapons.allowed_kits() == Loadouts.DEFAULT + [WeaponHolder.Kit.PEN], _player.weapons.allowed_kits())
	_world.get_node(^"TestRig")._reload_tuning()
	_check("reloading tuning keeps it", _player.is_avatar() and _player.motor.tuning.bunny_hop_speed_cap == 22.0, _player.motor.tuning.bunny_hop_speed_cap)
	_player.respawn()
	await _wait_ticks(5)
	_check("respawning keeps it", _player.is_avatar() and _player.weapons.data.ammo == _player.weapons.gun().tuning.magazine_size, _player.weapons.data.ammo)
	Classes.picked = false
	# Starting from an old class plays with that class's numbers.
	for title: String in {"Rifle": 4, "Katana": 5, "Junkrat": 1, "Falcon": 2}:
		var old := Classes.LOADOUTS[{"Rifle": 4, "Katana": 5, "Junkrat": 1, "Falcon": 2}[title]]
		build = AvatarPresets.make(title)
		var same := [&"grapple", &"blink", &"hover", &"satchels", &"wall_kick", &"updraft", &"fast_harpoon", &"bunny_hop", &"wall_run", &"speed_shot"].filter(
				func(move: StringName) -> bool: return build.switches[move] != old.get(move))
		_check("%s has the moves of the class" % title, same.is_empty(), same)
		_check("%s has its numbers" % title, build.numbers[&"movement/bunny_hop_speed_cap"] == 13.0 and build.numbers[&"updraft/updraft_cooldown"] == 5.0, "")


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
		_check("the new class puts it away", _player.weapons.data.kit == WeaponHolder.Kit.SNIPER_SHOTGUN, _player.weapons.kit_name())
		_steps(25, NONE)
		_step(NONE, case[0])
		_check("and cannot take it out", _player.weapons.data.kit == WeaponHolder.Kit.SNIPER_SHOTGUN, _player.weapons.kit_name())
	_use(ORIGINAL)
	_step(NONE, InputCommand.Action.TAKE_SNIPER)
	_steps(25, NONE)
	_check("only classes with a sniper rifle can take it out", _player.weapons.data.kit == WeaponHolder.Kit.GUN, _player.weapons.kit_name())
	_use(NEW)
	_step(NONE, SWAP)
	_steps(25, NONE)
	_check("swap goes to the sniper rifle", _player.weapons.data.kit == WeaponHolder.Kit.SNIPER, _player.weapons.kit_name())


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
