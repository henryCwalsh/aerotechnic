extends GameTest
## Plays scripted input through the real player and checks weapons and health.
## Groups: rifle dummies

const FIRE: int = InputCommand.Action.FIRE
const RELOAD: int = InputCommand.Action.RELOAD
const SWAP: int = InputCommand.Action.SWAP_KIT


func _groups() -> Dictionary[String, Callable]:
	return {"rifle": _rifle, "dummies": _dummies, "heads": _heads}


## The dummy's head is 1.62 m up and the eyes are at 1.65 m.
func _heads() -> void:
	for setup: Array in [["the head", 1.62, 0.0, true], ["the chest", 1.1, 0.0, false], ["the neck", 1.40, 0.0, false],
			["beside the head", 1.62, 0.3, false]]:
		await _range(10.0)
		_step(NONE, FIRE, -atan(setup[2] / 10.0), atan((setup[1] - 1.65) / 10.0))
		_check("a shot at %s" % setup[0], _shots[0].headshot == setup[3]
				and absf(_shots[0].damage - (22.5 if setup[3] else 18.0)) < 0.1, "%.1f damage" % _shots[0].damage)
	await _range(10.0)
	var ticks := 0
	while _dummy().health.is_alive() and ticks < 200:
		_step(NONE, FIRE, -_player.weapons.data.recoil.x, -0.003 - _player.weapons.data.recoil.y)
		ticks += 1
	_check("5 hits to the head kill, 6 to the body", _shots.size() == 5, "%d shots, %.2f s" % [_shots.size(), ticks / 60.0])


func _rifle() -> void:
	await _range(10.0)
	var weapons := _player.weapons
	for i: int in 60:
		_step(NONE, FIRE, 0.0, _steady_pitch())
	_check("fires 10 shots a second", _shots.size() == 10, _shots.size())
	_steps(200, NONE, FIRE)
	_check("magazine holds 24, then reloads by itself", _shots.size() == 24 and weapons.data.reload_ticks > 0,
			"%d shots, %d reload ticks left" % [_shots.size(), weapons.data.reload_ticks])

	await _range(10.0)
	_steps(1, NONE, FIRE)
	_steps(10, NONE)
	_steps(1, NONE, RELOAD)
	var ticks := 0
	while _player.weapons.data.reload_ticks > 0 and ticks < 300:
		_step(NONE)
		ticks += 1
	_check("reload takes 2.2 s and fills up", ticks == 132 and _player.weapons.data.ammo == 24, "%d ticks" % ticks)
	_steps(3, NONE, RELOAD)
	_check("full magazine does not reload", _player.weapons.data.reload_ticks == 0, _player.weapons.data.reload_ticks)

	# Damage, kills and distance. Aim pulls against recoil like a good player would.
	for setup: Array in [[10.0, 18.0], [24.0, 18.0], [38.5, 13.5], [60.0, 9.0]]:
		await _range(setup[0])
		_step(NONE, FIRE, 0.0, atan(-0.5 / float(setup[0])))
		_check("damage at %.0f m" % setup[0], absf(_shots[0].damage - float(setup[1])) < 0.4, _shots[0].damage)
	await _range(10.0)
	ticks = 0
	while _dummy().health.is_alive() and ticks < 200:
		_step(NONE, FIRE, -_player.weapons.data.recoil.x, _steady_pitch())
		ticks += 1
	_check("6 hits kill, in about half a second", _shots.size() == 6 and _shots[5].killed and ticks == 31,
			"%d shots, %.2f s" % [_shots.size(), ticks / 60.0])

	await _range(10.0, [_box(Vector3(0, 0, -5), Vector3(4, 4, 0.5))])
	_step(NONE, FIRE)
	_check("walls stop bullets", _shots[0].hit_something and _shots[0].damage == 0.0
			and _dummy().health.current == 100.0, _shots[0].to)

	# Recoil climbs, then settles. Spread depends on what you are doing.
	await _range(10.0)
	_steps(60, NONE, FIRE)
	var climb := rad_to_deg(_player.weapons.data.recoil.y)
	_steps(40, NONE)
	_check("recoil climbs and settles", climb > 3.0 and _player.weapons.data.recoil == Vector2.ZERO, "%.1f degrees" % climb)
	var standing := _spread()
	_steps(5, NONE, CROUCH)
	var crouched := _spread()
	_steps(20, Vector2(0, -1))
	var running := _spread()
	_steps(3, NONE, JUMP)
	var jumping := _spread()
	_check("spread: crouch < stand < run < jump", crouched < standing and standing < running and running < jumping,
			"%.2f %.2f %.2f %.2f" % [crouched, standing, running, jumping])

	# Every bullet must land inside the cone the crosshair shows.
	await _range(10.0)
	var worst := 0.0
	for i: int in 130:
		var recoil := _player.weapons.data.recoil
		var allowed := _spread()
		var count := _shots.size()
		_step(NONE, FIRE)
		if _shots.size() > count:
			var aim := Basis.from_euler(Vector3(recoil.y, recoil.x, 0.0)) * Vector3.FORWARD
			var shot := _shots[-1]
			worst = maxf(worst, rad_to_deg(aim.angle_to(shot.to - shot.from)) - allowed)
	_check("bullets stay inside the crosshair", worst < 0.01, "worst overshoot %.3f degrees" % worst)

	# Kit swap.
	await _range(10.0)
	_steps(30, NONE, FIRE)
	_steps(1, NONE, RELOAD)
	var ammo := _player.weapons.data.ammo
	_step(NONE, SWAP)
	var fired := _shots.size()
	_steps(60, NONE, FIRE)
	_check("sword kit: reload cancelled, rifle silent", _player.weapons.data.kit == WeaponHolder.Kit.SWORD
			and _player.weapons.data.reload_ticks == 0 and _shots.size() == fired, _player.weapons.kit_name())
	_step(NONE, SWAP)
	_check("swapping back keeps ammo", _player.weapons.data.kit == WeaponHolder.Kit.GUN
			and _player.weapons.data.ammo == ammo, _player.weapons.data.ammo)
	_steps(17, NONE, FIRE)
	var early := _shots.size() - fired
	_steps(3, NONE, FIRE)
	_check("swap takes 0.3 s", early == 0 and _shots.size() == fired + 1, "%d, then %d" % [early, _shots.size() - fired])

	# Same saved state and input must give the same bullets.
	await _range(60.0)
	_steps(20, FORWARD, FIRE)
	var move := _player.motor.data.copy()
	var weapon := _player.weapons.data.copy()
	var tick := _player.current_tick
	var ends: Array[PackedVector3Array] = []
	for run: int in 2:
		_player.motor.restore(move)
		_player.weapons.data = weapon.copy()
		_player.current_tick = tick
		_shots.clear()
		_steps(60, FORWARD, FIRE)
		ends.append(PackedVector3Array(_shots.map(func(shot: ShotResult) -> Vector3: return shot.to)))
	_check("replay fires identical bullets", ends[0].size() > 5 and ends[0] == ends[1], "%d shots" % ends[0].size())

	# Player health.
	await _range(10.0)
	_steps(30, FORWARD, FIRE)
	_player.health.died.connect(_player.respawn, CONNECT_DEFERRED)
	_player.health.apply_damage(60.0)
	var hurt := _player.health.current
	_player.health.apply_damage(60.0)
	await process_frame
	_check("player dies at 0 and respawns full", hurt == 40.0 and _player.health.current == 100.0
			and _player.global_position.is_equal_approx(Vector3(0, 0.02, 0)) and _player.weapons.data.ammo == 24,
			_player.global_position)


