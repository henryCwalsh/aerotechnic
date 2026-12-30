extends GameTest
## Checks the updraft and the grapple you swing from.
## Groups: updraft swing ways reach blocks loadout chaos

const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const CLASS: String = "res://classes/falcon.tres"


func _groups() -> Dictionary[String, Callable]:
	return {"updraft": _updraft, "swing": _swing, "ways": _ways, "reach": _reach, "blocks": _blocks, "loadout": _loadout, "chaos": _chaos}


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


## A block hangs ahead. The swing must stay on the rope, pass under it and come
## out forward and faster, never touching the floor.
func _swing() -> void:
	for case: Array in [[9.0, 12.0, FORWARD], [9.0, 12.0, NONE], [9.0, 25.0, FORWARD], [14.0, 12.0, FORWARD], [6.0, 10.0, Vector2(1.0, 1.0)]]:
		var hook := Vector3(0, case[0], -case[1])
		await _new_world([_box(Vector3(0, -1, 0), Vector3(300, 1, 300)), _box(hook, Vector3(1.5, 1, 1.5))], Vector3(0, 0.02, 0))
		_become()
		_hook_block(hook, case[2])
		var longest := 0.0
		var lowest := INF
		var ticks := 0
		while _state("Grapple") and ticks < 300:
			var rope := (_player.global_position + Vector3.UP * 0.9).distance_to(_data().grapple_point)
			longest = maxf(longest, rope - _data().rope_length)
			if ticks > 30:
				lowest = minf(lowest, _player.global_position.y)
			_step(case[2])
			ticks += 1
		var velocity := _player.motor.data.velocity
		var label := "block %d m up, %d m away" % [case[0], case[1]]
		_check("%s: swings on the rope, clear of the floor" % label, _state("Air") and longest < 1.0 and lowest > 0.5, "%.2f m too long, %.2f m up" % [longest, lowest])
		_check("%s: comes out fast and forward" % label, MovementMotor.flatten(velocity).length() > 12.0 and velocity.y < MovementMotor.flatten(velocity).length(), velocity)
		if case[2].x == 0.0:
			_check("%s: past the block" % label, _player.global_position.z < hook.z - 1.5, _player.global_position)


func _hook_block(hook: Vector3, move: Vector2) -> void:
	var to_hook := hook + Vector3(0, 0.5, 0.75) - _player.motor.eye_position()
	_step(move, GRAPPLE, 0.0, atan2(to_hook.y, -to_hook.z))
	for i: int in 40:
		if _state("Grapple"):
			break
		_step(move)


func _ways() -> void:
	await _range(12.0)
	_become()
	_steps(5, NONE)
	_step(NONE, GRAPPLE, 0.0, -0.05)
	_steps(90, NONE)
	_check("hooking an enemy still pulls you to them", absf(_player.global_position.z) > 8.0, _player.global_position)

	var hook := Vector3(0, 9, -12)
	for button: int in [JUMP, GRAPPLE]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(hook, Vector3(1.5, 1, 1.5))], Vector3(0, 0.02, 0))
		_become()
		_hook_block(hook, FORWARD)
		_steps(35, FORWARD)
		var before := MovementMotor.flatten(_player.motor.data.velocity).length()
		_step(FORWARD, button)
		var velocity := _player.motor.data.velocity
		_check("%s lets go early and keeps the speed" % ("jump" if button == JUMP else "the grapple key"), _state("Air") and MovementMotor.flatten(velocity).length() >= before and velocity.y < 10.0, velocity)

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -20), Vector3(20, 10, 1))], Vector3(0, 0.02, 0))
	_become()
	_step(NONE, GRAPPLE, 0.0, 0.4)
	_steps(270, NONE)
	_check("hanging on a wall ends by itself", not _state("Grapple"), _player.motor.state_name())

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -5), Vector3(10, 3, 1)), _box(hook, Vector3(1.5, 1, 1.5))], Vector3(0, 0.02, 0))
	_become()
	_hook_block(hook, FORWARD)
	var over := 0
	for i: int in 200:
		_step(FORWARD)
		over += 1 if _state("Grapple") and _player.global_position.z < -6.0 else 0
	_check("swings up and over cover in the way", over > 0 and _player.global_position.z < hook.z - 5.0, "%d ticks, %s" % [over, _player.global_position])

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -20), Vector3(20, 10, 1))], Vector3(0, 0.02, 0))
	_player.set_class(load("res://classes/original.tres"))
	_step(NONE, InputCommand.Action.TAKE_SWORD)
	_steps(30, NONE)
	_step(NONE, GRAPPLE, 0.0, 0.3)
	_steps(40, NONE)
	_check("the katana's grapple still pulls straight in", _data().rope_length == 0.0 and _player.global_position.y > 2.0, _player.global_position)


## A wall 30 m away: beyond the katana, within reach for Falcon.
func _reach() -> void:
	for case: Array in [["res://classes/original.tres", false], [CLASS, true]]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -30.5), Vector3(20, 12, 1))], Vector3(0, 0.02, 0))
		_player.set_class(load(case[0]))
		_step(NONE, InputCommand.Action.TAKE_SWORD)
		_steps(30, NONE)
		_step(NONE, GRAPPLE, 0.0, 0.25)
		var ticks := 0
		while _data().harpoon == AbilityData.Harpoon.FLYING and ticks < 60:
			_step(NONE, 0, 0.0, 0.25)
			ticks += 1
		_check("%s reaches 30 m: %s" % [_player.abilities.mobility.display_name, case[1]], (_data().grapple_cooldown_ticks > 0) == case[1], _data().harpoon)
		if case[1]:
			_check("ready again 1 s after the shot", ticks + _data().grapple_cooldown_ticks <= 62, ticks + _data().grapple_cooldown_ticks)
	for held: int in [0, JUMP]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -20), Vector3(20, 10, 1))], Vector3(0, 0.02, 0))
		_become()
		var hops := [0]
		_player.abilities.hopped.connect(func() -> void: hops[0] += 1)
		_step(NONE, GRAPPLE, 0.0, 0.2)
		_steps(15, NONE)
		for i: int in 400:
			_step(NONE, held if not _state("Grapple") else 0)
		_check("one hop after a grapple, if jump is held", hops[0] == (1 if held else 0), hops[0])


## Every floating block hangs free and can be hooked from somewhere on the floor.
func _blocks() -> void:
	for path: String in ["res://world/arena.tscn", "res://world/movement_test_room.tscn"]:
		await _load_map(path, Vector3(0, 0.02, 29))
		_become()
		var space := _player.get_world_3d().direct_space_state
		var blocks := _world.find_children("Float*", "StaticBody3D", true, false)
		var bad: Array = []
		for block: GrayboxBlock in blocks:
			var middle := block.global_position + Vector3.UP * 0.5
			var shape := BoxShape3D.new()
			shape.size = Vector3(3.5, 3.0, 3.5)
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = shape
			query.transform.origin = middle
			query.collision_mask = MovementMotor.WORLD_MASK
			query.exclude = [block.get_rid()]
			var seen := false
			for x: int in range(-24, 25, 4):
				for z: int in range(-30, 31, 4):
					var from := Vector3(x, 1.6, z)
					if from.distance_to(middle) > 30.0:
						continue
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, middle, MovementMotor.WORLD_MASK))
					seen = seen or (not hit.is_empty() and hit.collider == block)
			if not seen or not space.intersect_shape(query, 1).is_empty():
				bad.append(block.name)
		_check("%s: %d floating blocks hang free and in reach" % [path.get_file(), blocks.size()], blocks.size() >= 8 and bad.is_empty(), bad)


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
