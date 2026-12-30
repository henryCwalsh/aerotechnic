extends GameTest
## Checks the updraft and the grapple that builds speed.
## Groups: updraft pull chain aim ways reach blocks sky loadout chaos

const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const CLASS: String = "res://classes/falcon.tres"


func _groups() -> Dictionary[String, Callable]:
	return {"updraft": _updraft, "pull": _pull, "chain": _chain, "aim": _aim, "ways": _ways, "reach": _reach, "blocks": _blocks, "sky": _sky, "loadout": _loadout, "chaos": _chaos}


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


## A block hangs ahead. The pull must go past it and lose nothing.
func _pull() -> void:
	for case: Array in [[9.0, 12.0, FORWARD], [9.0, 12.0, NONE], [9.0, 25.0, FORWARD], [14.0, 8.0, FORWARD], [4.0, 15.0, FORWARD]]:
		var hook := Vector3(0, case[0], -case[1])
		await _new_world([_box(Vector3(0, -1, 0), Vector3(300, 1, 300)), _box(hook, Vector3(1.5, 1, 1.5))], Vector3(0, 0.02, 0))
		_become()
		_hook_block(hook, case[2])
		var ticks := 0
		while _state("Grapple") and ticks < 200:
			_step(case[2])
			ticks += 1
		_steps(5, case[2])
		var velocity := _player.motor.data.velocity
		var flat := MovementMotor.flatten(velocity).length()
		var label := "block %d m up, %d m away" % [case[0], case[1]]
		_check("%s: pulled past it at speed" % label, ticks < 90 and _player.global_position.z < hook.z and flat > 14.0, "%d ticks, %s" % [ticks, velocity])
		_check("%s: no launch upward" % label, velocity.y < 9.1, velocity.y)


## Hook after hook, each must be faster than the last until the limit.
func _chain() -> void:
	var blocks: Array[GrayboxBlock] = [_box(Vector3(0, -1, 0), Vector3(600, 1, 600))]
	for i: int in 10:
		blocks.append(_box(Vector3(0, 8, -14 - 22 * i), Vector3(1.5, 1, 1.5)))
	await _new_world(blocks, Vector3(0, 0.02, 0))
	_become()
	var speeds: Array[float] = []
	var pulling := false
	for i: int in 500:
		var eye := _player.motor.eye_position()
		var next := 0
		while next < 9 and -13.25 - 22 * next > eye.z - 6.0:
			next += 1
		var pitch := atan2(8.5 - eye.y, eye.z + 13.25 + 22 * next)
		var ready := _data().harpoon == AbilityData.Harpoon.STOWED and not pulling and i % 2 == 0
		_step(FORWARD, GRAPPLE if ready else 0, 0.0, pitch)
		if pulling and not _state("Grapple"):
			speeds.append(snappedf(_player.motor.data.velocity.length(), 0.1))
			if speeds.size() == 6:
				break
		pulling = _state("Grapple")
	var rising := speeds.size() == 6
	for i: int in range(1, speeds.size()):
		rising = rising and (speeds[i] > speeds[i - 1] + 2.0 or speeds[i] > 38.0)
	_check("a chain of hooks keeps building speed", rising and speeds[-1] > 36.0 and speeds[-1] < 43.0, speeds)


