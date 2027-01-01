extends GameTest
## Checks dash, wall run and grapple.
## Groups: dash wallrun grapple harpoon flow chaos chase abilitybar heal headon

const BLOCK: int = InputCommand.Action.BLOCK
const ATTACK: int = InputCommand.Action.FIRE
const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const HEAL: int = InputCommand.Action.HEAL
const SWAP: int = InputCommand.Action.SWAP_KIT
const ARENA: String = "res://world/arena.tscn"


func _groups() -> Dictionary[String, Callable]:
	return {"abilitybar": _ability_bar, "dash": _dash, "wallrun": _wall_run, "grapple": _grapple, "harpoon": _harpoon, "flow": _flow, "chaos": _chaos, "chase": _chase, "heal": _heal, "headon": _head_on}


func _dash() -> void:
	await _sword_flat()
	var start := _player.global_position
	_step(NONE, DASH)
	_check("dash starts", _state("Dash") and _speed() > 21.9, _speed())
	var ticks := 1
	while _state("Dash"):
		_step(NONE)
		ticks += 1
	_check("covers about 4.7 m, then keeps 11 m/s", absf(start.distance_to(_player.global_position) - 4.7) < 0.3
			and absf(_speed() - 11.0) < 0.6, "%.2f m in %d ticks, %.1f m/s" % [start.distance_to(_player.global_position), ticks, _speed()])
	_check("goes where you look with no keys held", _player.global_position.z < -3.0, _player.global_position)
	ticks = 15
	while not _state("Dash") and ticks < 400:
		_step(NONE, DASH if ticks % 2 == 0 else 0)
		ticks += 1
	_check("2 s cooldown", absf(ticks - 120) <= 3, "%.2f s" % (ticks / 60.0))

	await _sword_flat()
	_step(Vector2(1, 0), DASH)
	_steps(10, NONE)
	_check("follows movement keys", _player.global_position.x > 3.0, _player.global_position)

	await _sword_flat()
	_steps(5, NONE, BLOCK)
	_steps(3, NONE, BLOCK | DASH)
	_check("cannot dash while blocking", not _state("Dash") and _player.weapons.data.blocking, _player.motor.state_name())
	await _sword_flat()
	_step(NONE, DASH)
	_steps(4, NONE, BLOCK)
	_check("cannot block during a dash", _state("Dash") and not _player.weapons.data.blocking, _player.motor.state_name())
	_steps(12, NONE, BLOCK)
	_check("block works right after", _player.weapons.data.blocking, _player.weapons.data.blocking)

	await _sword_flat()
	_step(FORWARD, DASH)
	_steps(16, FORWARD, CROUCH)
	_check("dash into slide", _state("Slide") and _speed() > 10.0, "%s %.1f" % [_player.motor.state_name(), _speed()])
	await _sword_flat()
	_step(FORWARD, DASH)
	_steps(4, FORWARD)
	_step(FORWARD, JUMP)
	_check("jump out of a dash", _state("Air") and _player.motor.data.velocity.y > 5.0 and _speed() < 11.5, _player.motor.data.velocity)

	await _flat_world()
	_step(NONE, DASH)
	_check("gun kit cannot dash", not _state("Dash"), _player.motor.state_name())
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -3), Vector3(20, 4, 0.2))], Vector3(0, 0.02, 0))
	_draw_sword()
	_step(NONE, DASH)
	_steps(20, NONE)
	_check("dash stops at a thin wall", _player.global_position.z > -2.6, _player.global_position)


