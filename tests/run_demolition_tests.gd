extends GameTest
## Checks satchels, the bunny hop, the wall kick, the shotgun and their keys.
## Groups: satchel reach hop wallkick kicklimit speedcap shotgun push flint reload keys chaos

const SATCHEL: int = InputCommand.Action.SATCHEL
const BLOCK: int = InputCommand.Action.BLOCK
const FIRE: int = InputCommand.Action.FIRE
const CLASS: String = "res://classes/new_class.tres"
const DOWN: float = -1.5


func _groups() -> Dictionary[String, Callable]:
	return {"satchel": _satchel, "reach": _reach, "hop": _hop, "wallkick": _wall_kick, "kicklimit": _kick_limit, "speedcap": _speed_cap, "shotgun": _shotgun, "push": _push, "flint": _flint, "reload": _reload, "keys": _keys, "chaos": _chaos}


func _data() -> AbilityData:
	return _player.abilities.data


func _flat() -> void:
	await _flat_world()
	_use(CLASS)


func _satchel() -> void:
	await _flat()
	_step(NONE, SATCHEL)
	_steps(3, NONE)
	_check("holds three", _data().satchel_charges == 2 and _player.abilities.blast_tuning.satchel_charges == 3, _data().satchel_charges)

	await _flat()
	var eye := _player.motor.eye_position()
	_step(NONE, SATCHEL)
	_check("throws one of three", _data().satchel_stage == Satchel.Stage.FLYING and _data().satchel_charges == 2, _data().satchel_charges)
	_steps(12, NONE)
	var time := 12 / 60.0
	var drop := eye.y - _data().satchel_position.y
	var far := eye.z - _data().satchel_position.z
	_check("flies at 25 m/s and falls at 20.3 m/s²", absf(far - 25.0 * time) < 0.02 and absf(drop - 0.5 * 20.3 * time * time) < 0.02, "%.2f m far, %.2f m down" % [far, drop])
	_steps(40, NONE)
	_check("sticks to the floor", _data().satchel_stage == Satchel.Stage.STUCK and absf(_data().satchel_position.y) < 0.12, _data().satchel_position)
	var before := _player.global_position
	_step(NONE, SATCHEL)
	_check("the same button sets it off, too far away to launch", _data().satchel_stage == Satchel.Stage.NONE and _player.global_position.distance_to(before) < 0.01 and _data().hops_left == 0, _player.global_position)
	var ticks := 0
	while _data().satchel_charges < 3 and ticks < 1000:
		_step(NONE)
		ticks += 1
	_check("recharges 2 s after the throw", absf(ticks + 53 - 120) <= 2, "%.2f s" % ((ticks + 53) / 60.0))

	await _flat()
	for i: int in 3:
		_step(NONE, SATCHEL)
		_steps(8, NONE)
		_step(NONE, SATCHEL)
		_step(NONE)
	_check("three can be used in a row", _data().satchel_charges == 0, _data().satchel_charges)
	_step(NONE, SATCHEL)
	_check("not a fourth", _data().satchel_stage == Satchel.Stage.NONE, _data().satchel_stage)
	_steps(355 - 31, NONE)
	var almost := _data().satchel_charges
	_steps(8, NONE)
	_check("all three are back 6 s after the first", almost == 2 and _data().satchel_charges == 3, almost)

	await _flat()
	_steps(30, FORWARD)
	_step(FORWARD, SATCHEL, 0.0, DOWN)
	_step(FORWARD)
	_step(FORWARD, SATCHEL)
	_check("a quick second press waits for it to arm", _data().satchel_stage != Satchel.Stage.NONE, _data().satchel_ticks)
	_steps(4, FORWARD)
	_check("then launches forward and up", _state("Air") and absf(_speed() - 14.3) < 0.5 and _player.motor.data.velocity.y > 11.0, _player.motor.data.velocity)
	_check("does not hurt the thrower", _player.health.current == _player.health.maximum, _player.health.current)
	var top := 0.0
	while _player.motor.data.velocity.y > 0.0:
		_step(NONE)
		top = maxf(top, _player.global_position.y)
	_check("rises about 3 m", top > 2.8 and top < 3.3, "%.2f m" % top)

	await _flat()
	_step(NONE, SATCHEL, 0.0, deg_to_rad(-89.0))
	_steps(8, NONE)
	_step(NONE, SATCHEL)
	_check("straight up from right on top of it", _speed() < 0.5 and _player.motor.data.velocity.y > 11.0, _player.motor.data.velocity)

	await _flat()
	_step(NONE, SATCHEL, 0.0, deg_to_rad(-60.0))
	_steps(10, NONE)
	_player.motor.data.velocity = Vector3(0, -20, 0)
	_player.motor.data.grounded = false
	_step(NONE, SATCHEL)
	_check("falling does not weaken the launch", _player.motor.data.velocity.y > 11.0, _player.motor.data.velocity)
	_check("away from the blast", _player.motor.data.velocity.z > 6.0, _player.motor.data.velocity)

	for wall: bool in [false, true]:
		var extra: Array[GrayboxBlock] = []
		if wall:
			extra.append(_box(Vector3(0, 0, -6.0), Vector3(6, 4, 0.3)))
		await _range(8.0, extra)
		_use(CLASS)
		var marks := [0]
		_player.abilities.satchel_exploded.connect(func(_center: Vector3, hurt: bool, killed: bool) -> void: marks[0] += int(hurt or killed))
		HealthComponent.take_hits()
		if wall:
			_player.abilities.data.satchel_stage = Satchel.Stage.STUCK
			_player.abilities.data.satchel_ticks = 20
			_player.abilities.data.satchel_position = Vector3(0, 0.5, -5.7)
		else:
			_step(NONE, SATCHEL)
			_steps(50, NONE)
		_step(NONE, SATCHEL)
		var health := _dummy().health.current
		_check("no harm from a satchel, %s" % ("behind a wall" if wall else "right on an enemy"), _data().satchel_stage == Satchel.Stage.NONE
				and health == 5.0 and marks[0] == 0 and HealthComponent.take_hits().is_empty(), [health, marks[0]])


	# Another player is thrown just as hard as ever, only without harm.
	await _flat()
	var other := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	other.position = Vector3(0, 0.02, -8)
	_world.add_child(other)
	other.set_physics_process(false)
	_drive(other, NONE, 0, PI)
	await physics_frame
	await physics_frame
	_data().satchel_stage = Satchel.Stage.STUCK
	_data().satchel_ticks = 20
	_data().satchel_position = Vector3(0, 0.08, -7)
	_step(NONE, SATCHEL)
	var thrown := other.motor.data.velocity
	_check("an enemy is thrown up and away", absf(thrown.y - 11.6) < 0.1 and absf(thrown.z + 6.3) < 0.1 and other.motor.data.state == MovementMotor.StateId.AIR, thrown)
	_check("and not hurt", other.health.current == 5.0, other.health.current)


