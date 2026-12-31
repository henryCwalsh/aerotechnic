extends GameTest
## Checks hover, blink, slide aim and the shooting dummy's aim.
## Groups: hover blink slideaim gunchaos aim escape

const FIRE: int = InputCommand.Action.FIRE
const BLINK: int = InputCommand.Action.DASH
const SWAP: int = InputCommand.Action.SWAP_KIT
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const DASH: int = InputCommand.Action.DASH
const ARENA: String = "res://world/arena.tscn"


func _groups() -> Dictionary[String, Callable]:
	return {"hover": _hover, "blink": _blink, "slideaim": _slide_aim,
		"gunchaos": _gun_chaos, "aim": _aim, "escape": _escape}


func _hover() -> void:
	await _flat_world()
	var full := _player.abilities.data.fuel
	_step(NONE, JUMP)
	_steps(30, NONE, JUMP)
	_check("holding the first jump does not hover", not _state("Hover") and _player.abilities.data.fuel == full, _player.motor.state_name())

	await _jump_then_hover()
	var start := _player.global_position.y
	_check("second press hovers", _state("Hover"), _player.motor.state_name())
	var ticks := 1
	while _state("Hover") and ticks < 300:
		_step(FORWARD, JUMP)
		ticks += 1
	_check("tank lasts 1.6 s", absf(ticks - 96) <= 2 and _player.abilities.data.fuel == 0.0,
			"%.2f s, climbed %.1f m, %.1f m/s forward" % [ticks / 60.0, _player.global_position.y - start, _speed()])
	_steps(5, NONE)
	_step(NONE, JUMP)
	_check("empty tank does not hover", not _state("Hover"), _player.motor.state_name())
	while not _player.motor.data.grounded:
		_step(NONE)
	_steps(25, NONE)
	var early := _player.abilities.data.fuel
	_steps(100, NONE)
	_check("refills on the ground after a pause", early == 0.0 and _player.abilities.data.fuel == full, "%.2f, then %.2f" % [early, _player.abilities.data.fuel])

	await _jump_then_hover()
	_steps(10, NONE, JUMP)
	_step(NONE)
	_check("letting go stops it and keeps the rest", _state("Air") and _player.abilities.data.fuel > 1.2, _player.abilities.data.fuel)

	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90))], Vector3(0, 12, 0))
	_steps(45, NONE)
	var falling := _player.motor.data.velocity.y
	_steps(30, NONE, JUMP)
	_check("catches a long fall", falling < -14.0 and _player.motor.data.velocity.y > 1.0, "%.1f -> %.1f m/s" % [falling, _player.motor.data.velocity.y])

	# A press just before landing must still be an early jump.
	await _flat_world()
	_step(NONE, JUMP)
	var air := 0
	while _state("Air"):
		_step(NONE)
		air += 1
	_step(NONE, JUMP)
	_steps(air - 4, NONE)
	_step(NONE, JUMP)
	var hovered := _state("Hover")
	_steps(6, NONE)
	_check("early jump before landing still works", not hovered and _player.motor.data.velocity.y > 3.0, _player.motor.data.velocity.y)

	await _flat_world()
	_step(NONE, SWAP)
	_steps(20, NONE)
	_step(NONE, JUMP)
	_steps(8, NONE)
	_step(NONE, JUMP)
	_check("sword kit cannot hover", _state("Air"), _player.motor.state_name())
	await _jump_then_hover()
	_step(NONE, JUMP | SWAP)
	_steps(2, NONE, JUMP)
	_check("swapping to the sword stops it", not _state("Hover"), _player.motor.state_name())

	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -8), Vector3(8, 4.5, 8))], Vector3(0, 0.02, 0))
	_steps(5, NONE)
	_step(NONE, JUMP)
	_steps(8, NONE)
	for i: int in 140:
		_step(FORWARD, JUMP)
	_check("hover plus mantle reaches a 4.5 m ledge", _player.global_position.y > 4.4, _player.global_position)


