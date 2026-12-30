extends GameTest
## Checks the bow, the grenade launcher and how they compare to the rifle and sword.
## Groups: bow launcher newkits newbalance newchaos

const FIRE: int = InputCommand.Action.FIRE
const BLOCK: int = InputCommand.Action.BLOCK
const RELOAD: int = InputCommand.Action.RELOAD
const SWAP: int = InputCommand.Action.SWAP_KIT
const TAKE_GUN: int = InputCommand.Action.TAKE_GUN
const TAKE_SWORD: int = InputCommand.Action.TAKE_SWORD
const TAKE_BOW: int = InputCommand.Action.TAKE_BOW
const TAKE_LAUNCHER: int = InputCommand.Action.TAKE_LAUNCHER

var _hits: Array[ProjectileHit] = []


func _groups() -> Dictionary[String, Callable]:
	return {"bow": _bow, "launcher": _launcher, "newkits": _new_kits,
		"newbalance": _new_balance, "newchaos": _new_chaos}


func _bow() -> void:
	await _armed_range(10.0, TAKE_BOW)
	_steps(60, NONE, FIRE)
	_check("holding does not shoot", _hits.is_empty() and _player.weapons.data.projectiles.is_empty(), _player.weapons.data.draw_ticks)
	_step(NONE)
	_steps(30, NONE)
	_check("full draw does 60", _hits.size() == 1 and is_equal_approx(_hits[0].damage, 60.0), _damages())

	await _armed_range(10.0, TAKE_BOW)
	_steps(5, NONE, FIRE)
	_steps(30, NONE)
	_check("a tap shoots nothing", _hits.is_empty() and _player.weapons.data.draw_ticks == 0, _hits.size())
	_steps(20, NONE, FIRE)
	_steps(40, NONE)
	_check("half a draw is weaker", _hits.size() == 1 and _hits[0].damage > 25.0 and _hits[0].damage < 50.0, _damages())

	await _armed_range(10.0, TAKE_BOW)
	_steps(50, NONE, FIRE)
	_steps(2, NONE, FIRE | BLOCK)
	_steps(20, NONE, FIRE)
	_steps(30, NONE)
	_check("block lowers the bow without shooting", _hits.is_empty(), _hits.size())
	_steps(50, NONE, FIRE)
	_step(NONE, TAKE_GUN)
	_steps(30, NONE)
	_check("swapping lowers it too", _hits.is_empty() and _player.weapons.data.draw_ticks == 0, _hits.size())

	await _armed_range(10.0, TAKE_BOW, [_box(Vector3(0, 0, -5), Vector3(4, 4, 0.5))])
	_steps(50, NONE, FIRE)
	_steps(30, NONE)
	_check("walls stop arrows", _hits.size() == 1 and _hits[0].hit_world and _dummy().health.current == 100.0, _hits.size())

	await _armed_range(40.0, TAKE_BOW)
	_steps(50, NONE, FIRE)
	var start := _player.motor.eye_position()
	_step(NONE)
	var arrow := _player.weapons.data.projectiles[0]
	_steps(24, NONE)
	_check("arrows are fast and drop", start.z - arrow.position.z > 30.0 and arrow.position.y < start.y - 0.5,
			"%.1f m out, %.2f m down" % [start.z - arrow.position.z, start.y - arrow.position.y])
	_steps(20, NONE)

	await _armed_range(10.0, TAKE_BOW)
	_steps(50, NONE, FIRE, )
	_step(NONE)
	var saved := _player.weapons.data.copy()
	_steps(3, NONE)
	_check("a saved state keeps its own arrow", saved.projectiles.size() == 1
			and saved.projectiles[0].position != _player.weapons.data.projectiles[0].position, saved.projectiles.size())