func _wall_run() -> void:
	# Wall along the right side, running forward.
	await _wall_world()
	_steps(15, FORWARD)
	_step(FORWARD, JUMP)
	var ticks := 0
	while not _state("Wall Run") and ticks < 60:
		_step(FORWARD)
		ticks += 1
	_check("starts from a jump beside a wall", _state("Wall Run"), "%d ticks after jumping" % ticks)
	var start := _player.global_position
	var top := start.y
	ticks = 0
	while _state("Wall Run") and ticks < 200:
		_step(FORWARD)
		top = maxf(top, _player.global_position.y)
		ticks += 1
	_check("lasts 1.5 s at 10 m/s", ticks >= 88 and ticks <= 91 and absf(_speed() - 10.0) < 0.5,
			"%.2f s, %.1f m, %+.2f m height" % [ticks / 60.0, start.distance_to(_player.global_position), _player.global_position.y - start.y])
	_steps(3, FORWARD)
	_check("same wall cannot be grabbed again at once", _state("Air"), _player.motor.state_name())

	await _on_wall()
	_step(FORWARD, JUMP)
	_check("wall jump pushes up and away", _state("Air") and _player.motor.data.velocity.x < -5.0
			and _player.motor.data.velocity.y > 6.5 and _player.motor.data.velocity.z < -7.0, _player.motor.data.velocity)
	await _on_wall()
	_step(FORWARD, CROUCH)
	_check("crouch lets go", _state("Air"), _player.motor.state_name())
	await _on_wall()
	_step(NONE)
	_check("releasing forward lets go", _state("Air"), _player.motor.state_name())

	# Running off the end must carry on straight, not hook around the corner.
	for steer: float in [0.0, 0.2, 0.5]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(1.0, 0, -4), Vector3(1, 12, 12))], Vector3(0, 0.02, 5))
		_draw_sword()
		_steps(15, FORWARD)
		_step(FORWARD, JUMP)
		var ran := false
		var sideways := 0.0
		for i: int in 90:
			_step(Vector2(steer if not ran else 0.0, 1))
			ran = ran or _state("Wall Run")
			if ran and _player.global_position.z < -9.5:
				sideways = maxf(sideways, absf(_player.motor.data.velocity.x))
		_check("leaves the wall end straight, steer %.1f" % steer, ran and sideways < 1.0, "%.2f m/s sideways" % sideways)

	# One wall must not work as a ladder.
	await _on_wall()
	var highest := 0.0
	for i: int in 900:
		_step(Vector2(0.6, 1), JUMP if i % 12 == 0 else 0)
		highest = maxf(highest, _player.global_position.y)
	_check("one wall cannot be climbed forever", highest < 5.0, "%.2f m" % highest)

	await _wall_world(false)
	_steps(15, FORWARD)
	_step(FORWARD, JUMP)
	_steps(30, FORWARD)
	_check("gun kit cannot wall run", not _state("Wall Run"), _player.motor.state_name())


func _grapple() -> void:
	await _range(18.0, [_box(Vector3(0, 0, -30), Vector3(40, 12, 1))])
	_draw_sword()
	var target := _player.abilities.find_grapple_target(0.0, 0.0)
	_check("finds an enemy", target.get("enemy", 0) == _dummy().get_instance_id(), target)
	target = _player.abilities.find_grapple_target(deg_to_rad(2.5), 0.0)
	_check("near miss still finds it", target.get("enemy", 0) != 0, target)
	target = _player.abilities.find_grapple_target(deg_to_rad(12.0), 0.0)
	_check("wall at 30 m is out of range", target.is_empty(), target)
	_step(NONE, GRAPPLE, deg_to_rad(12.0))
	_check("a miss costs nothing", _player.abilities.data.grapple_cooldown_ticks == 0, _player.abilities.data.grapple_cooldown_ticks)
	_steps(40, NONE)
	var ticks := _hook()
	while _state("Grapple") and ticks < 200:
		_step(NONE)
		ticks += 1
	var gap := _player.global_position.distance_to(_dummy().global_position)
	_check("pulls to an enemy, within sword reach", gap < 2.6 and gap > 0.8 and _speed() <= 10.1,
			"%.2f s for 18 m, %.1f m apart, %.1f m/s" % [ticks / 60.0, gap, _speed()])
	for i: int in 20:
		_step(NONE, ATTACK)
	_check("and the sword lands", _dummy().health.current < 5.0, _dummy().health.current)

	await _range(10.0, [_box(Vector3(0, 0, -5), Vector3(6, 4, 0.5))])
	_draw_sword()
	target = _player.abilities.find_grapple_target(0.0, 0.0)
	_check("cannot hook enemies through walls", target.get("enemy", -1) == 0, target)

	await _range(18.0)
	_draw_sword()
	_steps(3, NONE, BLOCK)
	_hook(0.0, 0.0, BLOCK)
	_steps(5, NONE, BLOCK)
	_check("block drops while grappling", _state("Grapple") and not _player.weapons.data.blocking, _player.motor.state_name())
	_step(NONE, JUMP)
	_check("jump lets go and keeps speed", _state("Air") and _player.motor.data.velocity.y > 6.0, _player.motor.data.velocity)

	await _range(18.0)
	_draw_sword()
	_hook()
	_steps(8, NONE)
	_dummy().health.apply_damage(25.0)
	_steps(2, NONE)
	_check("lets go when the enemy dies", not _state("Grapple"), _player.motor.state_name())
	await _range(18.0)
	_draw_sword()
	_hook()
	_steps(4, NONE)
	_step(NONE, SWAP)
	_steps(2, NONE)
	_check("swapping to the gun lets go", not _state("Grapple") and _player.weapons.data.kit == WeaponHolder.Kit.GUN, _player.motor.state_name())

	# Saved state replays the same through every new move.
	await _load_map(ARENA, Vector3(-22, 2.42, 24))
	_draw_sword()
	var move := _player.motor.data.copy()
	var ability := _player.abilities.data.copy()
	var ends: Array[Array] = []
	for run: int in 2:
		_player.motor.restore(move)
		_player.abilities.data = ability.copy()
		_step(FORWARD, DASH)
		_steps(12, FORWARD)
		_step(FORWARD, JUMP)
		_steps(20, Vector2(0.3, 1))
		_step(FORWARD, GRAPPLE, 0.0, 0.4)
		_steps(60, FORWARD)
		ends.append([_player.global_position, _player.motor.data.velocity, _player.motor.data.state])
	_check("replay from saved state matches", ends[0] == ends[1], ends[0])


