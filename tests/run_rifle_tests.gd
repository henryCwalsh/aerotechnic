extends GameTest
## Checks aiming down the sight, leaning, recoil and how the rifle answers clicks.
## Groups: aimdown lean leanhits settle clicks aimbalance

const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const RELOAD: int = InputCommand.Action.RELOAD
const SWAP: int = InputCommand.Action.SWAP_KIT
const LEFT: int = InputCommand.Action.LEAN_LEFT
const RIGHT: int = InputCommand.Action.LEAN_RIGHT


func _groups() -> Dictionary[String, Callable]:
	return {"aimdown": _aim_down, "lean": _lean, "leanhits": _lean_hits, "settle": _settle,
		"clicks": _clicks, "aimbalance": _aim_balance}


func _aim_down() -> void:
	await _range(20.0)
	var hip := _spread()
	var ticks := 0
	while _data().aim < 1.0 and ticks < 60:
		_step(NONE, AIM)
		ticks += 1
	_check("the sight is up in 0.16 s", ticks == 10, "%d ticks" % ticks)
	_check("aiming is much more accurate", _spread() < hip * 0.3, "%.2f -> %.2f degrees" % [hip, _spread()])
	_steps(40, FORWARD, AIM)
	_check("walks slower while aiming", absf(_speed() - 5.2) < 0.1, "%.1f m/s" % _speed())
	_steps(30, NONE, AIM)
	_step(NONE, AIM | FIRE)
	var kick := _data().recoil.y
	_step(NONE, AIM | RELOAD)
	_steps(12, NONE, AIM)
	_check("reloading takes the sight down", _data().aim == 0.0 and _data().reload_ticks > 0, _data().aim)
	_steps(150, NONE, AIM)
	_check("and it comes back up after", _data().aim == 1.0 and _data().ammo == 24, _data().aim)
	_steps(30, NONE)
	_step(NONE, FIRE)
	_check("less kick while aiming", kick < _data().recoil.y * 0.8, "%.2f, %.2f from the hip" % [rad_to_deg(kick), rad_to_deg(_data().recoil.y)])
	_steps(20, NONE, AIM)
	_step(NONE, SWAP | AIM)
	_steps(30, NONE, AIM)
	_check("the sword blocks with the same button", _data().aim == 0.0 and _data().blocking, _data().aim)
	_player.set_class(load("res://classes/new_class.tres"))
	_step(NONE, SWAP)
	_steps(60, NONE)
	_steps(30, NONE, AIM | RIGHT)
	_check("the shotgun does not lean, or aim before its push shot", _data().aim == 0.0 and _move().lean == 0.0, _data().aim)


func _lean() -> void:
	await _range(20.0)
	var upright := _player.motor.eye_position()
	_steps(12, NONE, RIGHT)
	var moved := _player.motor.eye_position() - upright
	_check("leans to the right", absf(moved.x - 0.38) < 0.01 and moved.y < 0.0 and _player.global_position.x == 0.0, moved)
	_step(NONE, RIGHT | FIRE)
	_check("bullets start at the eyes", _shots[-1].from.is_equal_approx(_player.motor.eye_position()), _shots[-1].from)
	_steps(24, NONE, LEFT)
	_check("leans to the left", _player.motor.eye_position().x < upright.x - 0.37, _player.motor.eye_position().x)
	_steps(12, NONE, LEFT | RIGHT)
	_check("both keys stand straight", _move().lean == 0.0, _move().lean)
	_steps(30, FORWARD, RIGHT)
	_check("walks slower while leaning", absf(_speed() - 4.8) < 0.1, "%.1f m/s" % _speed())
	_step(NONE, RIGHT | JUMP)
	_steps(14, NONE, RIGHT)
	_check("straightens up in the air", _move().lean == 0.0 and not _move().grounded, _move().lean)

	# A wall close by. The eyes must stay out of it, wherever you turn.
	await _new_world([_box(Vector3(0, -1, 0), Vector3(90, 1, 90)), _box(Vector3(1.0, 0, 0), Vector3(1, 4, 8))], Vector3(0.05, 0.02, 0))
	var closest := 9.0
	for i: int in 240:
		_step(NONE, RIGHT, i * 0.05)
		if i > 12:
			closest = minf(closest, 0.5 - _player.motor.eye_position().x)
	_check("never puts the eyes in a wall", closest > 0.13 and closest < 0.2, "%.2f m away" % closest)
	for share: float in [0.0, 0.2, 0.5, 0.9, 1.0]:
		if absf(MovementMotor.eased_lean(MovementMotor.lean_for(share)) - share) > 0.001:
			_check("lean_for undoes eased_lean", false, share)

	await _range(60.0)
	_steps(5, NONE, RIGHT | AIM)
	var move := _player.motor.data.copy()
	var weapon := _data().copy()
	var tick := _player.current_tick
	var ends: Array[Array] = []
	for run: int in 2:
		_player.motor.restore(move)
		_player.weapons.data = weapon.copy()
		_player.current_tick = tick
		_shots.clear()
		_steps(30, FORWARD, RIGHT | AIM | FIRE)
		_steps(20, NONE, LEFT | FIRE)
		ends.append(_shots.map(func(shot: ShotResult) -> Vector3: return shot.to))
	_check("replay from saved state matches", ends[0].size() > 5 and ends[0] == ends[1], ends[0].size())