func _blink() -> void:
	await _flat_world()
	_steps(20, FORWARD)
	var start := _player.global_position
	_step(FORWARD, BLINK)
	var moved := _player.global_position.z - start.z
	_check("blinks about 7 m back, even running forward", moved > 6.8 and moved < 7.3, "%.2f m" % moved)
	_check("leaves it moving backwards", _player.motor.data.velocity.z > 5.0, _player.motor.data.velocity)
	var ticks := 1
	while ticks < 500:
		var before := _player.global_position
		_step(NONE, BLINK if ticks % 2 == 0 else 0)
		ticks += 1
		if _player.global_position.distance_to(before) > 3.0:
			break
	_check("2 s cooldown", absf(ticks - 121) <= 3, "%.2f s" % (ticks / 60.0))

	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, 3), Vector3(20, 4, 0.1))], Vector3(0, 0.02, 0))
	_step(NONE, BLINK)
	_check("stops at a thin wall", _player.global_position.z < 2.6 and _player.global_position.z > 2.3, _player.global_position)
	_steps(400, NONE)
	_steps(20, Vector2(0, -1))
	_step(NONE, BLINK)
	_check("back against a wall costs nothing", _player.abilities.data.blink_cooldown_ticks == 0, _player.abilities.data.blink_cooldown_ticks)

	await _ramp_world(6.0, 12.87, false)
	_steps(75, FORWARD)
	var low := _player.global_position.y
	_step(NONE, BLINK)
	_check("follows a ramp uphill", _player.global_position.y > low + 2.0 and _player.motor.data.grounded, "%.2f -> %.2f m" % [low, _player.global_position.y])
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(0, 0, -5), Vector3(8, 5, 12))], Vector3(0, 5.02, -1))
	_steps(3, NONE)
	_step(NONE, BLINK)
	_check("blinks off a ledge into the air", _state("Air") and _player.global_position.y > 4.5, _player.global_position)

	await _flat_world()
	_player.weapons.data.ammo = 5
	_step(NONE, InputCommand.Action.RELOAD)
	_step(NONE, BLINK)
	_check("reload continues through a blink", _player.weapons.data.reload_ticks > 100, _player.weapons.data.reload_ticks)

	await _load_map(ARENA, Vector3(0, 0.02, 20))
	var move := _player.motor.data.copy()
	var ability := _player.abilities.data.copy()
	var ends: Array[Array] = []
	for run: int in 2:
		_player.motor.restore(move)
		_player.abilities.data = ability.copy()
		_steps(20, FORWARD)
		_step(FORWARD, JUMP)
		_steps(6, FORWARD)
		_steps(30, Vector2(0.5, 1), JUMP)
		_step(NONE, BLINK, 0.7)
		_steps(40, FORWARD)
		ends.append([_player.global_position, _player.motor.data.velocity, _player.abilities.data.fuel])
	_check("replay from saved state matches", ends[0] == ends[1], ends[0])


func _slide_aim() -> void:
	await _flat_world()
	var standing := _player.weapons.rifle.spread(_player.weapons.data, _player.motor)
	_steps(20, FORWARD)
	var running := _player.weapons.rifle.spread(_player.weapons.data, _player.motor)
	_steps(4, FORWARD, CROUCH)
	var sliding := _player.weapons.rifle.spread(_player.weapons.data, _player.motor)
	_check("sliding is as steady as standing", _state("Slide") and is_equal_approx(sliding, standing) and running > standing * 2.0,
			"stand %.2f, run %.2f, slide %.2f degrees at %.1f m/s" % [standing, running, sliding, _speed()])


func _gun_chaos() -> void:
	for map: Array in [[ARENA, Vector2(26, 32), 9.0], ["res://world/movement_test_room.tscn", Vector2(40, 40), 7.0]]:
		for test_seed: int in 5:
			await _load_map(map[0], Vector3(0, 0.02, 29))
			_chaos_run(map, test_seed, [JUMP, BLINK, FIRE], [CROUCH, JUMP, InputCommand.Action.BLOCK,
					InputCommand.Action.LEAN_LEFT, InputCommand.Action.LEAN_RIGHT])