func _harpoon() -> void:
	var stowed := AbilityData.Harpoon.STOWED
	await _range(18.0)
	_draw_sword()
	var ability := _player.abilities
	var ready_count := [0]
	ability.grapple_ready.connect(func() -> void: ready_count[0] += 1)
	var pressed := _player.current_tick
	var flight := _hook()
	_check("flies about 100 m/s before it pulls", _state("Grapple") and flight >= 10 and flight <= 12, "%d ticks for 18 m" % flight)
	var top := 0.0
	var ticks := flight
	while _state("Grapple") and ticks < 200:
		_step(NONE)
		top = maxf(top, _player.motor.data.velocity.length())
		ticks += 1
	_check("pulls at up to 30 m/s", top > 29.0 and top < 30.1, "%.1f m/s, %.2f s from press to arrival" % [top, ticks / 60.0])
	_steps(5, NONE)
	_check("reels in afterwards", ability.data.harpoon == stowed, ability.data.harpoon)
	_step(NONE, GRAPPLE, PI)
	_check("no cooldown: fires again as soon as it is back, without the ready sound", ability.data.harpoon == AbilityData.Harpoon.FLYING
			and ability.data.grapple_cooldown_ticks == 0 and ready_count[0] == 0, "%.2f s after the first" % ((_player.current_tick - pressed) / 60.0))

	# Missing: out, back, and straight away usable again.
	await _sword_flat()
	ability = _player.abilities
	_step(NONE, GRAPPLE, 0.0, 0.5)
	ticks = 1
	var farthest := 0.0
	while ability.data.harpoon != stowed and ticks < 200:
		_step(NONE, GRAPPLE if ticks % 2 == 0 else 0, 0.0, 0.5)
		farthest = maxf(farthest, ability.data.harpoon_position.distance_to(_player.motor.eye_position()))
		ticks += 1
	_check("a miss flies 22 m and returns with no cooldown", absf(farthest - 22.0) < 0.1 and ticks < 32
			and ability.data.grapple_cooldown_ticks == 0, "%.1f m, back after %.2f s" % [farthest, ticks / 60.0])
	_steps(2, NONE)
	_step(NONE, GRAPPLE, 0.0, 0.5)
	_check("and can be fired again", ability.data.harpoon == AbilityData.Harpoon.FLYING, ability.data.harpoon)
	_step(NONE, SWAP)
	_steps(12, NONE)
	_check("swapping mid-flight brings it back", ability.data.harpoon == stowed and not _state("Grapple"), ability.data.harpoon)

	# The body may move on while it flies.
	await _range(18.0)
	_draw_sword()
	_step(FORWARD, GRAPPLE)
	_steps(3, FORWARD)
	_step(FORWARD, JUMP)
	_steps(9, FORWARD)
	_check("a jump during flight does not cancel the pull", _state("Grapple"), _player.motor.state_name())

	# An enemy who leaves the line in time is not hooked.
	await _range(20.0)
	_draw_sword()
	_step(NONE, GRAPPLE)
	_dummy().global_position.x += 3.0
	await physics_frame
	await physics_frame
	_steps(20, NONE)
	_check("can be dodged", not _state("Grapple") and _player.abilities.data.grapple_cooldown_ticks == 0, _player.motor.state_name())

	# Hits during a climb: the climb finishes first, then it pulls.
	var climb_start := 0
	for run: int in 2:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -6), Vector3(8, 1.4, 6)),
				_box(Vector3(0, 0, -16), Vector3(20, 12, 1))], Vector3(0, 0.02, 0))
		_draw_sword()
		var waited := 0
		var pulled := false
		for i: int in 100:
			var fire := GRAPPLE if run == 1 and i == climb_start - 6 else 0
			_step(FORWARD, (JUMP if i == 5 else _climb()) | fire, 0.0, 0.3)
			if run == 0 and _state("Mantle"):
				climb_start = i
				break
			if _state("Mantle") and _player.abilities.data.harpoon == AbilityData.Harpoon.STUCK:
				waited += 1
			pulled = pulled or _state("Grapple")
		if run == 1:
			_check("waits for a climb to finish, then pulls", waited > 0 and pulled, "waited %d ticks, pulled %s" % [waited, pulled])

	# Saved in mid-flight, it replays the same.
	await _range(18.0)
	_draw_sword()
	_step(NONE, GRAPPLE)
	_steps(4, NONE)
	var move := _player.motor.data.copy()
	var saved := _player.abilities.data.copy()
	var ends: Array[Array] = []
	for run: int in 2:
		_player.motor.restore(move)
		_player.abilities.data = saved.copy()
		_steps(25, FORWARD)
		ends.append([_player.global_position, _player.motor.data.velocity, _player.abilities.data.harpoon_position])
	_check("replay from mid-flight matches", ends[0] == ends[1], ends[0])


