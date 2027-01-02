extends GameTest
## Checks the sniper rifle: damage, bolt, magazine, scope and swapping.
## Groups: damage bolt scope swapping noscope

const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const RELOAD: int = InputCommand.Action.RELOAD
const SWAP: int = InputCommand.Action.SWAP_KIT
const CLASS: String = "res://classes/new_class.tres"


func _groups() -> Dictionary[String, Callable]:
	return {"damage": _damage, "bolt": _bolt, "scope": _scope, "swapping": _swapping, "noscope": _no_scope}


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
	_check("the shotgun is full", _data().kit == WeaponHolder.Kit.SHOTGUN and _data().ammo == 6, _data().ammo)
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
	_check("both are full after respawning", _player.weapons.ammo_of(WeaponHolder.Kit.SNIPER) == 5 and _player.weapons.ammo_of(WeaponHolder.Kit.SHOTGUN) == 6, _data().stored_ammo)


## One kill through the real feed, alone against a target: scopes in for so many
## ticks, fires with the last of them, and holds these buttons afterwards.
## Returns the feed's newest line.
func _feed_kill(scoping: int, head: bool, after: int = 0, kit_class: String = CLASS) -> Variant:
	await _range(3.0)
	_use(kit_class)
	if kit_class == CLASS:
		_step(NONE, SWAP)
	_steps(30, NONE)
	var feed: Variant = load("res://ui/kill_feed.gd").new()
	feed.player = _player
	_world.add_child(feed)
	feed.set_physics_process(false)
	HealthComponent.take_deaths()
	_dummy().health.current = 0.5
	var pitch := atan2((1.62 if head else 1.0) - _player.motor.eye_position().y, 3.0)
	for i: int in scoping - 1:
		_step(NONE, AIM, 0.0, pitch)
	_step(NONE, FIRE | (AIM if scoping else 0), 0.0, pitch)
	# What the eye saw with that shot, without waiting for the next tick.
	var view := _player.get_node(^"PlayerView") as PlayerView
	_player.previous_aim = _data().aim
	await process_frame
	await process_frame
	var saw_scope := view.in_scope()
	_steps(12, NONE, after)  # Only then does the feed hear of it.
	feed._physics_process(0.0)
	_check("one kill in the feed", feed._rows.size() == 1 and not _dummy().health.is_alive(), feed._rows.size())
	if feed._rows.is_empty():
		return null
	if kit_class == CLASS:
		_check("the same as the picture on the screen", feed._rows[0].no_scope != saw_scope, saw_scope)
	return feed._rows[0]


func _no_scope() -> void:
	var row: Variant = await _feed_kill(0, false)
	_check("from the hip: no scope", row.icon == "sniper" and row.no_scope and not row.headshot, "")
	row = await _feed_kill(0, true)
	_check("to the head: both icons", row.no_scope and row.headshot, "")
	row = await _feed_kill(20, false)
	_check("through the scope: nothing", row.icon == "sniper" and not row.no_scope and not row.headshot, "")
	row = await _feed_kill(20, true)
	_check("through the scope to the head: only that", not row.no_scope and row.headshot, "")
	for ticks: int in range(1, 7):
		row = await _feed_kill(ticks, false)
		_check("%d of 6 ticks into scoping" % ticks, row.no_scope == (ticks <= 3), row.no_scope)
	row = await _feed_kill(0, false, AIM)
	_check("scoping in right after changes nothing", row.no_scope and _data().aim == 1.0, _data().aim)
	row = await _feed_kill(20, false, 0)
	_check("nor does scoping out", not row.no_scope and _data().aim == 0.0, _data().aim)
	row = await _feed_kill(0, true, 0, "res://classes/original.tres")
	_check("another gun never has it", row.icon != "sniper" and not row.no_scope and row.headshot, row.icon)
	# The next death has nothing of the last shot.
	_dummy().health.reset(5.0)
	_dummy().health.apply_damage(10.0)
	_check("nothing is left over for other harm", not _dummy().health.killed_by_no_scope and not HealthComponent.no_scope, "")