func _reach() -> void:
	for case: Array in [[4.5, true], [6.5, false]]:
		await _flat()
		_data().satchel_stage = Satchel.Stage.STUCK
		_data().satchel_ticks = 20
		_data().satchel_position = _player.global_position + Vector3(0, 0.08, -case[0])
		_step(NONE, SATCHEL)
		_check("launches from %.1f m away: %s" % case, _state("Air") == case[1], _player.motor.data.velocity)


func _hop() -> void:
	await _launch()
	var count := [0]
	_player.abilities.hopped.connect(func() -> void: count[0] += 1)
	var speeds: Array[float] = [_speed()]
	for i: int in 400:
		var before: int = count[0]
		_step(FORWARD, JUMP)
		if count[0] > before:
			speeds.append(_speed())
	_check("holding jump hops once", count[0] == 1 and _data().hops_left == 0, count[0])
	_check("the hop speeds you up, under the cap", speeds[1] / speeds[0] > 1.15 and speeds[1] <= 20.0, speeds)

	await _launch()
	while not _state("Ground") and _player.current_tick < 400:
		_step(FORWARD)
	_check("no hop without jump held", _state("Ground") and _data().hops_left == 0, _player.motor.state_name())
	await _flat()
	_steps(20, FORWARD)
	_steps(1, FORWARD, JUMP)
	_steps(60, FORWARD)
	_check("ordinary landings do not hop", _state("Ground"), _player.motor.state_name())


func _launch() -> void:
	await _flat()
	_steps(30, FORWARD)
	_step(FORWARD, SATCHEL, 0.0, DOWN)
	_steps(6, FORWARD)
	_step(FORWARD, SATCHEL)