## The arena routes that were out of reach before this step.
func _flow() -> void:
	# Alley gap on both walls, with different steering and jump points.
	for lane: Array in [["green wall", -18.1, 1.0], ["outer wall", -25.4, -1.0]]:
		for steer: float in [0.1, 0.35, 0.6]:
			for jump_at: float in [20.1, 20.8]:
				await _cross_alley(lane[0], lane[1], steer * float(lane[2]), jump_at)

	# Grapple up to a perch, then onto it.
	await _load_map(ARENA, Vector3(-10.5, 0.02, 29))
	_draw_sword()
	var up := _look_at(Vector3(-10.5, 6.3, 22))
	_hook(up.x, up.y)
	var landed := false
	for i: int in 120:
		_step(FORWARD)
		if _player.motor.data.grounded and _player.global_position.y > 6.4:
			landed = true
			break
	_check("grapple reaches the perch top", landed, _player.global_position)
	for anchor: Array in [["block over the roof", Vector3(0, 3.62, 5), Vector3(0, 9, 0)],
			["beam over the lane", Vector3(19.5, 0.02, 26), Vector3(19.5, 7.2, 12.8)]]:
		await _load_map(ARENA, anchor[1])
		_draw_sword()
		var look := _look_at(anchor[2])
		_hook(look.x, look.y)
		var started := _state("Grapple")
		var highest := 0.0
		for i: int in 90:
			_step(FORWARD, 0, look.x)
			highest = maxf(highest, _player.global_position.y)
		_check("grapple to the %s" % anchor[0], started and highest > 4.5, "%.1f m high" % highest)