func _launcher() -> void:
	await _armed_range(8.0, TAKE_LAUNCHER)
	_step(NONE, FIRE)
	_steps(40, NONE)
	_check("direct hit does 40", _hits.size() == 1 and is_equal_approx(_hits[0].damage, 40.0), _damages())

	await _armed_range(60.0, TAKE_LAUNCHER)
	var bounces: Array[Vector3] = []
	_player.weapons.grenade_bounced.connect(func(at: Vector3) -> void: bounces.append(at))
	_step(NONE, FIRE)
	var ticks := 0
	while _hits.is_empty() and ticks < 200:
		_step(NONE)
		ticks += 1
	_check("bounces, then goes off after 1.6 s", bounces.size() >= 1 and absi(ticks - 96) <= 1, "%d bounces, %d ticks" % [bounces.size(), ticks])
	_check("never sinks into the floor", _hits[0].position.y > 0.05, _hits[0].position)

	await _armed_range(60.0, TAKE_LAUNCHER)
	var fired: Array[int] = []
	_player.weapons.projectile_launched.connect(func(_kind: int) -> void: fired.append(_player.current_tick))
	_steps(240, NONE, FIRE)
	_check("4 grenades, 0.7 s apart, then a reload", fired.size() == 4 and fired[1] - fired[0] == 42
			and _player.weapons.data.reload_ticks > 0, fired)
	_steps(60, NONE)
	_check("reload fills it up", _player.weapons.data.grenades == 4, _player.weapons.data.grenades)

	# Straight down: the blast hurts the shooter, but only half as much.
	await _armed_range(60.0, TAKE_LAUNCHER)
	_step(NONE, FIRE, 0.0, -1.5)
	for i: int in 110:
		_step(NONE)
	var left := _player.health.current
	_check("your own grenade hurts a little", left < 100.0 and left >= 85.0, left)

	for wall: bool in [false, true]:
		var extra: Array[GrayboxBlock] = []
		if wall:
			extra.append(_box(Vector3(0, 0, -8.8), Vector3(4, 4, 0.2)))
		await _armed_range(10.0, TAKE_LAUNCHER, extra)
		_place_grenade(Vector3(0, 0.3, -8.4), 2)
		_steps(4, NONE)
		var health := _dummy().health.current
		_check("cover stops the blast" if wall else "blast hurts nearby", health == 100.0 if wall
				else health < 95.0 and health >= 70.0, health)


func _new_kits() -> void:
	await _flat_world()
	var weapons := _player.weapons
	var seen: Array[String] = []
	for button: int in [TAKE_BOW, TAKE_LAUNCHER, TAKE_SWORD, TAKE_GUN, SWAP, SWAP]:
		_step(NONE, button)
		_steps(25, NONE)
		seen.append(weapons.kit_name())
	_check("1 to 4 pick a weapon, swap goes back", seen == ["Bow", "Launcher", "Sword", "Gun", "Sword", "Gun"], seen)

	# Movement moves belong to the sword and the gun for now.
	for button: int in [TAKE_BOW, TAKE_LAUNCHER]:
		_step(NONE, button)
		_steps(25, NONE)
		var at := _player.global_position
		_step(NONE, InputCommand.Action.DASH)
		_step(NONE, InputCommand.Action.GRAPPLE)
		_check("%s has no dash, blink or grapple" % weapons.kit_name(), _player.global_position.distance_to(at) < 0.05
				and _player.abilities.data.harpoon == AbilityData.Harpoon.STOWED, _player.motor.state_name())

	# A sword block sends arrows and grenades back at the shooter.
	for button: int in [TAKE_BOW, TAKE_LAUNCHER]:
		var other := await _duel(6.0, button)
		for i: int in 130:
			var hold := FIRE if (i < 50 if button == TAKE_BOW else i == 0) else 0
			_drive(_player, NONE, hold, 0.0, _pitch_to(other, button))
			_drive(other, NONE, BLOCK, PI)
		_check("block sends the %s's shot back" % _player.weapons.kit_name(), _hits.is_empty()
				and other.health.current == 100.0 and _player.health.current < 100.0,
				"blocker %.0f, shooter %.0f" % [other.health.current, _player.health.current])

	# A block that breaks still sends the last one back. From behind it does nothing.
	for tired: bool in [true, false]:
		var other := await _duel(6.0, TAKE_BOW)
		for i: int in 110:
			if tired and i >= 40:
				other.stamina.current = minf(other.stamina.current, 4.0)
			_drive(_player, NONE, FIRE if i < 50 else 0, 0.0, _pitch_to(other, TAKE_BOW))
			_drive(other, NONE, BLOCK, PI if tired else 0.0)
		var safe := other if tired else _player
		var hit := _player if tired else other
		_check("a breaking block still deflects" if tired else "no deflecting from behind",
				safe.health.current == 100.0 and hit.health.current < 100.0,
				"shooter %.0f, blocker %.0f" % [_player.health.current, other.health.current])