func _wall_kick() -> void:
	for case: Array in [["straight on", Vector2(0, 1), 0.0], ["at an angle", Vector2(0, 1), 0.8]]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -8), Vector3(100, 12, 1))], Vector3(0, 0.02, 0))
		_use(CLASS)
		var kicks := [0]
		_player.abilities.wall_kicked.connect(func(_normal: Vector3) -> void: kicks[0] += 1)
		for i: int in (40 if case[2] == 0.0 else 55):
			_step(case[1], 0, case[2])
		_step(case[1], JUMP, case[2])
		_player.motor.data.velocity *= Vector3(1.5, 1.0, 1.5)  # Faster than running.
		var along := absf(_player.motor.data.velocity.x)
		var ticks := 0
		while kicks[0] == 0 and ticks < 60:
			_step(case[1], 0, case[2])
			ticks += 1
		var velocity := _player.motor.data.velocity
		_check("kicks off %s" % case[0], kicks[0] == 1 and velocity.z >= 9.4 and velocity.z < 13.5 and velocity.y > 6.0, velocity)
		_check("keeps going along the wall", absf(velocity.x) > along - 0.6 and absf(velocity.x) < along + 2.0, "%.1f -> %.1f" % [along, absf(velocity.x)])

	# Jumping at one wall must not climb it.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -4), Vector3(100, 60, 1))], Vector3(0, 0.02, 0))
	_use(CLASS)
	var kicks := [0]
	_player.abilities.wall_kicked.connect(func(_normal: Vector3) -> void: kicks[0] += 1)
	_steps(10, FORWARD)
	var top := 0.0
	for i: int in 900:
		_step(FORWARD, JUMP if i % 2 == 0 and _player.motor.data.grounded else 0)
		top = maxf(top, _player.global_position.y)
	_check("jumping into a wall at a run does not kick", kicks[0] == 0 and top < 4.0, "%.2f m, %d kicks" % [top, kicks[0]])
	_steps(60, NONE)
	_step(FORWARD, JUMP)
	_player.motor.data.velocity.z = -14.0
	kicks[0] = 0
	for i: int in 300:
		_step(FORWARD, JUMP if i % 2 == 0 and _player.motor.data.grounded else 0)
	_check("one fast hit is one kick, so a wall cannot be climbed", kicks[0] == 1, kicks[0])
	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -4), Vector3(100, 60, 1))], Vector3(0, 0.02, 0))
	_use(CLASS)
	_steps(60, FORWARD)
	_check("walking into a wall does not kick", _state("Ground"), _player.motor.state_name())


## Two kicks, one hop off the ground, and then two more kicks.
func _kick_limit() -> void:
	for held: int in [0, JUMP]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(20, 1, 900)), _box(Vector3(4.5, 0, 0), Vector3(1, 60, 900)),
				_box(Vector3(-4.5, 0, 0), Vector3(1, 60, 900))], Vector3(0, 0.02, 400))
		_use(CLASS)
		var kicks := [0]
		var hops := [0]
		_player.abilities.wall_kicked.connect(func(_normal: Vector3) -> void: kicks[0] += 1)
		_player.abilities.hopped.connect(func() -> void: hops[0] += 1)
		_steps(5, NONE)
		_player.motor.data.grounded = false
		_player.motor.data.state = MovementMotor.StateId.AIR
		_player.motor.data.velocity = Vector3(8, 11, -11)
		var ticks := 0
		while not _player.motor.data.grounded and hops[0] == 0 and ticks < 600:
			_step(Vector2(signf(_player.motor.data.velocity.x), 0.6), held)
			ticks += 1
		_check("two wall kicks in one flight", kicks[0] == 2, "%d kicks in %d ticks" % [kicks[0], ticks])
		_check("landing after a kick hops only with jump held", hops[0] == (1 if held else 0), hops[0])
		_steps(2, NONE)
		_check("touching the ground gives the kicks back", _data().wall_kicks_used == 0, _data().wall_kicks_used)