func _cross_alley(wall: String, x: float, steer: float, jump_at: float) -> void:
	await _load_map(ARENA, Vector3(x, 2.42, 24.5))
	_draw_sword()
	var used := false
	var crossed := false
	for i: int in 200:
		var at := _player.global_position
		var side := steer if at.y > 2.6 or used else 0.0
		if used and not _state("Wall Run"):
			side = -steer * 0.5  # Off the wall: drift back over the platform.
		_step(Vector2(side, 1), JUMP if at.z < jump_at + 0.3 and at.z > jump_at else 0)
		used = used or _state("Wall Run")
		if used and _player.motor.data.grounded:
			crossed = _player.global_position.y > 2.3 and _player.global_position.z < 3.5
			break
	_check("wall run crosses the alley on the %s, steer %.2f, jump at %.1f" % [wall, steer, jump_at],
			used and crossed, _player.global_position)


## Random input with every move, in both maps. The only way out is over the top.
func _chaos() -> void:
	for map: Array in [[ARENA, Vector2(26, 32), 9.0], ["res://world/movement_test_room.tscn", Vector2(40, 40), 7.0]]:
		for test_seed: int in 5:
			await _load_map(map[0], Vector3(0, 0.02, 29))
			_draw_sword()
			_chaos_run(map, test_seed, [JUMP, DASH, GRAPPLE, ATTACK, HEAL], [CROUCH, BLOCK])


## Sword player with the full kit against a perfect-aim gunner standing still,
## and against one running away. Real time, because both can move.
func _chase() -> void:
	for setup: Array in [
			["30 m open ground, dash and grapple", 30.0, false, 24, "gun"],
			["12 m open ground, gunner has full ammo", 12.0, false, 24, "gun"],
			["15 m, gunner reloading", 15.0, false, 0, "sword"],
			["15 m, gunner reloading and running away", 15.0, true, 0, "sword"]]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(300, 1, 300))], Vector3(0, 0.02, 0))
		var gunner := _player
		var chaser := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
		chaser.position = Vector3(0, 0.02, -float(setup[1]))
		_world.add_child(chaser)
		chaser.set_physics_process(false)
		_drive(chaser, NONE, SWAP, PI)
		for i: int in 25:
			_drive(chaser, NONE, 0, PI)
			_drive(gunner, NONE, 0, 0.0)
		gunner.weapons.data.ammo = setup[3]
		await physics_frame
		await physics_frame
		var ticks := 0
		while gunner.health.is_alive() and chaser.health.is_alive() and ticks < 600:
			await physics_frame
			var to_gunner := gunner.global_position - chaser.global_position
			var gap := to_gunner.length()
			var buttons := 0
			if gap < 2.6:
				buttons = ATTACK
			elif chaser.motor.data.state != MovementMotor.StateId.GRAPPLE and gap < 21.0 and ticks % 2 == 0:
				buttons = GRAPPLE if chaser.abilities.data.grapple_cooldown_ticks == 0 else DASH
			_drive(chaser, FORWARD if gap > 1.5 else NONE, buttons, atan2(-to_gunner.x, -to_gunner.z))
			var look := chaser.global_position + Vector3.UP - gunner.motor.eye_position()
			var recoil := gunner.weapons.data.recoil
			_drive(gunner, Vector2(0, -1) if setup[2] else NONE, ATTACK, atan2(-look.x, -look.z) - recoil.x,
					atan2(look.y, Vector2(look.x, look.z).length()) - recoil.y)
			ticks += 1
		var winner := "nobody"
		if not chaser.health.is_alive():
			winner = "gun"
		elif not gunner.health.is_alive():
			winner = "sword"
		_check("%s -> %s" % [setup[0], setup[4]], winner == setup[4],
				"%s wins in %.2f s, gunner %.1f ticks, sword %.1f ticks" % [winner, ticks / 60.0, gunner.health.current, chaser.health.current])


