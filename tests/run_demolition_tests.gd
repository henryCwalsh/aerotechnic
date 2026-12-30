extends GameTest
## Checks satchels, the bunny hop, the wall kick, the shotgun and their keys.
## Groups: satchel hop wallkick shotgun keys chaos

const SATCHEL: int = InputCommand.Action.SATCHEL
const FIRE: int = InputCommand.Action.FIRE
const CLASS: String = "res://classes/new_class.tres"
const DOWN: float = -1.5


func _groups() -> Dictionary[String, Callable]:
	return {"satchel": _satchel, "hop": _hop, "wallkick": _wall_kick, "shotgun": _shotgun, "keys": _keys, "chaos": _chaos}


func _data() -> AbilityData:
	return _player.abilities.data


func _flat() -> void:
	await _flat_world()
	_player.set_class(load(CLASS))


func _satchel() -> void:
	await _flat()
	var eye := _player.motor.eye_position()
	_step(NONE, SATCHEL)
	_check("throws one of two", _data().satchel_stage == Satchel.Stage.FLYING and _data().satchel_charges == 1, _data().satchel_charges)
	_steps(12, NONE)
	var time := 12 / 60.0
	var drop := eye.y - _data().satchel_position.y
	var far := eye.z - _data().satchel_position.z
	_check("flies at 25 m/s and falls at 20.3 m/s²", absf(far - 25.0 * time) < 0.02 and absf(drop - 0.5 * 20.3 * time * time) < 0.02, "%.2f m far, %.2f m down" % [far, drop])
	_steps(40, NONE)
	_check("sticks to the floor", _data().satchel_stage == Satchel.Stage.STUCK and absf(_data().satchel_position.y) < 0.12, _data().satchel_position)
	var before := _player.global_position
	_step(NONE, SATCHEL)
	_check("the same button sets it off, too far away to launch", _data().satchel_stage == Satchel.Stage.NONE and _player.global_position.distance_to(before) < 0.01 and not _data().hop_ready, _player.global_position)
	var ticks := 0
	while _data().satchel_charges < 2 and ticks < 1000:
		_step(NONE)
		ticks += 1
	_check("recharges 7 s after the throw", absf(ticks + 53 - 420) <= 2, "%.2f s" % ((ticks + 53) / 60.0))

	await _flat()
	_steps(30, FORWARD)
	_step(FORWARD, SATCHEL, 0.0, DOWN)
	_step(FORWARD)
	_step(FORWARD, SATCHEL)
	_check("a quick second press waits for it to arm", _data().satchel_stage != Satchel.Stage.NONE, _data().satchel_ticks)
	_steps(4, FORWARD)
	_check("then launches forward and up", _state("Air") and _speed() > 20.0 and _player.motor.data.velocity.y > 13.0, _player.motor.data.velocity)
	_check("does not hurt the thrower", _player.health.current == _player.health.maximum, _player.health.current)
	var top := 0.0
	while _player.motor.data.velocity.y > 0.0:
		_step(NONE)
		top = maxf(top, _player.global_position.y)
	_check("rises 5 to 7 m", top > 5.0 and top < 7.0, "%.2f m" % top)

	await _flat()
	_step(NONE, SATCHEL, 0.0, deg_to_rad(-89.0))
	_steps(8, NONE)
	_step(NONE, SATCHEL)
	_check("straight up from right on top of it", _speed() < 0.5 and _player.motor.data.velocity.y > 14.0, _player.motor.data.velocity)

	await _flat()
	_step(NONE, SATCHEL, 0.0, deg_to_rad(-60.0))
	_steps(10, NONE)
	_player.motor.data.velocity = Vector3(0, -20, 0)
	_player.motor.data.grounded = false
	_step(NONE, SATCHEL)
	_check("falling does not weaken the launch", _player.motor.data.velocity.y > 14.0, _player.motor.data.velocity)
	_check("away from the blast", _player.motor.data.velocity.z > 14.0, _player.motor.data.velocity)

	for wall: bool in [false, true]:
		var extra: Array[GrayboxBlock] = []
		if wall:
			extra.append(_box(Vector3(0, 0, -6.0), Vector3(6, 4, 0.3)))
		await _range(8.0, extra)
		_player.set_class(load(CLASS))
		if wall:
			_player.abilities.data.satchel_stage = Satchel.Stage.STUCK
			_player.abilities.data.satchel_ticks = 20
			_player.abilities.data.satchel_position = Vector3(0, 0.5, -5.7)
		else:
			_step(NONE, SATCHEL)
			_steps(50, NONE)
		_step(NONE, SATCHEL)
		var health := _dummy().health.current
		_check("blast behind a wall does nothing" if wall else "a satchel on an enemy hurts it", (health < 100.0) != wall, health)


