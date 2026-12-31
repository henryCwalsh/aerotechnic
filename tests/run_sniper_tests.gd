extends GameTest
## Checks the sniper rifle: damage, bolt, magazine, scope and swapping.
## Groups: damage bolt scope swapping

const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const RELOAD: int = InputCommand.Action.RELOAD
const SWAP: int = InputCommand.Action.SWAP_KIT
const CLASS: String = "res://classes/new_class.tres"


func _groups() -> Dictionary[String, Callable]:
	return {"damage": _damage, "bolt": _bolt, "scope": _scope, "swapping": _swapping}


func _sniper_range(distance: float) -> void:
	await _range(distance)
	_use(CLASS)
	_step(NONE, SWAP)
	_steps(30, NONE)


func _data() -> WeaponData:
	return _player.weapons.data


func _damage() -> void:
	for distance: float in [5.0, 40.0, 95.0]:
		for height: float in [1.0, 1.6]:
			await _sniper_range(distance)
			_steps(20, NONE, AIM)
			var pitch := atan2(height - _player.motor.eye_position().y, distance)
			_step(NONE, AIM, 0.0, pitch)
			_step(NONE, AIM | FIRE, 0.0, pitch)
			var head := height > 1.5
			_check("%d m, %.1f m up: %s" % [distance, height, "kills" if head else "3 ticks"], _shots.size() == 1
					and _shots[0].damage == (5.0 if head else 3.0) and _shots[0].killed == head,
					"%d shots, %.1f" % [_shots.size(), _shots[0].damage if _shots else 0.0])


func _bolt() -> void:
	await _sniper_range(50.0)
	var times: Array[int] = []
	for i: int in 400:
		var before := _shots.size()
		_step(NONE, FIRE if i % 3 == 0 else 0, 0.0, 0.5)
		if _shots.size() > before:
			times.append(i)
		if _data().reload_ticks > 0:
			break
	_check("five shots, then it reloads", times.size() == 5 and _data().reload_ticks > 0, times)
	var waits := range(1, times.size()).map(func(i: int) -> int: return times[i] - times[i - 1])
	_check("about 1.1 s to work the bolt", waits.min() >= 66 and waits.max() <= 70, waits)
	_check("the view finishes the bolt before the next shot",
			SniperView.BOLT_DELAY + SniperView.BOLT_TIME <= 1.0 / _player.weapons.sniper.tuning.shots_per_second, "")
	var ticks := 0
	while _data().reload_ticks > 0 and ticks < 300:
		_step(NONE)
		ticks += 1
	_check("reloads five in 2.6 s", _data().ammo == 5 and absi(ticks - 156) <= 2, "%d ticks, %d rounds" % [ticks, _data().ammo])


func _scope() -> void:
	await _sniper_range(50.0)
	var ticks := 0
	while _data().aim < 1.0 and ticks < 60:
		_step(NONE, AIM)
		ticks += 1
	_check("scopes in within 0.1 s", ticks <= 6, "%d ticks" % ticks)
	var move := _player.motor
	_check("exact through the scope, not from the hip", _player.weapons.gun().spread(_data(), move) == 0.0, _player.weapons.gun().spread(_data(), move))
	_steps(10, NONE)
	_check("and loose from the hip", _data().aim == 0.0 and _player.weapons.gun().spread(_data(), move) >= 3.0, _player.weapons.gun().spread(_data(), move))
	_steps(10, NONE, AIM)
	_step(NONE, AIM | RELOAD)
	_step(NONE, AIM | FIRE)
	_steps(10, NONE, AIM)
	_step(NONE, AIM | RELOAD)
	_steps(12, NONE, AIM)
	_check("reloading takes the scope down", _data().aim == 0.0, _data().aim)


func _swapping() -> void:
	await _sniper_range(50.0)
	_step(NONE, FIRE, 0.0, 0.5)
	_check("one round gone", _data().ammo == 4, _data().ammo)
	_step(NONE, SWAP)
	_steps(25, NONE)
	_check("the shotgun is full", _data().kit == WeaponHolder.Kit.SNIPER_SHOTGUN and _data().ammo == 6, _data().ammo)
	_step(NONE, FIRE, 0.0, 0.5)
	_step(NONE, SWAP)
	_steps(25, NONE)
	_check("the sniper rifle remembers its rounds", _data().kit == WeaponHolder.Kit.SNIPER and _data().ammo == 4, _data().ammo)
	_step(NONE, SWAP)
	_steps(25, NONE)
	_check("and so does the shotgun", _data().ammo == 5, _data().ammo)
	_steps(60, NONE)
	_step(NONE, SWAP)
	_steps(25, NONE)
	_step(NONE, FIRE, 0.0, 0.5)
	var shots := _shots.size()
	for i: int in 2:
		_step(NONE, SWAP)
		_steps(13, NONE)
	_step(NONE, FIRE, 0.0, 0.5)
	_check("swapping does not skip the bolt", _shots.size() == shots, _shots.size() - shots)
	_player.respawn()
	_steps(5, NONE)
	_check("both are full after respawning", _player.weapons.ammo_of(WeaponHolder.Kit.SNIPER) == 5 and _player.weapons.ammo_of(WeaponHolder.Kit.SNIPER_SHOTGUN) == 6, _data().stored_ammo)