## The cigarette: 2.5 ticks of health for everyone, with every weapon.
func _heal() -> void:
	await _sword_flat()
	var data := _player.abilities.data
	var health := _player.health
	var tuning := _player.abilities.heal_tuning
	var wait := tuning.works_at()
	var counts := {"smoking": 0, "healed": 0}
	_player.abilities.smoking.connect(func() -> void: counts.smoking += 1)
	_player.abilities.healed.connect(func() -> void: counts.healed += 1)
	health.current = 1.0
	_steps(30, FORWARD)
	_step(FORWARD, HEAL)
	var ticks := 1
	var busy := false
	while counts.healed == 0 and ticks < 200 and health.current == 1.0:
		busy = busy or _player.weapons.data.swing_tick > 0 or _player.weapons.data.blocking or data.harpoon != AbilityData.Harpoon.STOWED
		_step(FORWARD, ATTACK | GRAPPLE if ticks % 2 == 0 else BLOCK)
		ticks += 1
	_check("heals 1.2 s after the press, no slash, block or grapple until then", absi(ticks - wait) <= 1 and health.current == 3.5
			and counts.healed == 1 and not busy, "%d ticks, health %.1f" % [ticks, health.current])
	_steps(10, FORWARD)
	_check("it does not make you faster", absf(_speed() - 8.0) < 0.05 and _player.abilities.speed_boost() == 1.0, "%.2f" % _speed())
	ticks = 10
	while counts.smoking == 1 and ticks < 1200:
		_step(NONE, HEAL if ticks % 2 == 0 else 0)
		ticks += 1
	_check("ready again 8 s after it worked", absi(ticks - Ticks.from_seconds(tuning.cooldown)) <= 2, "%.2f s" % (ticks / 60.0))
	_steps(wait + 5, NONE)
	_check("never above full health", health.current == 5.0, health.current)

	# Every weapon and every class, without shooting meanwhile.
	for mobility: String in ["original", "new_class", "falcon", "rifle", "katana", "avatar"]:
		await _flat_world()
		_player.set_class(load("res://classes/%s.tres" % mobility))
		for kit: int in _player.weapons.allowed_kits().duplicate():
			_player.weapons._change_kit(kit)
			_steps(40, NONE)
			_player.abilities.data.heal_cooldown_ticks = 0
			_player.health.current = 1.0
			_step(NONE, HEAL)
			var fired := [0]
			var shot := func(_a: Variant = null) -> void: fired[0] += 1
			for title: StringName in [&"fired", &"volley_fired", &"swung", &"projectile_launched"]:
				_player.weapons.connect(title, shot)
			_player.weapons.flint_fired.connect(shot)
			for i: int in wait - 2:
				_step(NONE, ATTACK if i % 3 == 0 else BLOCK if i % 3 == 1 else 0)
			var early: int = fired[0]
			var before := _player.health.current
			_steps(4, NONE)
			_check("%s heals with the %s" % [mobility, _player.weapons.kit_name()], before == 1.0 and early == 0 and fired[0] == 0 and _player.health.current == 3.5,
					"%.1f to %.1f, %d shots" % [before, _player.health.current, fired[0]])
			for title: StringName in [&"fired", &"volley_fired", &"swung", &"projectile_launched", &"flint_fired"]:
				_player.weapons.disconnect(title, shot)

	await _sword_flat()
	_player.health.current = 1.0
	_step(NONE, HEAL)
	_steps(30, NONE)
	_step(NONE, SWAP)
	_steps(90, NONE)
	data = _player.abilities.data
	_check("changing weapons stops it and costs nothing", data.smoke_ticks == 0 and data.smoked_ticks == 0
			and data.heal_cooldown_ticks == 0 and _player.health.current == 1.0, [data.heal_cooldown_ticks, _player.health.current])

	await _sword_flat()
	data = _player.abilities.data
	_step(NONE, ATTACK)
	var swing := 1
	while _player.weapons.data.swing_tick > 0:
		_step(NONE)
		swing += 1
	await _sword_flat()
	data = _player.abilities.data
	_step(NONE, ATTACK)
	_steps(swing - 12, NONE)
	_step(NONE, HEAL)
	_check("pressed late in a slash, waits for it to end", data.smoke_ticks == 0 and _player.weapons.data.swing_tick > 0, "slash of %d ticks" % swing)
	_steps(14, NONE)
	_check("then goes ahead by itself", data.smoke_ticks > 0 and _player.weapons.data.swing_tick == 0, data.smoke_ticks)
	_player.health.current = 1.0
	_player.health.authority = false
	_steps(wait + 5, NONE)
	_check("in a joined game only the host gives health", _player.health.current == 1.0 and data.heal_cooldown_ticks > 0, _player.health.current)


