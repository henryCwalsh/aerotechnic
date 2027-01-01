extends GameTest
## Checks satchels, the bunny hop, the wall kick, the shotgun and their keys.
## Groups: satchel reach hop wallkick kicklimit speedcap shotgun push scope keys chaos

const SATCHEL: int = InputCommand.Action.SATCHEL
const BLOCK: int = InputCommand.Action.BLOCK
const FIRE: int = InputCommand.Action.FIRE
const CLASS: String = "res://classes/new_class.tres"
const DOWN: float = -1.5


func _groups() -> Dictionary[String, Callable]:
	return {"satchel": _satchel, "reach": _reach, "hop": _hop, "wallkick": _wall_kick, "kicklimit": _kick_limit, "speedcap": _speed_cap, "shotgun": _shotgun, "push": _push, "scope": _scope, "keys": _keys, "chaos": _chaos}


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
	_steps(125, NONE)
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
	_check("waits for the pump", _player.weapons.data.ammo == 5, _player.weapons.data.ammo)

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


## Right click: one push shot per reload, and the iron sight after it.
func _scope() -> void:
	await _flat()
	var weapon := _player.weapons
	var pushes := [0]
	weapon.push_fired.connect(func() -> void: pushes[0] += 1)
	_step(NONE, BLOCK)
	_steps(80, NONE, BLOCK)
	_check("holding on after the push shot does not aim", pushes[0] == 1 and weapon.data.aim == 0.0 and weapon.data.ammo == 5, weapon.data.aim)
	_step(NONE)
	var hip := weapon.gun().spread(weapon.data, _player.motor)
	_steps(12, NONE, BLOCK)
	_check("the next right click aims", pushes[0] == 1 and weapon.data.aim == 1.0 and weapon.data.ammo == 5, weapon.data.aim)
	_check("aiming halves the spread", absf(weapon.gun().spread(weapon.data, _player.motor) - hip * 0.5) < 0.01, "%.2f -> %.2f degrees" % [hip, weapon.gun().spread(weapon.data, _player.motor)])
	_step(NONE, BLOCK | FIRE)
	_check("and it shoots normally from there", pushes[0] == 1 and weapon.data.ammo == 4 and _state("Ground"), weapon.data.ammo)

	_step(NONE, InputCommand.Action.SWAP_KIT)
	_steps(60, NONE)
	weapon.data.ammo = 1
	_step(NONE, InputCommand.Action.RELOAD)
	_steps(200, NONE)
	_step(NONE, InputCommand.Action.SWAP_KIT)
	_steps(60, NONE)
	_check("swapping guns, or reloading the sniper rifle, does not bring it back", weapon.data.kit == WeaponHolder.Kit.SHOTGUN and weapon.data.push_used, weapon.kit_name())

	_step(NONE, InputCommand.Action.RELOAD)
	_steps(60, NONE)
	_check("half a reload does not either", weapon.data.push_used and weapon.data.reload_ticks > 0, weapon.data.reload_ticks)
	_steps(90, NONE, BLOCK)
	_check("a full one does, without firing by itself", not weapon.data.push_used and weapon.data.ammo == 6 and pushes[0] == 1 and weapon.data.aim == 0.0, pushes[0])
	_step(NONE)
	_step(NONE, FIRE)
	_step(NONE)
	_step(NONE, BLOCK)
	_steps(60, NONE, BLOCK)
	_check("a click during the pump fires as soon as it is ready", pushes[0] == 2 and weapon.data.ammo == 4, "%d pushes" % pushes[0])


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