## Zigzags down a corridor, kicking off both walls, in every speed feel.
func _speed_cap() -> void:
	for feel: int in BlastMovementTuning.SpeedFeel.size():
		await _new_world([_box(Vector3(0, -1, 0), Vector3(20, 1, 900)), _box(Vector3(4.5, 0, 0), Vector3(1, 60, 900)),
				_box(Vector3(-4.5, 0, 0), Vector3(1, 60, 900))], Vector3(0, 0.02, 400))
		_use(CLASS)
		var tuning := BlastMovementTuning.new()
		tuning.speed_feel = feel as BlastMovementTuning.SpeedFeel
		tuning.kick_count = 1000  # The cap must hold without help from the limit.
		_player.abilities.blast_tuning = tuning
		var kicks: Array[float] = []
		_player.abilities.wall_kicked.connect(func(_normal: Vector3) -> void: kicks.append(_speed()))
		_steps(5, NONE)
		_player.motor.data.grounded = false
		_player.motor.data.state = MovementMotor.StateId.AIR
		_player.motor.data.velocity = Vector3(8, 11, -11)
		for i: int in 480:
			_step(Vector2(signf(_player.motor.data.velocity.x), 0.6))
		_check("%s: many wall kicks stay under the cap" % BlastMovementTuning.SpeedFeel.find_key(feel),
				kicks.size() >= 8 and kicks.max() <= tuning.speed_cap() + 0.01 and kicks[0] > 14.0,
				"%d kicks, first %.1f, fastest %.1f, last %.1f" % [kicks.size(), kicks[0], kicks.max(), kicks[-1]])
	await _flat()
	for i: int in 240:
		_step(FORWARD, SATCHEL if i % 10 in [0, 7] else 0, 0.0, DOWN)
	_check("repeated satchels stay under the cap", _speed() <= 20.01, "%.1f" % _speed())


func _shotgun() -> void:
	for case: Array in [[3.0, 4.5, 5.0], [12.0, 0.5, 4.0], [25.0, 0.0, 1.0]]:
		await _range(case[0])
		_use(CLASS)
		var volleys: Array = []
		_player.weapons.volley_fired.connect(func(shots: Array[ShotResult]) -> void: volleys.append(shots))
		_step(NONE, FIRE, 0.0, -0.1 if case[0] < 5.0 else -0.04)
		var dealt := 5.0 - _dummy().health.current
		_check("%d m: damage" % case[0], volleys.size() == 1 and (volleys[0] as Array).size() == 14 and dealt >= case[1] and dealt <= case[2]
				and is_zero_approx(fposmod(dealt, 0.5)), dealt)
	# [distance, height aimed at, kills every time]. It takes all 14 pellets to the body, or a few less with some to the head.
	for case: Array in [[1.0, 1.62, true], [1.4, 1.62, true], [1.4, 1.2, true], [3.5, 1.2, true], [4.0, 1.2, true], [4.0, 1.75, false], [8.0, 1.2, false]]:
		var kills := 0
		var full := 0
		for i: int in 12:
			await _range(case[0])
			_use(CLASS)
			_steps(3 + i, NONE)
			var sum := [0.0]
			_player.weapons.volley_fired.connect(func(shots: Array[ShotResult]) -> void:
				for shot: ShotResult in shots:
					sum[0] += 0.0 if shot.victim == null else 1.25 if shot.headshot else 1.0)
			_step(NONE, FIRE, 0.0, atan2(float(case[1]) - _player.motor.eye_position().y, case[0]))
			kills += int(not _dummy().health.is_alive())
			full += int(sum[0] * 5.0 / 14.0 >= 4.75)
		_check("%.1f m, aimed %.2f m high -> one-shot %s" % case, kills == full and (kills == 12) == case[2], "%d of 12, enough pellets hit %d" % [kills, full])
	await _range(25.0)
	_use(CLASS)
	_step(NONE, FIRE)
	var kick := rad_to_deg(_player.weapons.data.recoil.y)
	_check("kicks up 10 degrees", absf(kick - 10.0) < 0.4, kick)
	var ticks := 0
	while _player.weapons.data.reload_ticks == 0 and ticks < 600:
		_step(NONE, FIRE)
		ticks += 1
	_check("six shells at 1.25 a second, then reloads", _player.weapons.data.ammo == 0 and absf(ticks - 5 * 48) <= 3, "%d ticks" % ticks)
	_steps(6 * 21, NONE)
	_check("loaded again", _player.weapons.data.ammo == 6, _player.weapons.data.ammo)
	_use("res://classes/original.tres")
	_check("the original class gets its rifle back", _player.weapons.holds_rifle() and _player.weapons.data.ammo == 24, _player.weapons.data.ammo)