## The bar must show exactly what the simulation allows.
func _ability_bar() -> void:
	await _load_map("res://world/arena.tscn", Vector3(0, 0.02, 20))
	var bar := _world.get_node(^"TestRig/HudLayer/AbilityBar") as AbilityBar
	_step(NONE, InputCommand.Action.TAKE_GUN)
	_steps(25, NONE)
	_check("rifle shows only blink, ready", _bar_text(bar) == "Blink Shift 1.00 ready", _bar_text(bar))
	_step(NONE, DASH)
	_steps(72, NONE)
	var blink := bar.read()[0]
	_check("blink is over half back after 1.2 of 2 s", absf(blink.share - 0.6) < 0.01 and not blink.ready
			and absf(blink.seconds_left - 0.8) < 0.05, "%.2f, %.2f s left" % [blink.share, blink.seconds_left])
	_step(NONE, SWAP)
	_steps(25, NONE)
	_check("katana shows dash and grapple", _bar_text(bar)
			== "Dash Shift 1.00 ready, Grapple E 1.00 ready", _bar_text(bar))
	_step(NONE, DASH)
	_check("dash lights up while dashing", bar.read()[0].active and not bar.read()[0].ready, _bar_text(bar))
	_steps(240, NONE)
	_check("dash is back after 4 s", bar.read()[0].ready and bar.read()[0].share == 1.0, _bar_text(bar))
	_step(NONE, InputCommand.Action.TAKE_BOW)
	_check("nothing for the bow", bar.read().is_empty(), _bar_text(bar))
	var heal := bar.read_heal()
	_check("the heal is ready, apart from the bar", heal.name == "Heal" and heal.ready and AbilityBar.key_name(heal.action) == "G", heal.name)
	_steps(30, NONE)  # The bow has to be up first.
	_step(NONE, InputCommand.Action.HEAL)
	_steps(10, NONE)
	_check("it lights up while smoking", bar.read_heal().active and not bar.read_heal().ready, bar.read_heal().share)
	_steps(120, NONE)
	_check("and then recharges", not bar.read_heal().ready and bar.read_heal().seconds_left > 5.0, bar.read_heal().seconds_left)


func _bar_text(bar: AbilityBar) -> String:
	var parts: Array[String] = []
	for status: AbilityBar.Status in bar.read():
		parts.append("%s %s %.2f %s" % [status.name, AbilityBar.key_name(status.action), status.share,
				"ready" if status.ready else "waiting"])
	return ", ".join(parts)


# --- Helpers ---

## Fires the harpoon and waits until it pulls or is back. Returns ticks used.
func _hook(yaw: float = 0.0, pitch: float = 0.0, held: int = 0) -> int:
	_step(NONE, GRAPPLE | held, yaw, pitch)
	var ticks := 1
	while not _state("Grapple") and _player.abilities.data.harpoon != AbilityData.Harpoon.STOWED and ticks < 60:
		_step(NONE, held, yaw, pitch)
		ticks += 1
	return ticks


func _draw_sword() -> void:
	_step(NONE, SWAP)
	_steps(20, NONE)


func _sword_flat() -> void:
	await _flat_world()
	_draw_sword()


## Long wall just to the right of a player facing down it.
func _wall_world(sword: bool = true) -> void:
	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(1.0, 0, -40), Vector3(1, 12, 100))], Vector3(0, 0.02, 5))
	if sword:
		_draw_sword()


func _on_wall() -> void:
	await _wall_world()
	_steps(15, FORWARD)
	_step(FORWARD, JUMP)
	for i: int in 60:
		_step(FORWARD)
		if _state("Wall Run"):
			break
	_steps(10, FORWARD)


## Yaw and pitch from the player's eyes to a point.
func _look_at(point: Vector3) -> Vector2:
	var look := point - _player.motor.eye_position()
	return Vector2(atan2(-look.x, -look.z), atan2(look.y, Vector2(look.x, look.z).length()))