func _dummies() -> void:
	await _range(8.0)
	var dummy := _dummy()
	dummy.health.apply_damage(50.0)
	for i: int in 181:
		dummy.simulate_tick()
	_check("dummy heals after 3 s", dummy.health.current == 100.0, dummy.health.current)
	dummy.health.apply_damage(500.0)
	await physics_frame
	await physics_frame
	_step(NONE, FIRE)
	_check("dead dummy cannot be hit", not dummy.visible and _shots[-1].damage == 0.0, dummy.visible)
	for i: int in 90:
		dummy.simulate_tick()
	_check("dummy respawns after 1.5 s", dummy.visible and dummy.health.current == 100.0, dummy.health.current)

	dummy.strafes = true
	var low := 99.0
	var high := -99.0
	for i: int in 600:
		dummy.simulate_tick()
		low = minf(low, dummy.global_position.x)
		high = maxf(high, dummy.global_position.x)
	_check("strafes about 4 m each way", low < -3.9 and low > -4.6 and high > 3.9 and high < 4.6, "%.2f to %.2f" % [low, high])
	# Moving bodies only reach the physics world once per frame, so tests with
	# two of them must run in real time.
	_player.motor.teleport(Vector3(-2.0 * signf(dummy.global_position.x), 0.02, -8))
	await physics_frame
	var closest := 99.0
	var turns := 0
	var heading := signf(dummy.velocity.x)
	for i: int in 240:
		await physics_frame
		dummy.simulate_tick()
		_step(NONE)
		if signf(dummy.velocity.x) == -heading:
			heading = -heading
			turns += 1
		closest = minf(closest, dummy.global_position.distance_to(_player.global_position))
	_check("strafing dummy turns around at a player", closest > 0.75 and closest < 0.95 and turns >= 3,
			"closest %.2f m, %d turns" % [closest, turns])

	# How a perfect tracker does against the strafing dummy.
	for distance: float in [10.0, 20.0, 30.0]:
		await _range(distance)
		_dummy().strafes = true
		for i: int in 30:
			_dummy().simulate_tick()
		var ticks := 0
		while _dummy().health.is_alive() and ticks < 200:
			await physics_frame
			_dummy().simulate_tick()
			var look := _dummy().global_position + Vector3.UP * 1.0 - _player.motor.eye_position()
			var recoil := _player.weapons.data.recoil
			_step(NONE, FIRE, atan2(-look.x, -look.z) - recoil.x,
					atan2(look.y, Vector2(look.x, look.z).length()) - recoil.y)
			ticks += 1
		_check("perfect tracking kills the strafer at %.0f m" % distance, ticks < 80,
				"%d shots, %.2f s" % [_shots.size(), ticks / 60.0])

	await _load_map("res://world/arena.tscn", Vector3(16.5, 0.02, 30))
	var targets := _world.get_node_or_null(^"ArenaTargets")
	_check("arena loads all three dummies", targets != null and targets.get_child_count() == 3, targets)
	_player.weapons.fired.connect(func(shot: ShotResult) -> void: _shots.append(shot))
	_shots.clear()
	_step(NONE, FIRE)
	_check("stationary dummy can be shot from the lane entrance", _shots[0].damage >= 18.0, _shots[0].damage)


# --- Helpers ---

func _spread() -> float:
	return _player.weapons.rifle.spread(_player.weapons.data, _player.motor)


## Pitch that cancels the current recoil.
func _steady_pitch() -> float:
	return -_player.weapons.data.recoil.y - 0.05  # The chest, 10 m away.