func _push() -> void:
	await _flat()
	_steps(30, FORWARD)
	var start := _player.global_position
	_step(NONE, BLOCK)
	_check("pushes back even from a run", absf(_player.motor.data.velocity.z - 7.0) < 0.1 and _player.weapons.data.ammo == 5, _player.motor.data.velocity)
	_step(NONE)
	while not _player.motor.data.grounded and _player.current_tick < 200:
		_step(NONE)
	var far := _player.global_position.z - start.z
	_check("a small hop back", far > 1.5 and far < 3.5, "%.2f m" % far)
	_steps(10, NONE, BLOCK)
	_check("waits until it is ready again", _player.weapons.data.ammo == 5, _player.weapons.data.ammo)

	await _launch()
	_steps(10, FORWARD)
	var before := _player.motor.data.velocity
	var hops := _data().hops_left
	_step(NONE, BLOCK, PI)
	_check("facing back in the air adds forward speed", _player.motor.data.velocity.z < before.z - 5.0 and _speed() <= 20.01 and _data().hops_left == hops, "%.1f -> %.1f" % [before.z, _player.motor.data.velocity.z])

	await _flat()
	_step(NONE, BLOCK, 0.0, deg_to_rad(-89.0))
	var top := 0.0
	for i: int in 60:
		_step(NONE)
		top = maxf(top, _player.global_position.y)
	_check("aiming straight down rises over 4.5 m", top > 4.5 and top < 5.0, "%.2f m" % top)

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -4), Vector3(10, 4.5, 1))], Vector3(0, 0.02, 0))
	_use(CLASS)
	_steps(5, NONE)
	_step(FORWARD, BLOCK, 0.0, deg_to_rad(-89.0))
	for i: int in 90:
		_step(FORWARD)
	_check("clears a 4.5 m wall", _player.global_position.z < -5.0, _player.global_position)

	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200))], Vector3(0, 0.02, 0))
	_use(CLASS)
	_steps(5, NONE)
	top = 0.0
	for i: int in 300:
		_step(NONE, BLOCK, 0.0, deg_to_rad(-89.0))
		top = maxf(top, _player.global_position.y)
	_check("holding it cannot fly up and away", top < 7.0, "%.2f m" % top)
	_use("res://classes/original.tres")
	_steps(60, NONE)
	_step(NONE, BLOCK)
	_check("the rifle has no push", _state("Ground") and _player.weapons.data.ammo == 24, _player.weapons.data.ammo)