func _hop() -> void:
	await _flat()
	_steps(30, FORWARD)
	_step(FORWARD, SATCHEL, 0.0, DOWN)
	_steps(6, FORWARD)
	_step(FORWARD, SATCHEL)
	var arriving := 0.0
	var hopped := [false]
	_player.abilities.hopped.connect(func() -> void: hopped[0] = true)
	while not hopped[0] and _player.current_tick < 400:
		arriving = _speed()
		_step(FORWARD)
	_check("hops off the first landing", hopped[0] and _state("Air") and _player.motor.data.velocity.y > 6.5, _player.motor.data.velocity)
	_check("with 20% more speed", absf(_speed() / arriving - 1.2) < 0.01, "%.2f -> %.2f m/s" % [arriving, _speed()])
	var speed := _speed()
	while not _state("Ground") and _player.current_tick < 600:
		_step(FORWARD)
	_check("only once per satchel, keeping its speed until then", _state("Ground") and _speed() > speed - 0.3, "%.2f m/s" % _speed())
	await _flat()
	_steps(20, FORWARD)
	_steps(1, FORWARD, JUMP)
	_steps(60, FORWARD)
	_check("ordinary landings do not hop", _state("Ground"), _player.motor.state_name())


func _wall_kick() -> void:
	for case: Array in [["straight on", Vector2(0, 1), 0.0], ["at an angle", Vector2(0, 1), 0.8]]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -8), Vector3(100, 12, 1))], Vector3(0, 0.02, 0))
		_player.set_class(load(CLASS))
		var kicks := [0]
		_player.abilities.wall_kicked.connect(func(_normal: Vector3) -> void: kicks[0] += 1)
		for i: int in (40 if case[2] == 0.0 else 55):
			_step(case[1], 0, case[2])
		var along := absf(_player.motor.data.velocity.x)
		_step(case[1], JUMP, case[2])
		var ticks := 0
		while kicks[0] == 0 and ticks < 60:
			_step(case[1], 0, case[2])
			ticks += 1
		var velocity := _player.motor.data.velocity
		_check("kicks off %s" % case[0], kicks[0] == 1 and velocity.z >= 9.4 and velocity.y > 6.0, velocity)
		_check("keeps speed along the wall", absf(absf(velocity.x) - along) < 0.6, "%.1f -> %.1f" % [along, absf(velocity.x)])

	# Holding into one wall must not climb it.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -4), Vector3(100, 60, 1))], Vector3(0, 0.02, 0))
	_player.set_class(load(CLASS))
	var kicks := [0]
	_player.abilities.wall_kicked.connect(func(_normal: Vector3) -> void: kicks[0] += 1)
	_steps(10, FORWARD)
	var top := 0.0
	for i: int in 900:
		_step(FORWARD, JUMP if i % 2 == 0 and _player.motor.data.grounded else 0)
		top = maxf(top, _player.global_position.y)
	_check("one wall cannot be climbed", kicks[0] > 3 and top < 4.0, "%.2f m, %d kicks" % [top, kicks[0]])
	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200)), _box(Vector3(0, 0, -4), Vector3(100, 60, 1))], Vector3(0, 0.02, 0))
	_player.set_class(load(CLASS))
	_steps(60, FORWARD)
	_check("walking into a wall does not kick", _state("Ground"), _player.motor.state_name())


func _shotgun() -> void:
	for case: Array in [[3.0, 70.0, 84.0], [12.0, 10.0, 60.0], [25.0, 0.0, 10.0]]:
		await _range(case[0])
		_player.set_class(load(CLASS))
		var volleys: Array = []
		_player.weapons.volley_fired.connect(func(shots: Array[ShotResult]) -> void: volleys.append(shots))
		_step(NONE, FIRE, 0.0, -0.1 if case[0] < 5.0 else -0.04)
		var dealt := 100.0 - _dummy().health.current
		_check("%d m: damage" % case[0], volleys.size() == 1 and (volleys[0] as Array).size() == 14 and dealt >= case[1] and dealt <= case[2], dealt)
	var kick := rad_to_deg(_player.weapons.data.recoil.y)
	_check("kicks up 5 degrees", absf(kick - 5.0) < 0.4, kick)
	var ticks := 0
	while _player.weapons.data.reload_ticks == 0 and ticks < 600:
		_step(NONE, FIRE)
		ticks += 1
	_check("six shells at 1.25 a second, then reloads", _player.weapons.data.ammo == 0 and absf(ticks - 5 * 48) <= 3, "%d ticks" % ticks)
	_steps(125, NONE)
	_check("loaded again", _player.weapons.data.ammo == 6, _player.weapons.data.ammo)
	_player.set_class(load("res://classes/original.tres"))
	_check("the original class gets its rifle back", _player.weapons.rifle is not Shotgun and _player.weapons.data.ammo == 24, _player.weapons.data.ammo)


func _keys() -> void:
	await _flat()
	var original: MobilityClass = load("res://classes/original.tres")
	for case: Array in [[_key(KEY_Q), SATCHEL, InputCommand.Action.SWAP_KIT], [_mouse(MOUSE_BUTTON_XBUTTON1), SATCHEL, 0], [_key(KEY_F), InputCommand.Action.SWAP_KIT, 0]]:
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
			_player.set_class(load(CLASS))
			_chaos_run(map, test_seed, [JUMP, SATCHEL], [CROUCH, FIRE, InputCommand.Action.SWAP_KIT, InputCommand.Action.DASH])