## The crosshair is this many degrees off the block.
func _aim() -> void:
	var hook := Vector3(0, 9, -20)
	for case: Array in [[CLASS, 6.0, true], [CLASS, -9.0, true], [CLASS, 25.0, false], ["res://classes/original.tres", 6.0, false]]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(hook, Vector3(1.5, 1, 1.5))], Vector3(0, 0.02, 0))
		_player.set_class(load(case[0]))
		_step(NONE, InputCommand.Action.TAKE_SWORD)
		_steps(30, NONE)
		_step(NONE, GRAPPLE, deg_to_rad(case[1]), 0.4)
		var hooked := false
		for i: int in 60:
			_step(NONE)
			hooked = hooked or _state("Grapple")
		_check("%s, %d degrees off a block: hooks it %s" % [_player.abilities.mobility.display_name, case[1], case[2]], hooked == case[2], _data().grapple_point)

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 5, -20), Vector3(1.5, 1, 1.5))], Vector3(0, 0.02, 0))
	_become()
	_step(NONE, GRAPPLE)
	_steps(30, NONE)
	_check("aim help prefers a block to the nearer floor", _data().grapple_point.y > 4.9, _data().grapple_point)

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -20), Vector3(40, 12, 1)), _box(Vector3(1, 3, -6), Vector3(1, 1, 1))], Vector3(0, 0.02, 0))
	_become()
	var straight := _player.abilities.find_grapple_target(0.0, 0.3)
	_step(NONE, GRAPPLE, 0.0, 0.3)
	_steps(20, NONE)
	_check("aiming at something hooks exactly that", _data().grapple_point.distance_to(straight.point) < 0.05, _data().grapple_point)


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
		_steps(15, FORWARD)
		var before := MovementMotor.flatten(_player.motor.data.velocity).length()
		_step(FORWARD, button)
		var velocity := _player.motor.data.velocity
		_check("%s lets go early and keeps the speed" % ("jump" if button == JUMP else "the grapple key"), _state("Air") and MovementMotor.flatten(velocity).length() >= before and velocity.y < 10.0, velocity)

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -20), Vector3(20, 10, 1))], Vector3(0, 0.02, 0))
	_become()
	_step(NONE, GRAPPLE, 0.0, 0.4)
	_steps(270, NONE)
	_check("the pull ends at a wall", not _state("Grapple"), _player.motor.state_name())

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -20), Vector3(20, 10, 1))], Vector3(0, 0.02, 0))
	_player.set_class(load("res://classes/original.tres"))
	_step(NONE, InputCommand.Action.TAKE_SWORD)
	_steps(30, NONE)
	_step(NONE, GRAPPLE, 0.0, 0.3)
	_steps(40, NONE)
	_check("the katana's grapple still pulls straight in", _data().pull_speed == 0.0 and _player.global_position.y > 2.0, _player.global_position)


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
			_check("ready again 0.2 s after the shot, once hooked", _data().grapple_cooldown_ticks <= 12, _data().grapple_cooldown_ticks)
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


## The floating blocks hang high and far apart, but each can be hooked from the
## floor and from another one, and there is one in reach nearly everywhere.
func _blocks() -> void:
	for map: Array in [["res://world/arena.tscn", Vector2i(24, 30)], ["res://world/movement_test_room.tscn", Vector2i(38, 38)]]:
		await _load_map(map[0], Vector3(0, 0.02, 29))
		_become()
		var reach := _player.abilities.grapple_range() - 1.0
		var blocks := _world.find_children("Float*", "GrayboxBlock", true, false).filter(func(block: Node) -> bool: return block.name != &"Floor")
		var middles: Array[Vector3] = []
		for block: Node3D in blocks:
			middles.append(block.global_position + Vector3.UP * 0.5)
		var from_floor := {}
		var spots := 0
		var covered := 0
		for x: int in range(-map[1].x, map[1].x + 1, 4):
			for z: int in range(-map[1].y, map[1].y + 1, 4):
				var from := Vector3(x, 1.6, z)
				var any := false
				for i: int in blocks.size():
					if from.distance_to(middles[i]) < reach and _sees(from, middles[i], blocks[i]):
						from_floor[i] = true
						any = true
				spots += 1
				covered += 1 if any else 0
		var closest := INF
		var farthest_neighbour := 0.0
		for a: Vector3 in middles:
			var next := INF
			for b: Vector3 in middles:
				if a != b:
					next = minf(next, a.distance_to(b))
			closest = minf(closest, next)
			farthest_neighbour = maxf(farthest_neighbour, next)
		var label := (map[0] as String).get_file()
		_check("%s: every floating block can be hooked from the floor" % label, blocks.size() >= 8 and from_floor.size() == blocks.size(), "%d of %d" % [from_floor.size(), blocks.size()])
		_check("%s: far apart, but in reach of each other" % label, closest > 16.0 and farthest_neighbour < reach, "%.1f to %.1f m" % [closest, farthest_neighbour])
		_check("%s: one is in reach nearly everywhere" % label, covered >= spots * 0.85, "%d of %d spots" % [covered, spots])


func _sees(from: Vector3, to: Vector3, block: Node) -> bool:
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, MovementMotor.WORLD_MASK))
	return not hit.is_empty() and hit.collider == block


## Flying over the outer wall at full speed.
func _sky() -> void:
	for map: Array in [["res://world/arena.tscn", Vector2(27, 33)], ["res://world/movement_test_room.tscn", Vector2(41, 41)]]:
		await _load_map(map[0], Vector3(0, 0.02, 29))
		_become()
		var out: Array = []
		for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			_player.motor.teleport(Vector3(0, 32, 0))
			_player.motor.data.velocity = way * 40.0
			_steps(100, NONE)
			var at := _player.global_position
			if absf(at.x) > map[1].x or absf(at.z) > map[1].y or at.y < -0.05:
				out.append(at)
		var from := Vector3(0, 32, 0)
		var hit := _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.RIGHT * 60.0, Hitscan.HIT_MASK))
		_check("%s: nobody flies out, but shots do" % (map[0] as String).get_file(), out.is_empty() and hit.is_empty(), out)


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