## Right click is the Flint-Knock, every five seconds, and nothing aims.
func _flint() -> void:
	await _flat()
	var weapon := _player.weapons
	var tuning := weapon.shotgun_tuning
	var flints := [0]
	var most_aim := [0.0]
	weapon.flint_fired.connect(func() -> void: flints[0] += 1)
	_step(NONE, BLOCK)
	_check("right click fires a Flint-Knock with one shell", flints[0] == 1 and weapon.data.ammo == 5 and weapon.cooling(WeaponHolder.Kit.SHOTGUN) == 300, weapon.cooling(WeaponHolder.Kit.SHOTGUN))
	for i: int in 400:
		_step(NONE, BLOCK)
		most_aim[0] = maxf(most_aim[0], weapon.data.aim)
	_check("holding it down neither aims nor fires again", flints[0] == 1 and most_aim[0] == 0.0 and weapon.data.ammo == 5, flints[0])
	_step(NONE)
	_step(NONE, BLOCK)
	var ticks := 0
	while flints[0] == 2 and ticks < 400:
		ticks += 1
		_step(NONE, BLOCK if ticks % 2 else 0)
	_check("clicking all the time fires every 5 seconds", absi(ticks - 300) <= 1, "%d ticks" % ticks)
	_steps(60, NONE)
	_step(NONE, FIRE)
	_check("the usual shot does not wait for it", weapon.data.ammo == 2 and flints[0] == 3, weapon.data.ammo)

	# Neither a reload nor another weapon brings it back.
	var left := weapon.cooling(WeaponHolder.Kit.SHOTGUN)
	_step(NONE, InputCommand.Action.RELOAD)
	_steps(99, NONE)
	_check("a reload does not reset it", weapon.data.ammo == 6 and weapon.cooling(WeaponHolder.Kit.SHOTGUN) == left - 100, weapon.cooling(WeaponHolder.Kit.SHOTGUN))
	_step(NONE, InputCommand.Action.SWAP_KIT)
	_steps(49, NONE)
	_step(NONE, InputCommand.Action.SWAP_KIT)
	_steps(29, NONE)
	_check("it goes on while another weapon is out", weapon.data.kit == WeaponHolder.Kit.SHOTGUN and weapon.cooling(WeaponHolder.Kit.SHOTGUN) == left - 180, weapon.cooling(WeaponHolder.Kit.SHOTGUN))
	_step(NONE, BLOCK)
	_steps(20, NONE)
	_check("and a click does nothing until then", flints[0] == 3 and weapon.data.ammo == 6, flints[0])
	_player.weapons.reset()
	_check("coming back to life resets it", weapon.cooling(WeaponHolder.Kit.SHOTGUN) == 0, weapon.cooling(WeaponHolder.Kit.SHOTGUN))

	await _flat()
	weapon = _player.weapons
	flints[0] = 0
	weapon.flint_fired.connect(func() -> void: flints[0] += 1)
	_step(NONE, FIRE)
	_step(NONE)
	_step(NONE, BLOCK)
	_steps(60, NONE)
	_check("a click during the pump fires as soon as it is ready", flints[0] == 1 and weapon.data.ammo == 4, "%d shots" % flints[0])
	var gun := weapon.shotgun
	_check("the blast is tighter and reaches further", tuning.flint_spread == 2.5 and is_equal_approx(gun.flint_damage_at(18.0), tuning.damage)
			and gun.flint_damage_at(19.0) < tuning.damage and is_equal_approx(gun.flint_damage_at(45.0), tuning.damage_at_falloff_end), gun.flint_damage_at(30.0))

	# Full health survives it, wherever it hits.
	for case: Array in [[1.0, 1.62], [1.5, 1.2], [3.0, 1.62], [8.0, 1.2]]:
		var least := 5.0
		for i: int in 8:
			await _range(case[0])
			_use(CLASS)
			_steps(3 + i, NONE)
			_step(NONE, BLOCK, 0.0, atan2(float(case[1]) - _player.motor.eye_position().y, case[0]))
			least = minf(least, _dummy().health.current)
		_check("%.1f m, aimed %.2f m high: 80 of 100 at most" % case, least == 1.0, "%.1f left" % least)
	await _range(25.0)
	_use(CLASS)
	_step(NONE, BLOCK, 0.0, -0.02)
	_check("it still hurts at 25 m", _dummy().health.current <= 4.0, _dummy().health.current)


