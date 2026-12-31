extends GameTest
## Checks aiming down the sight, recoil and how the rifle answers clicks.
## Groups: aimdown settle clicks aimbalance

const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const RELOAD: int = InputCommand.Action.RELOAD
const SWAP: int = InputCommand.Action.SWAP_KIT


func _groups() -> Dictionary[String, Callable]:
	return {"aimdown": _aim_down, "settle": _settle,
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
	_steps(60, NONE)
	_steps(30, NONE, AIM)
	_check("the shotgun does not aim before its push shot", _data().aim == 0.0, _data().aim)

	await _range(60.0)
	_steps(5, NONE, AIM)
	var move := _player.motor.data.copy()
	var weapon := _data().copy()
	var tick := _player.current_tick
	var ends: Array[Array] = []
	for run: int in 2:
		_player.motor.restore(move)
		_player.weapons.data = weapon.copy()
		_player.current_tick = tick
		_shots.clear()
		_steps(30, FORWARD, AIM | FIRE)
		_steps(20, NONE, FIRE)
		ends.append(_shots.map(func(shot: ShotResult) -> Vector3: return shot.to))
	_check("replay from saved state matches", ends[0].size() > 5 and ends[0] == ends[1], ends[0].size())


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
				"%.2f s, gunner %.1f ticks, sword %.1f ticks" % [ticks / 60.0, gunner.health.current, charger.health.current])


# --- Helpers ---

func _data() -> WeaponData:
	return _player.weapons.data


func _spread() -> float:
	return _player.weapons.rifle.spread(_data(), _player.motor)