## Kicks off walls that are met nearly straight on. [degrees from head-on, kicks]
func _head_on() -> void:
	for case: Array in [[0.0, true], [20.0, true], [-30.0, true], [45.0, false], [70.0, false]]:
		await _to_wall(12.0, 11.0, case[0])
		var kicks := _count_kicks()
		var hit := Vector3.ZERO
		for i: int in 40:
			_step(FORWARD, 0, deg_to_rad(case[0]))
			if kicks[0] and hit == Vector3.ZERO:
				hit = _player.motor.data.velocity
		_check("%d degrees off -> kicks %s" % case, (kicks[0] > 0) == case[1] and (not case[1] or (hit.z > 6.0 and hit.y > 5.0)), "%d kicks, %s" % [kicks[0], hit])
	await _to_wall(12.0, 8.0, 0.0)
	var none := _count_kicks()
	_steps(40, FORWARD)
	_check("a plain running jump does not", none[0] == 0, none[0])
	await _to_wall(12.0, 11.0, 0.0)
	none = _count_kicks()
	_steps(40, FORWARD, CROUCH)
	_check("nor holding crouch", none[0] == 0, none[0])
	# Only in reach at the top of the jump.
	await _to_wall(2.4, 11.0, 0.0)
	none = _count_kicks()
	_steps(16, FORWARD)
	_check("nor below a ledge you are rising to", none[0] == 0, none[0])
	await _to_wall(2.0, 11.0, 0.0)
	none = _count_kicks()
	_steps(12, FORWARD)
	_step(FORWARD, JUMP)
	var highest := 0.0
	for i: int in 30:
		_step(FORWARD)
		highest = maxf(highest, _player.global_position.y)
	_check("a ledge in reach is climbed instead", none[0] == 0 and highest > 1.99 and _player.global_position.z < -2.6, "%d kicks, up to %.2f m" % [none[0], highest])
	await _to_wall(12.0, 11.0, 0.0, false)
	none = _count_kicks()
	_steps(40, FORWARD)
	_check("nor with the rifle", none[0] == 0, none[0])

	# A dash straight into a wall, in the air and on the ground.
	for height: float in [2.0, 0.0]:
		await _to_wall(12.0, 0.0, 0.0)
		_player.global_position.y = height + 0.02
		_player.motor.data.position.y = height + 0.02
		if height == 0.0:
			_steps(10, NONE)
		var kicks := _count_kicks()
		_step(NONE, DASH)
		var fastest := 0.0
		for i: int in 30:
			_step(NONE)
			if kicks[0]:
				fastest = maxf(fastest, _speed())
		_check("a dash %s -> kicks %s" % ["in the air" if height else "on the ground", height > 0.0], (kicks[0] == 1) == (height > 0.0) and fastest < 14.0, "%d kicks, %.1f m/s" % [kicks[0], fastest])

	# Between two walls: no ladder.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -4), Vector3(40, 60, 1)), _box(Vector3(0, 0, 4), Vector3(40, 60, 1))], Vector3(0, 0.02, 0))
	_draw_sword()
	var count := _count_kicks()
	_fly(Vector3(0, 7, -11))
	var top := 0.0
	while not _player.motor.data.grounded and _player.current_tick < 600:
		_step(NONE)
		top = maxf(top, _player.global_position.y)
	_check("two kicks until you land", count[0] == 2 and top < 9.0, "%d kicks, up to %.1f m" % [count[0], top])


func _to_wall(wall_height: float, speed: float, degrees: float, sword: bool = true) -> void:
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -3), Vector3(80, wall_height, 1))], Vector3(0, 0.02, 0))
	if sword:
		_draw_sword()
	if speed > 0.0:
		_fly(Vector3(0, 6, 0) + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees)) * speed)


func _fly(velocity: Vector3) -> void:
	_player.motor.data.grounded = false
	_player.motor.data.state = MovementMotor.StateId.AIR
	_player.motor.data.velocity = velocity


func _count_kicks() -> Array[int]:
	var kicks: Array[int] = [0]
	_player.abilities.wall_kicked.connect(func(_normal: Vector3) -> void: kicks[0] += 1)
	return kicks