## Shells go in one by one, and a shot can cut it short.
func _reload() -> void:
	await _flat()
	var weapon := _player.weapons
	var each := Ticks.from_seconds(weapon.shotgun_tuning.reload_time)
	var shells := [0]
	var shots := [0]
	var flints := [0]
	weapon.reload_finished.connect(func() -> void: shells[0] += 1)
	weapon.volley_fired.connect(func(_all: Array[ShotResult]) -> void: shots[0] += 1)
	weapon.flint_fired.connect(func() -> void: flints[0] += 1)
	weapon.data.ammo = 4
	_step(NONE, InputCommand.Action.RELOAD)
	var counts: Array[int] = []
	var times: Array[int] = []
	for i: int in 200:
		_step(NONE)
		if counts.is_empty() or counts[-1] != weapon.data.ammo:
			counts.append(weapon.data.ammo)
			times.append(i + 1)
	_check("only the two missing shells go in, one by one", counts == [4, 5, 6] and shells[0] == 2 and weapon.data.reload_ticks == 0, counts)
	_check("each takes 0.35 s", times[1] == each and times[2] == each * 2 and each == 21, times)
	_step(NONE, InputCommand.Action.RELOAD)
	_check("a full shotgun does not reload", weapon.data.reload_ticks == 0, weapon.data.reload_ticks)

	for button: int in [FIRE, BLOCK]:
		var title := "left click" if button == FIRE else "right click"
		weapon.data.ammo = 1
		weapon.data.cooling_ticks.fill(0)
		shots[0] = 0
		_step(NONE)
		_step(NONE, InputCommand.Action.RELOAD)
		_steps(8, NONE)
		_step(NONE, button)
		_steps(6, NONE)
		_check("%s does nothing before the first shell" % title, shots[0] == 0 and weapon.data.reload_ticks > 0 and weapon.data.ammo == 1, weapon.data.ammo)
		_steps(each, NONE)
		_check("and is not remembered", shots[0] == 0 and weapon.data.ammo == 2 and weapon.data.reload_ticks > 0, weapon.data.ammo)
		_step(NONE, button)
		_check("after it, %s fires at once and the reload is over" % title, shots[0] == 1 and weapon.data.ammo == 1 and weapon.data.reload_ticks == 0, weapon.data.ammo)
		_steps(60, NONE)
		_check("and nothing more goes in", weapon.data.ammo == 1 and shots[0] == 1, weapon.data.ammo)
	_check("the right click was a Flint-Knock", flints[0] == 1, flints[0])
	_step(NONE, InputCommand.Action.RELOAD)
	_steps(each + 3, NONE)
	_step(NONE, BLOCK)
	_check("while it is not ready, right click does not stop the reload", weapon.data.reload_ticks > 0 and weapon.data.ammo == 2, weapon.data.ammo)

	# Right after a shot the gun has to get ready first, but the click counts.
	weapon.data.ammo = 2
	weapon.data.reload_ticks = 0
	_steps(60, NONE)
	shots[0] = 0
	_step(NONE, FIRE)
	_step(NONE, InputCommand.Action.RELOAD)
	_steps(each + 2, NONE)
	_step(NONE, FIRE)
	_check("a shot never comes faster than usual", shots[0] == 1 and weapon.data.reload_ticks == 0, shots[0])
	_steps(30, NONE)
	_check("but it does come", shots[0] == 2 and weapon.data.ammo == 1, weapon.data.ammo)

	# Another weapon: what is in stays in.
	_steps(60, NONE)
	_step(NONE, InputCommand.Action.RELOAD)
	_steps(each * 2 + 5, NONE)
	_step(NONE, InputCommand.Action.SWAP_KIT)
	_steps(60, NONE)
	_step(NONE, InputCommand.Action.SWAP_KIT)
	_steps(60, NONE)
	_check("changing weapons keeps the shells that are in", weapon.holds_shotgun() and weapon.data.ammo == 3 and weapon.data.reload_ticks == 0, weapon.data.ammo)

	# Empty: it starts by itself, and holding the button down loads all.
	weapon.data.ammo = 1
	shots[0] = 0
	_step(NONE, FIRE)
	_steps(3, NONE, FIRE)
	_check("an empty shotgun reloads by itself", shots[0] == 1 and weapon.data.reload_ticks > 0, weapon.data.reload_ticks)
	_steps(each * 6 - 4, NONE, FIRE)
	_check("holding the button does not stop it", shots[0] == 1 and weapon.data.ammo == 5, weapon.data.ammo)


func _keys() -> void:
	await _flat()
	var original: MobilityClass = load("res://classes/original.tres")
	for case: Array in [[_key(KEY_Q), SATCHEL, 0], [_mouse(MOUSE_BUTTON_XBUTTON1), SATCHEL, 0], [_key(KEY_F), InputCommand.Action.SWAP_KIT, 0]]:
		var got: Array[int] = []
		for mobility: MobilityClass in [load(CLASS), original]:
			_player.set_class(mobility)
			_player.input._tapped = 0
			var buttons := 0
			for action: StringName in _player.input.bindings:
				if (case[0] as InputEvent).is_action_pressed(action):
					buttons |= _player.input.bindings[action]
			got.append(buttons)
		_check("%s" % (case[0] as InputEvent).as_text(), got == [case[1], case[2]], got)


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return event


func _chaos() -> void:
	for map: Array in [["res://world/arena.tscn", Vector2(26, 32), 9.0], ["res://world/movement_test_room.tscn", Vector2(40, 40), 7.0]]:
		for test_seed: int in 5:
			await _load_map(map[0], Vector3(0, 0.02, 29))
			_use(CLASS)
			_chaos_run(map, test_seed, [JUMP, SATCHEL], [CROUCH, FIRE, BLOCK, InputCommand.Action.SWAP_KIT, InputCommand.Action.DASH])