## Perfect aim at a target that stands still, then against a charging sword.
func _new_balance() -> void:
	var times: Dictionary[int, Array] = {}
	for kit: int in [TAKE_GUN, TAKE_BOW, TAKE_LAUNCHER]:
		times[kit] = []
		for distance: float in [6.0, 15.0, 30.0]:
			await _armed_range(distance, kit)
			var ticks := 0
			while _dummy().health.is_alive() and ticks < 900:
				_shoot_at(_dummy(), kit)
				ticks += 1
			times[kit].append(snappedf(ticks / 60.0, 0.01))
	for i: int in 3:
		var gun: float = times[TAKE_GUN][i]
		_check("rifle kills fastest at %d m" % [6, 15, 30][i], gun < times[TAKE_BOW][i] and gun < times[TAKE_LAUNCHER][i],
				"rifle %.2f s, bow %.2f s, launcher %.2f s" % [gun, times[TAKE_BOW][i], times[TAKE_LAUNCHER][i]])
	for kit: int in [TAKE_BOW, TAKE_LAUNCHER]:
		for distance: float in [10.0, 25.0]:
			var sword := await _duel(distance, kit)
			var ticks := 0
			while _player.health.is_alive() and sword.health.is_alive() and ticks < 600:
				await physics_frame
				var gap := _player.global_position.distance_to(sword.global_position)
				_drive(sword, FORWARD if gap > 1.5 else NONE, FIRE if gap < 2.6 else 0, PI)
				_shoot_at(sword, kit)
				ticks += 1
			_check("%s against a sword running in from %d m has a winner" % [_player.weapons.kit_name(), distance], ticks < 600,
					"%s, %.2f s, shooter %d hp, sword %d hp" % ["sword wins" if sword.health.is_alive() else "shooter wins",
					ticks / 60.0, _player.health.current, sword.health.current])


func _new_chaos() -> void:
	for test_seed: int in [3, 4]:
		await _load_map("res://world/arena.tscn", Vector3(0, 0.02, 29))
		await _chaos_run(["res://world/arena.tscn", Vector2(30, 40), 8.0], test_seed,
				[FIRE, JUMP], [TAKE_BOW, TAKE_LAUNCHER, CROUCH, RELOAD, SWAP])


# --- Helpers ---

func _armed_range(distance: float, button: int, extra: Array[GrayboxBlock] = []) -> void:
	await _range(distance, extra)
	_take(button)


func _take(button: int) -> void:
	_hits = []
	_player.weapons.projectile_hit.connect(func(hit: ProjectileHit) -> void: _hits.append(hit))
	_step(NONE, button)
	_steps(25, NONE)


## A second player with the sword, facing this one.
func _duel(distance: float, button: int) -> Player:
	await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200))], Vector3(0, 0.02, 0))
	var other := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	other.position = Vector3(0, 0.02, -distance)
	_world.add_child(other)
	other.set_physics_process(false)
	_drive(other, NONE, TAKE_SWORD, PI)
	for i: int in 25:
		_drive(other, NONE, 0, PI)
	_take(button)
	await physics_frame
	await physics_frame
	return other


## Holds fire. The bow lets go at full draw.
func _shoot_at(target: Node3D, kit: int) -> void:
	var data := _player.weapons.data
	var full := kit == TAKE_BOW and _player.weapons.bow.draw_share(data) >= 1.0
	_drive(_player, NONE, 0 if full else FIRE, -data.recoil.x, _pitch_to(target, kit) - data.recoil.y)


## Aims up just enough for the drop.
func _pitch_to(target: Node3D, kit: int) -> float:
	var eye := _player.motor.eye_position()
	var away := Vector2(target.global_position.x - eye.x, target.global_position.z - eye.z).length()
	var up := target.global_position.y + 1.0 - eye.y
	if kit == TAKE_GUN:
		return atan2(up, away)
	var speed := _player.weapons.bow.tuning.speed_full if kit == TAKE_BOW else _player.weapons.launcher.tuning.speed
	var gravity := _player.weapons.bow.tuning.gravity if kit == TAKE_BOW else _player.weapons.launcher.tuning.gravity
	var pitch := 0.0
	for i: int in 8:
		var time := away / (speed * cos(pitch))
		pitch = atan2(up + 0.5 * gravity * time * time, away)
	return pitch


func _place_grenade(at: Vector3, ticks: int) -> void:
	var grenade := ProjectileData.new()
	grenade.kind = ProjectileData.Kind.GRENADE
	grenade.ticks_left = ticks
	_player.weapons.launch(grenade)
	grenade.position = at


func _damages() -> Array:
	return _hits.map(func(hit: ProjectileHit) -> float: return hit.damage)