## A leaning player's head is outside their capsule and must still be hit.
func _lean_hits() -> void:
	await _range(8.0)
	_player.motor.teleport(Vector3(0, 0.02, 0))
	await physics_frame
	await physics_frame
	_steps(20, NONE)
	var head := Vector3(0.38, 1.59, 0)
	_check("nothing beside a player who stands straight", _shoot_at(head + Vector3(0.12, 0, 0)).damage == 0.0, "")
	_steps(12, NONE, RIGHT)
	var hit := _shoot_at(head + Vector3(0.12, 0, 0))
	_check("the leaning head can be hit", hit.headshot and hit.damage > 20.0, hit.damage)
	hit = _shoot_at(Vector3(0.44, 1.22, 0))
	_check("the shoulder counts as the body", hit.damage > 0.0 and not hit.headshot, hit.damage)
	hit = _shoot_at(Vector3(0, 1.62, 0))
	_check("no headshot where the head was", not hit.headshot, hit.damage)
	_check("not hit past the head", _shoot_at(head + Vector3(0.25, 0, 0)).damage == 0.0, "")
	_world.add_child(_box(Vector3(0.0, 0, -4), Vector3(4, 4, 0.3)))
	await physics_frame
	await physics_frame
	_check("walls still protect", _shoot_at(head).damage == 0.0, "")


func _settle() -> void:
	# Pulling down during a burst keeps the aim where it was held.
	await _range(20.0)
	var pitch := 0.0
	for i: int in 60:
		pitch = -_data().recoil.y
		_step(NONE, FIRE, 0.0, pitch)
	var held := pitch + _data().recoil.y
	var lowest := 9.0
	for i: int in 60:
		_step(NONE, 0, 0.0, pitch)
		lowest = minf(lowest, pitch + _data().recoil.y)
	_check("the aim does not sink after a held burst", rad_to_deg(held - lowest) < 0.6 and _data().recoil.y > 0.03,
			"%.2f degrees, recoil %.2f stays" % [rad_to_deg(held - lowest), rad_to_deg(_data().recoil.y)])
	# The real input moves it into the look angles, without moving the view.
	var before := pitch + _data().recoil.y
	_player.input.pitch = pitch
	var command := _player.input.sample(_player.current_tick)
	command.buttons = InputCommand.Action.SETTLE
	_player.simulate_tick(command)
	_check("and goes into the look angles", _data().recoil == Vector2.ZERO and absf(_player.input.pitch - before) < 0.0001
			and _player.previous_recoil == Vector2.ZERO, "%.4f, %.4f" % [_player.input.pitch, before])
	# Without pulling, it all comes back.
	await _range(20.0)
	_steps(60, NONE, FIRE)
	_steps(45, NONE)
	_check("an unheld burst settles fully", _data().recoil == Vector2.ZERO, rad_to_deg(_data().recoil.y))


func _clicks() -> void:
	# Quick clicks that are let go before the rifle is ready.
	await _range(20.0)
	for i: int in 10:
		_step(NONE, FIRE)
		_steps(3, NONE)
		_step(NONE, FIRE)
		_steps(15, NONE)
	_check("no quick click is lost", _shots.size() == 20, "%d of 20" % _shots.size())
	_shots.clear()
	_player.weapons.data.ammo = 24
	_step(NONE, FIRE)
	_steps(40, NONE)
	_check("one click is one bullet", _shots.size() == 1, _shots.size())


## With aiming, the gun still wins at range and the sword up close.
func _aim_balance() -> void:
	for setup: Array in [[30.0, false, false], [12.0, false, true], [6.0, true, true]]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200))], Vector3(0, 0.02, 0))
		var gunner := _player
		var charger := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
		charger.position = Vector3(0, 0.02, -float(setup[0]))
		_world.add_child(charger)
		charger.set_physics_process(false)
		_drive(charger, NONE, SWAP, PI)
		for i: int in 25:
			_drive(charger, NONE, 0, PI)
			_drive(gunner, NONE, AIM, 0.0)
		if setup[0] == 12.0:
			gunner.weapons.data.ammo = 0
		await physics_frame
		await physics_frame
		var ticks := 0
		while gunner.health.is_alive() and charger.health.is_alive() and ticks < 480:
			await physics_frame
			var gap := gunner.global_position.distance_to(charger.global_position)
			_drive(charger, FORWARD if gap > 1.5 else NONE, FIRE if gap < 2.6 else AIM if setup[1] else 0, PI)
			var look := charger.global_position + Vector3.UP * 1.62 - gunner.motor.eye_position()
			var recoil := gunner.weapons.data.recoil
			_drive(gunner, NONE, FIRE | AIM, atan2(-look.x, -look.z) - recoil.x,
					atan2(look.y, Vector2(look.x, look.z).length()) - recoil.y)
			ticks += 1
		var sword_won := not gunner.health.is_alive()
		_check("%.0f m, aiming at the head -> %s wins" % [setup[0], "sword" if setup[2] else "gun"], sword_won == bool(setup[2]) and ticks < 480,
				"%.2f s, gunner %d hp, sword %d hp" % [ticks / 60.0, gunner.health.current, charger.health.current])


# --- Helpers ---

func _data() -> WeaponData:
	return _player.weapons.data


func _move() -> MoveData:
	return _player.motor.data


func _spread() -> float:
	return _player.weapons.rifle.spread(_data(), _player.motor)


## One bullet from the dummy, 8 m in front of the player.
func _shoot_at(target: Vector3) -> ShotResult:
	_player.health.current = 100.0
	var from := Vector3(target.x, target.y, -7.0)
	return Hitscan.fire(_dummy(), from, (target - from).normalized(), 50.0,
			func(_distance: float) -> float: return 18.0, 0, 1.0, 1.25)