## How often the shooting dummy hits a player who moves in different ways.
func _aim() -> void:
	var rates: Dictionary[String, float] = {}
	for style: String in ["still", "running sideways", "changing direction", "sliding past", "old aim, changing direction"]:
		var hits := 0
		var shots := 0
		for test_seed: int in 8:
			await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200))], Vector3(-6 if style != "still" else 0, 0.02, 0))
			var shooter := (load("res://world/shooting_dummy.tscn") as PackedScene).instantiate() as ShootingDummy
			shooter.position = Vector3(0, 0.01, 14)
			_world.add_child(shooter)
			shooter.set_physics_process(false)
			shooter._random.seed = test_seed
			shooter._wander_time = test_seed * 7.3
			if style.begins_with("old"):
				var old := ShooterTuning.new()
				old.tracking_delay = 0.0
				old.turn_speed = 100000.0
				old.wander = 0.0
				shooter.set_shooter_tuning(old, RifleTuning.new())
			await physics_frame
			await physics_frame
			var random := RandomNumberGenerator.new()
			random.seed = test_seed
			var side := 1.0
			var last_ammo := shooter._ammo
			var health := [0]
			_player.health.damaged.connect(func(_amount: float) -> void: health[0] += 1)
			for i: int in 135:
				# Physics only moves bodies once per frame, so keep the body in step.
				PhysicsServer3D.body_set_state(_player.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _player.global_transform)
				if i % 5 == 0:
					await physics_frame
				shooter.simulate_tick()
				_player.health.current = 5.0
				if shooter._ammo < last_ammo:
					shots += 1
				last_ammo = shooter._ammo
				match style:
					"still":
						_step(NONE)
					"running sideways":
						_step(Vector2(1, 0))
					"sliding past":
						_step(Vector2(1, 0), CROUCH if i > 40 else 0)
					_:
						if i % 24 == 0:
							side = -side if random.randf() < 0.7 else side
						_step(Vector2(side, 0))
			hits += health[0]
		rates[style] = 100.0 * hits / maxi(1, shots)
		print("      %s: %.0f%% of %d shots hit" % [style, rates[style], shots])
	_check("still players are hit most", rates["still"] > rates["running sideways"] and rates["still"] > rates["changing direction"], rates["still"])
	_check("moving players are missed often, not always", rates["changing direction"] > 5.0 and rates["changing direction"] < 45.0
			and rates["running sideways"] > 10.0 and rates["running sideways"] < 65.0, rates["changing direction"])
	_check("clearly easier than before", rates["changing direction"] < rates["old aim, changing direction"] * 0.6, rates["old aim, changing direction"])


## Full kits on both sides, open ground, gunner reloading with perfect aim after.
func _escape() -> void:
	for distance: float in [6.0, 10.0, 15.0]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(300, 1, 300))], Vector3(0, 0.02, 0))
		var gunner := _player
		var chaser := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
		chaser.position = Vector3(0, 0.02, -distance)
		_world.add_child(chaser)
		chaser.set_physics_process(false)
		_drive(chaser, NONE, SWAP, PI)
		for i: int in 25:
			_drive(chaser, NONE, 0, PI)
			_drive(gunner, NONE, 0, 0.0)
		gunner.weapons.data.ammo = 0
		await physics_frame
		await physics_frame
		var ticks := 0
		while gunner.health.is_alive() and chaser.health.is_alive() and ticks < 480:
			await physics_frame
			var to_gunner := gunner.global_position - chaser.global_position
			var gap := to_gunner.length()
			var buttons := 0
			if gap < 2.6:
				buttons = FIRE
			elif chaser.motor.data.state != MovementMotor.StateId.GRAPPLE and gap < 21.0 and ticks % 2 == 0:
				# Dash first, and save the grapple for after the gunner blinks.
				var blinked := gunner.abilities.data.blink_cooldown_ticks > 0
				buttons = GRAPPLE if blinked or gap > 12.0 else DASH
			_drive(chaser, FORWARD if gap > 1.5 else NONE, buttons, atan2(-to_gunner.x, -to_gunner.z))
			var look := chaser.global_position + Vector3.UP - gunner.motor.eye_position()
			var recoil := gunner.weapons.data.recoil
			var escape := FIRE | (BLINK if gap < 3.0 and gunner.health.current < 5.0 else 0)
			_drive(gunner, Vector2(0, -1), escape, atan2(-look.x, -look.z) - recoil.x,
					atan2(look.y, Vector2(look.x, look.z).length()) - recoil.y)
			ticks += 1
		var winner := "sword" if not gunner.health.is_alive() else "gun"
		_check("%.0f m chase with full kits ends" % distance, ticks < 480, "%s wins in %.2f s, gunner %.1f ticks, sword %.1f ticks" % [
				winner, ticks / 60.0, gunner.health.current, chaser.health.current])


# --- Helpers ---

func _jump_then_hover() -> void:
	await _flat_world()
	_steps(20, FORWARD)
	_step(FORWARD, JUMP)
	_steps(8, FORWARD)
	_step(FORWARD, JUMP)
