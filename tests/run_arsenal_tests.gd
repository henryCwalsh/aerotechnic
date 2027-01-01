extends GameTest
## Checks the deagle, grimoire, railgun, Uzis, shuriken, golden gun and bola, and
## what a katana does about each of them.
## Groups: kills falloff clicks uzis charge burn credit bola escape slots katana stopped knock same wire shown chaos

const Kit := WeaponHolder.Kit
const Act := InputCommand.Action
const FIRE: int = InputCommand.Action.FIRE
const BLOCK: int = InputCommand.Action.BLOCK
const RIFLE: int = 4  # Places in Classes.LOADOUTS.
const FALCON: int = 2
const NEW: Array[int] = [Kit.DEAGLE, Kit.GRIMOIRE, Kit.RAILGUN, Kit.UZIS, Kit.SHURIKEN, Kit.GOLDEN, Kit.BOLA]

## The one who is shot at, or fights back.
var _other: Player
var _landed: Array[ProjectileHit] = []
var _returned: Array[ShotResult] = []


func _groups() -> Dictionary[String, Callable]:
	return {"kills": _kills, "falloff": _falloff, "clicks": _clicks, "uzis": _uzis, "charge": _charge, "burn": _burn, "credit": _credit,
		"bola": _bola, "escape": _escape, "slots": _slots, "katana": _katana, "stopped": _stopped, "knock": _knock, "same": _same, "wire": _wire, "shown": _shown, "chaos": _chaos}


# --- Helpers ---

func _data() -> WeaponData:
	return _player.weapons.data


## Gives a player this weapon as the second one, and takes it out.
func _arm(player: Player, kit: int, card: int = RIFLE) -> void:
	var build := AvatarBuild.new()
	build.kits.assign([Kit.GUN if kit != Kit.GUN else Kit.SNIPER, kit])
	player.use_build(build)
	_drive(player, NONE, Classes.LOADOUT_ACTIONS[card], 0.0)
	for i: int in 60:  # Each of the two takes a moment to come out.
		_drive(player, NONE, WeaponHolder.TAKE_ACTIONS.find_key(kit) if i == 29 else 0, 0.0)
	_check("holds the %s" % Kit.find_key(kit), player.weapons.data.kit == kit, player.weapons.data.kit)


## A dummy straight ahead, and this weapon in hand.
func _armed(distance: float, kit: int, extra: Array[GrayboxBlock] = []) -> void:
	await _range(distance, extra)
	_landed = []
	_player.weapons.projectile_hit.connect(func(hit: ProjectileHit) -> void: _landed.append(hit))
	_player.weapons.bolt_cast.connect(func(shot: ShotResult) -> void: _shots.append(shot))
	_arm(_player, kit)


## Two players who look at each other.
func _duel(distance: float, mine: int, theirs: int, card: int = RIFLE) -> void:
	_other = null
	await _flat_world()
	_shots = []
	_landed = []
	_returned = []
	_other = (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	_other.position = Vector3(0, 0.02, -distance)
	_world.add_child(_other)
	_other.set_physics_process(false)
	_player.weapons.fired.connect(func(shot: ShotResult) -> void: _shots.append(shot))
	_player.weapons.bolt_cast.connect(func(shot: ShotResult) -> void: _shots.append(shot))
	_player.weapons.projectile_hit.connect(func(hit: ProjectileHit) -> void: _landed.append(hit))
	_other.weapons.bullet_returned.connect(func(shot: ShotResult) -> void: _returned.append(shot))
	_arm(_player, mine)
	_arm(_other, theirs, card)
	await physics_frame
	await physics_frame
	HealthComponent.take_hits()
	HealthComponent.take_deaths()


## One tick for both of a duel, with each named as the one who acts.
func _both(mine: int, theirs: int = 0, move: Vector2 = NONE, height: float = 1.0) -> void:
	HealthComponent.acting = _player.health
	_player.stamina.current = 100.0
	_drive(_player, NONE, mine, -_data().recoil.x, _up(height, _other.global_position) - _data().recoil.y)
	HealthComponent.acting = _other.health
	_drive(_other, move, theirs, PI)
	HealthComponent.acting = null
	_player.health.burn_tick()
	_other.health.burn_tick()


## How far to look up to see this height at the target.
func _up(height: float, at: Vector3) -> float:
	var eye := _player.motor.eye_position()
	var away := Vector2(at.x - eye.x, at.z - eye.z).length()
	var pitch := atan2(height - eye.y, away)
	if _data().kit in [Kit.SHURIKEN, Kit.BOLA]:
		var tuning := (_player.weapons.shuriken if _data().kit == Kit.SHURIKEN else _player.weapons.bola).tuning
		for i: int in 6:
			var time := away / (tuning.speed * cos(pitch))
			pitch = atan2(height - eye.y + 0.5 * tuning.gravity * time * time, away)
	return pitch


## Aims exactly there again and again until the dummy dies. Returns the hits it took.
func _hits_to_kill(height: float) -> int:
	var hits := 0
	for i: int in 900:
		var before := _dummy().health.current
		_data().shot_spread = 0.0
		var trigger := FIRE if i % 2 == 0 or _data().kit == Kit.RAILGUN else 0
		_step(NONE, trigger, -_data().recoil.x, _up(height, _dummy().global_position) - _data().recoil.y)
		hits += int(_dummy().health.current < before)
		if not _dummy().health.is_alive():
			break
	return hits if not _dummy().health.is_alive() else -1


## A bola around the legs of the other one, thrown for real.
func _tie(card: int = FALCON) -> void:
	await _duel(8.0, Kit.BOLA, Kit.GUN, card)
	var caught := [0]
	_player.weapons.bola_caught.connect(func() -> void: caught[0] += 1)
	_both(FIRE)
	for i: int in 60:
		if _other.abilities.is_wrapped():
			break
		_both(0)
	_check("the bola catches the legs", _other.abilities.is_wrapped() and caught[0] == 1 and _landed.size() == 1 and _other.health.current == 5.0,
			"%d caught, health %.1f" % [caught[0], _other.health.current])


# --- Damage ---

func _kills() -> void:
	# [weapon, hits to the body, hits to the head]
	for case: Array in [[Kit.DEAGLE, 2, 1], [Kit.RAILGUN, 1, 1], [Kit.GOLDEN, 1, 1], [Kit.SHURIKEN, 3, 2]]:
		for head: bool in [false, true]:
			await _armed(8.0, case[0])
			HealthComponent.acting = _player.health
			var hits := _hits_to_kill(1.62 if head else 1.0)
			_check("%s: %d hits to the %s" % [Kit.find_key(case[0]), case[2 if head else 1], "head" if head else "body"], hits == case[2 if head else 1], hits)
			_check("and the kill says so", _dummy().health.killed_with == StringName((Kit.find_key(case[0]) as String).to_lower()), _dummy().health.killed_with)
			HealthComponent.acting = null
	for kit: int in [Kit.RAILGUN, Kit.GOLDEN]:
		await _armed(95.0, kit)
		_steps(20, NONE, BLOCK)
		for i: int in 65:
			_step(NONE, FIRE | BLOCK, 0.0, _up(1.0, _dummy().global_position))
		_check("%s kills just as well 95 m away" % Kit.find_key(kit), not _dummy().health.is_alive(), _dummy().health.current)
	# What is thrown stays in the wall and does not go through it.
	await _armed(10.0, Kit.SHURIKEN, [_box(Vector3(0, 0, -5), Vector3(4, 4, 0.5))])
	_step(NONE, FIRE)
	var flew := _data().projectiles.size() == 1
	_steps(26, NONE)
	_check("walls stop shurikens", flew and _landed.size() == 1 and _landed[0].hit_world and _dummy().health.current == 5.0, _landed.size())
	await _armed(60.0, Kit.SHURIKEN)
	_step(NONE, FIRE)
	_steps(29, NONE)
	var star := _data().projectiles[0]
	_check("they are fast and drop a little", star.position.z < -26.0 and star.position.y < 1.4 and star.position.y > 0.5, star.position)


func _falloff() -> void:
	await _armed(8.0, Kit.DEAGLE)
	var deagle := _player.weapons.deagle
	_check("the deagle gets weaker far away", deagle.damage_at(10.0) == 2.5 and HealthComponent.in_steps(deagle.damage_at(60.0)) == 1.5
			and deagle.damage_at(37.0) < 2.5 and deagle.damage_at(37.0) > 1.5, deagle.damage_at(37.0))
	for gun: Rifle in [_player.weapons.railgun, _player.weapons.golden]:
		_check("this one does not", gun.damage_at(1.0) == 5.0 and gun.damage_at(300.0) == 5.0, gun.damage_at(300.0))
	var shotgun := _player.weapons.shotgun
	_check("a full blast does 5 up to 12 m, and 1 from 32 m", is_equal_approx(shotgun.damage_at(12.0) * 14.0, 5.0)
			and is_equal_approx(shotgun.damage_at(32.0) * 14.0, 1.0), "%.2f, %.2f" % [shotgun.damage_at(12.0) * 14.0, shotgun.damage_at(32.0) * 14.0])
	# The rifle's own numbers are in its file only, because these share its script.
	for gun: Array in [["rifle", 1.0, 0.5, 2.0], ["deagle", 2.5, 1.5, 2.0], ["uzis", 0.5, 0.5, 1.0], ["golden", 5.0, 5.0, 1.0]]:
		var tuning := load("res://tuning/%s.tres" % gun[0]) as RifleTuning
		_check("%s: damage close, far and to the head" % gun[0], [tuning.damage, tuning.damage_at_falloff_end, tuning.headshot_multiplier] == gun.slice(1),
				[tuning.damage, tuning.damage_at_falloff_end, tuning.headshot_multiplier])
	_check("a gun without its own numbers stays as it was", RifleTuning.new().damage == 0.5, RifleTuning.new().damage)
	# The Uzis spread instead, so that is what makes them weak far away.
	var shares: Array[float] = []
	for distance: float in [4.0, 10.0, 20.0, 45.0]:
		await _armed(distance, Kit.UZIS)
		var hits := 0
		for i: int in 160:
			_dummy().health.reset(5.0)
			_step(NONE, FIRE, -_data().recoil.x, _up(1.0, _dummy().global_position) - _data().recoil.y)
		for shot: ShotResult in _shots:
			hits += int(shot.damage > 0.0)
		shares.append(float(hits) / _shots.size())
	_check("Uzis hit up close and miss far away", shares[0] > 0.95 and shares[1] > 0.55 and shares[2] < 0.45 and shares[3] == 0.0, shares)


## One bullet for each click, and what is left after it.
func _clicks() -> void:
	for case: Array in [[Kit.DEAGLE, 7, 1.9], [Kit.GOLDEN, 1, 1.8]]:
		await _armed(60.0, case[0])
		var title: String = Kit.find_key(case[0])
		_step(NONE, FIRE, 0.0, 0.6)
		for i: int in 60:
			_step(NONE, FIRE, 0.0, 0.6)
		_check("%s: holding fires once" % title, _shots.size() == 1, _shots.size())
		var kick := rad_to_deg(_data().recoil.y)
		_step(NONE)
		var ticks := 0
		while _data().reload_ticks == 0 and ticks < 900:
			_step(NONE, FIRE if ticks % 4 == 0 else 0, 0.0, 0.6)
			ticks += 1
		_check("%s: %d rounds, then it reloads" % [title, case[1]], _shots.size() == case[1], _shots.size())
		_steps(150, NONE)
		_step(NONE, FIRE)
		_step(NONE)
		_step(NONE, Act.RELOAD)
		ticks = 0
		while _data().ammo < case[1] and ticks < 400:
			_step(NONE)
			ticks += 1
		_check("%s: reloads in %.1f s" % [title, case[2]], absi(ticks - Ticks.from_seconds(case[2])) <= 3, ticks)
		_check("the kick fades while waiting", kick < 1.0, kick)
	await _armed(60.0, Kit.DEAGLE)
	var times: Array[int] = []
	for i: int in 200:
		var before := _shots.size()
		_step(NONE, FIRE if i % 2 == 0 else 0, 0.0, 0.5)
		if _shots.size() > before:
			times.append(i)
			if times.size() == 1:
				_check("the deagle kicks hard and strays after it", rad_to_deg(_data().recoil.y) > 5.0 and _data().shot_spread > 1.0, rad_to_deg(_data().recoil.y))
	_check("clicking fast does not beat 2.5 a second", times[1] - times[0] >= 24, times)


func _uzis() -> void:
	await _armed(60.0, Kit.UZIS)
	var ticks := 0
	while _data().reload_ticks == 0 and ticks < 600:
		_step(NONE, FIRE, 0.0, 0.5)
		ticks += 1
	_check("50 rounds at 15 a second", _shots.size() == 50 and absi(ticks - 49 * 4) <= 3, "%d in %d ticks" % [_shots.size(), ticks])
	var turns := range(1, _shots.size()).all(func(i: int) -> bool: return _shots[i].left != _shots[i - 1].left)
	_check("right and left take turns, right first", turns and not _shots[0].left and _shots[1].left, _shots.slice(0, 4).map(func(shot: ShotResult) -> bool: return shot.left))
	await _armed(60.0, Kit.GUN)
	_steps(30, NONE, FIRE)
	_check("one gun has no left one", _shots.size() > 3 and _shots.all(func(shot: ShotResult) -> bool: return not shot.left), _shots.size())
	await _armed(60.0, Kit.UZIS)
	_steps(20, NONE, BLOCK)
	_check("nobody aims two guns", _data().aim == 0.0, _data().aim)


# --- Railgun ---

func _charge() -> void:
	await _armed(20.0, Kit.RAILGUN)
	var heard := {"start": 0, "cancel": 0}
	_player.weapons.charge_started.connect(func() -> void: heard.start += 1)
	_player.weapons.charge_cancelled.connect(func() -> void: heard.cancel += 1)
	_steps(58, NONE, FIRE)
	var share := _player.weapons.railgun.charge_share(_data())
	_step(NONE)
	_check("letting go early cancels", _shots.is_empty() and _data().charge_ticks == 0 and _data().ammo == 1 and share > 0.9 and heard == {"start": 1, "cancel": 1}, heard)
	var ticks := 0
	while _shots.is_empty() and ticks < 200:
		_step(NONE, FIRE)
		ticks += 1
	_check("fires by itself after 1 s", ticks == 60 and heard == {"start": 2, "cancel": 1}, "%d ticks, %s" % [ticks, heard])
	ticks = 0
	while _data().ammo == 0 and ticks < 400:
		_step(NONE)
		ticks += 1
	_check("one shot, then 3 s to reload", absi(ticks - 180) <= 2, ticks)
	for stop: String in ["swap", "smoke", "death"]:
		_steps(30, NONE, FIRE)
		var charging := _data().charge_ticks == 30
		match stop:
			"swap": _step(NONE, FIRE | Act.TAKE_GUN)
			"smoke": _step(NONE, FIRE | Act.HEAL)
			"death": _player.respawn()
		_step(NONE)
		_check("%s ends the charge" % stop, charging and _data().charge_ticks == 0 and _shots.size() == 1, _data().charge_ticks)
		_steps(100, NONE)
		_step(NONE, Act.TAKE_RAILGUN)
		_steps(30, NONE)


# --- Fire ---

func _burn() -> void:
	await _armed(10.0, Kit.GRIMOIRE)
	var body := _dummy().health
	var changes: Array[bool] = []
	body.burn_changed.connect(func(on: bool) -> void: changes.append(on))
	_step(NONE, FIRE, 0.0, _up(1.0, _dummy().global_position))
	_check("the bolt does 1 at once", body.current == 4.0 and body.burn_ticks == 180 and changes == [true], body.current)
	var steps: Array[int] = []
	for i: int in 240:
		var before := body.current
		body.burn_tick()
		if body.current < before:
			steps.append(i + 1)
			_check("in half ticks", before - body.current == 0.5, before - body.current)
	_check("then 1.5 over 3 s", steps == [60, 120, 180] and body.current == 2.5 and body.burn_ticks == 0 and changes == [true, false], steps)

	await _armed(10.0, Kit.GRIMOIRE)
	body = _dummy().health
	body.maximum = 100.0
	body.current = 100.0
	for i: int in 96:
		_step(NONE, FIRE, 0.0, _up(1.0, _dummy().global_position))
		body.burn_tick()
	var bolts := _shots.size()
	for i: int in 240:
		body.burn_tick()
	# Bolts at 0, 48 and 96 ticks, so it burns until 4.6 s: four half ticks.
	_check("0.8 s between bolts", bolts == 2, bolts)
	_check("a new bolt starts it over and does not stack", body.current == 100.0 - bolts - 1.5, body.current)

	await _armed(10.0, Kit.GRIMOIRE)
	_step(NONE, FIRE, 0.0, _up(1.0, _dummy().global_position))
	_dummy().health.reset(5.0)
	_check("a new life does not burn", _dummy().health.burn_ticks == 0, _dummy().health.burn_ticks)
	await _armed(10.0, Kit.GRIMOIRE)
	_step(NONE, FIRE, 0.0, 0.7)
	_check("a miss burns nobody", _dummy().health.burn_ticks == 0 and _shots.size() == 1 and _shots[0].victim == null, _shots.size())
	_dummy().health.authority = false
	_steps(60, NONE)
	_step(NONE, FIRE, 0.0, _up(1.0, _dummy().global_position))
	_check("a joined game leaves it to the host", _dummy().health.burn_ticks == 0 and _dummy().health.current == 5.0 and _shots[-1].victim == _dummy(), _dummy().health.burn_ticks)


## Whose kill it is when someone burns to death.
func _credit() -> void:
	for gone: String in ["alive", "dead", "left"]:
		await _duel(8.0, Kit.GRIMOIRE, Kit.GUN)
		_other.health.current = 1.5
		_both(FIRE)
		var burns := _other.health.burn_ticks > 0 and _other.health.burner() == _player.health
		var told := []
		_player.weapons.hit_confirmed.connect(func(killed: bool, _head: bool) -> void: told.append(killed))
		HealthComponent.take_deaths()
		HealthComponent.take_hits()
		var caster := _player.health
		if gone == "dead":
			caster.current = 0.0
		elif gone == "left":
			_player.free()
		for i: int in 200:
			_other.health.burn_tick()
		var deaths := HealthComponent.take_deaths()
		_check("caster %s: burns to death" % gone, burns and not _other.health.is_alive() and _other.health.killed_with == &"grimoire" and _other.health.burn_ticks == 0, _other.health.current)
		if gone == "left":
			_check("and it is nobody's kill any more", deaths.size() == 1 and deaths[0][0] == null, deaths)
			_other.free()
			_world.free()
			_world = null
			continue
		_check("and it is the caster's kill", deaths.size() == 1 and deaths[0][0] == caster and told == [true], deaths)
		var hits := HealthComponent.take_hits()
		_check("with the damage counted", hits.size() == 1 and hits[0][0] == caster and hits[0][2] == 0.5, hits)
	# The last half tick comes as the fire goes out.
	await _duel(8.0, Kit.GRIMOIRE, Kit.GUN)
	_other.health.current = 2.5
	_both(FIRE)
	HealthComponent.take_deaths()
	for i: int in 200:
		_other.health.burn_tick()
	var last := HealthComponent.take_deaths()
	_check("the last of the fire counts for the caster too", last.size() == 1 and last[0][0] == _player.health, last)
	await _duel(8.0, Kit.GRIMOIRE, Kit.GUN)
	_player.health.team = 1
	_other.health.team = 1
	_both(FIRE)
	_check("friends do not burn", _other.health.current == 5.0 and _other.health.burn_ticks == 0, _other.health.burn_ticks)
	_other.health.team = 2
	for i: int in 60:
		_both(FIRE if i == 50 else 0)
	_check("others do", _other.health.current == 4.0 and _other.health.burn_ticks > 0, _other.health.current)
	_other.health.team = 1
	for i: int in 70:
		_both(0)
	_check("and not any more once they are friends", _other.health.current == 4.0, _other.health.current)
	_other.health.team = 2
	HealthComponent.peace = true
	_both(0)
	HealthComponent.peace = false
	_check("peace puts it out", _other.health.burn_ticks == 0 and _other.health.current == 4.0, _other.health.burn_ticks)


# --- Bola ---

func _bola() -> void:
	await _tie()
	var freed := [0]
	_other.abilities.legs_freed.connect(func() -> void: freed[0] += 1)
	var ticks := 0
	var fastest := 0.0
	var at := _other.global_position
	while _other.abilities.is_wrapped() and ticks < 300:
		_both(0, 0, FORWARD)
		ticks += 1
		fastest = maxf(fastest, MovementMotor.flatten(_other.motor.data.velocity).length())
	_check("holds for 1.5 s", absi(ticks - 90) <= 1 and freed[0] == 1, ticks)
	_check("and they hardly get away", fastest < 4.5 and _other.global_position.distance_to(at) < 5.0, "%.1f m/s, %.1f m" % [fastest, _other.global_position.distance_to(at)])
	_check("no second one right after", not _other.abilities.wrap_legs() and _other.abilities.data.bola_immune_ticks > 0, _other.abilities.data.bola_immune_ticks)
	for i: int in 60:
		_both(0, 0, Vector2(0, -1))
	_check("then they run as before", MovementMotor.flatten(_other.motor.data.velocity).length() > 7.5, _other.motor.data.velocity)
	for i: int in 95:
		_both(0)
	_check("a while later it works again", _other.abilities.data.bola_immune_ticks == 0 and _other.abilities.wrap_legs(), _other.abilities.data.bola_immune_ticks)
	for i: int in 30:
		_both(0)
	var left := _other.abilities.data.bola_ticks
	_check("but not while one holds", not _other.abilities.wrap_legs() and _other.abilities.data.bola_ticks == left, left)
	_other.respawn()
	_check("a new life is free", not _other.abilities.is_wrapped() and _other.abilities.data.bola_immune_ticks == 0, "")

	await _duel(8.0, Kit.BOLA, Kit.GUN)
	var thrown: Array[int] = []
	for i: int in 500:
		var before := _data().next_projectile_id
		_both(FIRE)
		if _data().next_projectile_id > before:
			thrown.append(i)
	_check("8 s until the next one, also while holding fire", thrown.size() == 2 and thrown[1] - thrown[0] == 480, thrown)
	_drive(_player, NONE, Act.TAKE_GUN, 0.0)
	for i: int in 60:
		_drive(_player, NONE, 0, 0.0)
	_check("it also gets ready while put away", _player.weapons.cooling(Kit.BOLA) < 480 - 60, _player.weapons.cooling(Kit.BOLA))
	await _duel(8.0, Kit.BOLA, Kit.GUN)
	_player.health.team = 1
	_other.health.team = 1
	for i: int in 40:
		_both(FIRE)
	_check("friends are left alone", _landed.size() == 1 and not _other.abilities.is_wrapped(), _landed.size())
	await _duel(8.0, Kit.BOLA, Kit.GUN)
	_other.health.authority = false
	for i: int in 40:
		_both(FIRE)
	_check("a joined game waits for the host", _landed.size() == 1 and not _other.abilities.is_wrapped(), _landed.size())


## Every way out, tried while tied up.
func _escape() -> void:
	for way: Array in [["jump", Act.JUMP], ["dash", Act.DASH], ["blink", Act.BLINK], ["grapple", Act.GRAPPLE], ["updraft", Act.UPDRAFT],
			["pound", Act.POUND], ["slide", Act.CROUCH], ["satchel", Act.SATCHEL]]:
		for tied: bool in [false, true]:
			await _duel(8.0, Kit.BOLA, Kit.GUN)
			var build := _other.build.copy()
			for move: StringName in build.switches:
				build.switches[move] = true  # More than anyone may have.
			_other.use_build(build)
			_drive(_other, NONE, Act.CLASS_AVATAR, PI)
			for i: int in 60:
				_drive(_other, FORWARD if i > 30 else NONE, 0, PI / 2)
			if tied:
				_other.abilities.wrap_legs()
			var from := _other.global_position
			var fastest := 0.0
			var highest := 0.0
			for i: int in 60:
				# Straight down, for a satchel at the feet.
				_drive(_other, FORWARD, way[1] if i % 12 < 6 else 0, PI / 2, -1.5 if way[0] == "satchel" else 0.3 if way[0] == "grapple" else 0.0)
				fastest = maxf(fastest, MovementMotor.flatten(_other.motor.data.velocity).length())
				highest = maxf(highest, _other.global_position.y - from.y)
			var got_away := highest > 0.3 or fastest > 9.0 or _other.global_position.distance_to(from) > 9.0
			if tied:
				_check("tied up, %s goes nowhere" % way[0], highest < 0.1 and fastest < 4.5 and _other.global_position.distance_to(from) < 4.0,
						"%.1f m up, %.1f m/s, %.1f m" % [highest, fastest, _other.global_position.distance_to(from)])
			elif way[0] not in ["grapple", "pound"]:  # These need something to hook, and height.
				_check("untied, %s does" % way[0], got_away, "%.1f m up, %.1f m/s" % [highest, fastest])
	# Caught in the middle of a move.
	for state: int in [MovementMotor.StateId.DASH, MovementMotor.StateId.HOVER, MovementMotor.StateId.GLIDE, MovementMotor.StateId.SLIDE]:
		await _duel(8.0, Kit.BOLA, Kit.GUN)
		_other.motor.teleport(Vector3(0, 6, -8))
		_other.motor.data.velocity = Vector3(18, 9, 0)
		_drive(_other, NONE, 0, PI)
		_other.motor.data.state = state
		_other.abilities.data.dash_ticks = 10
		_other.abilities.wrap_legs()
		var top := _other.global_position.y
		for i: int in 80:
			_drive(_other, NONE, Act.JUMP, PI)
			top = maxf(top, _other.global_position.y)
		_check("%s ends, and they drop" % MovementMotor.StateId.find_key(state), top < 6.3 and _other.motor.data.grounded and absf(_other.global_position.x) < 4.0, _other.global_position)
	# The shotgun's Flint-Knock is a jump too.
	await _duel(8.0, Kit.BOLA, Kit.SHOTGUN)
	_other.abilities.wrap_legs()
	var up := 0.0
	for i: int in 30:
		_drive(_other, NONE, BLOCK if i < 2 else 0, 0.0, -1.5)
		up = maxf(up, _other.global_position.y)
	_check("a Flint-Knock does not lift them", _other.weapons.cooling(Kit.SHOTGUN) > 0 and up < 0.4, up)


# --- Picking them ---

func _slots() -> void:
	for kit: int in NEW:
		var pair: Array[int] = [Kit.GUN, kit]
		var turned: Array[int] = [kit, Kit.GUN]
		var build := AvatarBuild.new()
		build.kits = pair
		_check("%s second" % Kit.find_key(kit), Loadouts.is_valid(pair) and AvatarBuild.from_wire(build.to_wire()).kits == pair, Loadouts.info_of(kit).name)
		_check("%s first: %s" % [Kit.find_key(kit), kit != Kit.BOLA], Loadouts.is_valid(turned) == (kit != Kit.BOLA), "")
		build.kits = turned
		_check("and the host sees to it", AvatarBuild.from_wire(build.to_wire()).kits == (turned if kit != Kit.BOLA else [] as Array[int]), AvatarBuild.from_wire(build.to_wire()).kits)
		for line: Array in Loadouts.info_of(kit).facts:
			_check("%s: %s" % [Loadouts.info_of(kit).name, line[0]], not Loadouts.fact(Loadouts.info_of(kit), line).is_empty(), Loadouts.fact(Loadouts.info_of(kit), line))
	var bola := load("res://tuning/bola.tres") as BolaTuning
	var facts: Array = Loadouts.info_of(Kit.BOLA).facts
	_check("what it says about the bola is true", facts[1][1] == "%.1f s" % bola.wrap_time and facts[2][1] == "%.0f s" % bola.cooldown, facts)
	AvatarBuild._test_settings.set_value(Loadouts.SECTION, Loadouts.KEY, [Kit.BOLA, Kit.GUN])
	_check("a saved bola in front is not used", Loadouts.saved() == Loadouts.DEFAULT, Loadouts.saved())
	AvatarBuild._test_settings.set_value(Loadouts.SECTION, Loadouts.KEY, [Kit.UZIS, Kit.BOLA])
	_check("one behind is", Loadouts.saved() == [Kit.UZIS, Kit.BOLA], Loadouts.saved())
	AvatarBuild._test_settings.clear()
	_clear()
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	var screen: Variant = _world.get_node(^"TestRig/HudLayer/LoadoutScreen")
	await process_frame
	screen.open()
	for slot: int in 2:
		screen.choose_slot(slot)
		for way: int in [1, -1]:
			var seen: Array[int] = []
			for i: int in Loadouts.WEAPONS.size() * 2:
				screen.scroll(way)
				seen.append(screen.picks[slot])
			_check("scrolling %d in place %d: bola %s" % [way, slot + 1, slot == 1], seen.has(Kit.BOLA) == (slot == 1) and seen.has(Kit.RAILGUN) and Loadouts.is_valid(screen.picks), seen.size())
	screen.choose_slot(0)
	screen._pick(Kit.BOLA, 1)
	_check("nor any other way", screen.picks[0] != Kit.BOLA, screen.picks)
	screen._leave()
	_player.weapons.returns_blocked = false
	_player.respawn()
	_check("a new life keeps the switch for blocks", not _player.weapons.returns_blocked, "")


# --- Against the katana ---

## Shoots at a raised sword until something happened. Returns the stamina it cost.
func _at_sword(kit: int, returns: bool, ticks: int = 100) -> float:
	await _duel(6.0, kit, Kit.SWORD)
	_other.weapons.returns_blocked = returns
	for i: int in 3:
		_both(0, BLOCK)
	var blocked := [0, 0.0]
	_other.weapons.bullet_blocked.connect(func() -> void: blocked[0] += 1)
	for i: int in ticks:
		_other.stamina.current = 100.0
		var before := _data().total_shots + _landed.size()
		_both(FIRE if kit == Kit.RAILGUN or i < 2 else 0, BLOCK)
		if blocked[0] > 0 and blocked[1] == 0.0:
			blocked[1] = 100.0 - _other.stamina.current
		if _data().total_shots + _landed.size() > before and kit == Kit.RAILGUN:
			break
	return blocked[1]


func _katana() -> void:
	# Half a tick of holding it up comes on top: 10 / 60.
	for case: Array in [[Kit.UZIS, 4.0], [Kit.DEAGLE, 20.0], [Kit.GOLDEN, 30.0]]:
		var cost := await _at_sword(case[0], true)
		var hurt := 5.0 - _player.health.current
		_check("%s is blocked and sent back" % Kit.find_key(case[0]), _shots.size() == 1 and _shots[0].blocked and _returned.size() == 1 and _other.health.current == 5.0, _shots.size())
		_check("it hurts whoever fired", hurt > 0.0 and is_equal_approx(hurt, _returned[0].damage), hurt)
		_check("and costs %.0f stamina" % case[1], absf(cost - case[1]) < 0.4, cost)
	_check("the golden gun's own bullet kills", not _player.health.is_alive() and _player.health.killed_with == &"sword", _player.health.killed_with)
	# A sniper bullet from the hip that comes back is the sword's, without the no-scope icon.
	for blocks: bool in [true, false]:
		await _duel(3.0, Kit.SNIPER, Kit.SWORD)
		_player.health.current = 0.5
		_other.health.current = 0.5
		for i: int in 6:
			_both(FIRE if i == 4 else 0, BLOCK if blocks else 0)
		var dead := _player.health if blocks else _other.health
		_check("a sniper bullet %s" % ("sent back is no no-scope" if blocks else "that is not blocked is one"), not dead.is_alive()
				and dead.killed_with == (&"sword" if blocks else &"sniper") and dead.killed_by_no_scope != blocks, [dead.killed_with, dead.killed_by_no_scope])
	await _at_sword(Kit.RAILGUN, true)
	_check("the railgun goes through", _shots.size() == 1 and not _shots[0].blocked and _shots[0].killed and not _other.health.is_alive() and _returned.is_empty(), _other.health.current)
	await _at_sword(Kit.GRIMOIRE, true)
	_check("fire is stopped and stays away", _shots.size() == 1 and _shots[0].blocked and _returned.is_empty() and _other.health.current == 5.0
			and _other.health.burn_ticks == 0 and _player.health.current == 5.0 and _player.health.burn_ticks == 0, _other.health.burn_ticks)
	await _at_sword(Kit.SHURIKEN, true)
	_check("a shuriken flies back", _other.health.current == 5.0 and _player.health.current in [3.0, 2.5] and _landed.is_empty(), _player.health.current)
	await _at_sword(Kit.BOLA, true)
	_check("a bola drops", not _other.abilities.is_wrapped() and not _player.abilities.is_wrapped() and _landed.is_empty() and _other.weapons.data.projectiles.is_empty(), "")
	# From behind nothing is blocked.
	await _duel(6.0, Kit.GOLDEN, Kit.SWORD)
	for i: int in 5:
		_drive(_other, NONE, BLOCK, 0.0)
	_drive(_player, NONE, FIRE, 0.0, _up(1.0, _other.global_position))
	_check("nothing is blocked from behind", not _other.health.is_alive(), _other.health.current)


## With the switch off, a block still stops everything and sends nothing.
func _stopped() -> void:
	for authority: bool in [true, false]:
		for kit: int in [Kit.GUN, Kit.SNIPER, Kit.UZIS, Kit.DEAGLE, Kit.GOLDEN, Kit.GRIMOIRE, Kit.SHURIKEN, Kit.BOLA]:
			await _duel(6.0, kit, Kit.SWORD)
			_other.weapons.returns_blocked = false
			_other.health.authority = authority
			_player.health.authority = authority
			for i: int in 60:
				_other.stamina.current = 100.0
				_both(FIRE if i > 3 and i < 6 else 0, BLOCK)
			_check("%s, %s: stopped, and nothing comes back" % [Kit.find_key(kit), "host" if authority else "client"],
					_other.health.current == 5.0 and _player.health.current == 5.0 and _returned.is_empty() and _landed.is_empty() and not _other.abilities.is_wrapped()
					and _other.weapons.data.projectiles.is_empty() and _data().projectiles.is_empty(), [_player.health.current, _other.health.current, _shots.size()])
	# Pellets, arrows and grenades as well.
	await _duel(6.0, Kit.SHOTGUN, Kit.SWORD)
	_other.weapons.returns_blocked = false
	for i: int in 10:
		_both(FIRE if i == 5 else 0, BLOCK)
	_check("pellets too", _returned.is_empty() and _player.health.current == 5.0 and _other.health.current == 5.0, _returned.size())
	for kind: ProjectileData.Kind in [ProjectileData.Kind.ARROW, ProjectileData.Kind.GRENADE]:
		for returns: bool in [true, false]:
			await _duel(6.0, Kit.GUN, Kit.SWORD)
			_other.weapons.returns_blocked = returns
			_both(0, BLOCK)
			var projectile := ProjectileData.new()
			projectile.kind = kind
			projectile.damage = 3.0
			projectile.velocity = Vector3(0, 0, -40)
			projectile.ticks_left = 90
			_player.weapons.launch(projectile)
			for i: int in 60:
				_both(0, BLOCK)
			_check("%s with returns %s" % [ProjectileData.Kind.find_key(kind), returns], _other.health.current == 5.0 and (_player.health.current < 5.0) == returns, _player.health.current)
	await _duel(1.8, Kit.GUN, Kit.SWORD)
	_other.weapons.returns_blocked = false
	for i: int in 12:
		_both(0, FIRE)
	_check("a slash still hurts", _player.health.current == 3.0, _player.health.current)


## The Flint-Knock throws back enemies, and nobody else.
func _knock() -> void:
	var speeds: Array[float] = []
	for distance: float in [3.0, 12.0, 30.0]:
		await _duel(distance, Kit.SHOTGUN, Kit.GUN)
		_both(BLOCK)
		var thrown := _other.motor.data.velocity
		speeds.append(-thrown.z)
		_check("%d m: away from the shooter and off the ground" % distance, thrown.z < -1.0 and absf(thrown.x) < 0.2 and thrown.y > 2.5, thrown)
		for i: int in 60:
			_both(0)
		_check("%d m: both land further apart" % distance, _other.global_position.z < -distance - 0.5 and _player.global_position.z > 1.0, [_player.global_position, _other.global_position])
		if distance == 3.0:
			_check("80 of 100 at most", _other.health.current == 1.0, _other.health.current)
	_check("less the further away", speeds[0] > speeds[1] + 1.0 and speeds[1] > speeds[2] + 1.0, speeds)
	await _duel(6.0, Kit.SHOTGUN, Kit.GUN)
	_both(FIRE)
	_check("the usual shot pushes nobody", _other.health.current < 5.0 and _other.motor.data.velocity.length() < 0.1 and _player.motor.data.velocity.length() < 0.1, _other.motor.data.velocity)
	await _duel(6.0, Kit.SHOTGUN, Kit.GUN)
	_player.health.team = 1
	_other.health.team = 1
	_both(BLOCK)
	_check("not a teammate", _other.health.current == 5.0 and _other.motor.data.velocity.length() < 0.1 and _player.motor.data.velocity.z > 5.0, _other.motor.data.velocity)
	await _duel(6.0, Kit.SHOTGUN, Kit.GUN)
	_other.health.authority = false
	_both(BLOCK)
	_check("nobody where the host decides", _other.motor.data.velocity.length() < 0.1, _other.motor.data.velocity)
	await _duel(6.0, Kit.SHOTGUN, Kit.SWORD)
	_both(0, BLOCK)
	_both(0, BLOCK)
	_both(BLOCK, BLOCK)
	_check("a sword block holds its ground", _other.health.current == 5.0 and _other.motor.data.velocity.length() < 0.1, _other.motor.data.velocity)
	# The slow pace of Bomb defusal.
	await _duel(6.0, Kit.SHOTGUN, Kit.GUN)
	_player.abilities.mobility = _player.abilities.mobility.duplicate()
	_player.abilities.mobility.slow_pace = true
	_both(BLOCK)
	_check("at the slow pace it hurts and pushes nobody", _other.health.current < 5.0 and _data().ammo == 5 and _data().cooling_ticks[3] > 0
			and _other.motor.data.velocity.length() < 0.1 and _player.motor.data.velocity.length() < 0.1, [_other.health.current, _player.motor.data.velocity])


# --- The same on every computer ---

## Plays the same commands twice from one saved state.
func _same() -> void:
	for kit: int in NEW:
		await _duel(9.0, kit, Kit.GUN)
		var states := [NetState.save(_player), NetState.save(_other)]
		var ends: Array = []
		for run: int in 2:
			var tick := 1000
			NetState.restore(_player, states[0])
			NetState.restore(_other, states[1])
			_player.current_tick = tick
			_other.current_tick = tick
			_other.health.reset(100.0)
			_shots = []
			for i: int in 220:
				var trigger := FIRE if i % 90 < 70 and (i % 2 == 0 or kit == Kit.RAILGUN) else 0
				PhysicsServer3D.body_set_state(_other.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _other.global_transform)
				PhysicsServer3D.body_set_state(_player.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _player.global_transform)
				if i % 10 == 0:
					await physics_frame
				_drive(_player, Vector2(sin(i * 0.1), 0.0), trigger, sin(i * 0.05) * 0.05, -0.03)
				_drive(_other, Vector2(cos(i * 0.07), 0.0), Act.JUMP if i % 40 == 0 else 0, PI)
				_other.health.burn_tick()
			ends.append([NetState.save(_player), NetState.save(_other), _other.health.current, _shots.map(func(shot: ShotResult) -> Vector3: return shot.to)])
		_check("%s twice gives the same" % Kit.find_key(kit), ends[0] == ends[1] and (ends[0][0][1] as Array) != (states[0][1] as Array), ends[0][2])


## Everything that is new gets through NetState, into a copy that goes on alike.
func _wire() -> void:
	await _duel(8.0, Kit.RAILGUN, Kit.GUN)
	for i: int in 25:
		_both(FIRE)
	_player.abilities.wrap_legs()
	_data().cooling_ticks[2] = 33
	_data().stored_ammo[5] = 12
	var bola := ProjectileData.new()
	bola.kind = ProjectileData.Kind.BOLA
	bola.velocity = Vector3(0, 5, 20)
	bola.ticks_left = 100
	_player.weapons.launch(bola)
	var sent: Array = bytes_to_var(var_to_bytes(NetState.save(_player)))
	_other.motor.teleport(Vector3(30, 0.02, 0))
	NetState.restore(_other, sent)
	_other.current_tick = _player.current_tick
	var data := _other.weapons.data
	_check("charge, cooldowns, ammo and what flies", data.charge_ticks == 25 and data.cooling_ticks[2] == 33 and data.stored_ammo[5] == 12
			and data.projectiles.size() == 1 and data.projectiles[0].kind == ProjectileData.Kind.BOLA, data.charge_ticks)
	_check("tied legs", _other.abilities.data.bola_ticks == _player.abilities.data.bola_ticks and _other.abilities.is_wrapped(), _other.abilities.data.bola_ticks)
	_check("it all matches", NetState.same(sent, NetState.save(_other)), "")
	var copy := data.copy()
	copy.cooling_ticks[2] = 1
	_check("copies are their own", NetState.pack(data.copy()) == NetState.pack(data) and data.cooling_ticks[2] == 33, data.cooling_ticks)
	_check("abilities too", NetState.pack(_other.abilities.data.copy()) == NetState.pack(_other.abilities.data), "")
	var command := InputCommand.new()
	for action: int in WeaponHolder.TAKE_ACTIONS:
		command.buttons |= action
	_check("every weapon's button gets there", NetState.as_sent(command).buttons == command.buttons, command.buttons)
	var shot := ShotResult.new()
	shot.left = true
	var hit := ProjectileHit.new()
	hit.headshot = true
	hit.kind = ProjectileData.Kind.SHURIKEN
	var back := NetState.unpack_event(bytes_to_var(var_to_bytes(NetState.pack_event([shot, hit]))))
	_check("and what happened", back[0].left and back[1].headshot and back[1].kind == ProjectileData.Kind.SHURIKEN, "")


## What the host tells about a player, shown on another computer.
func _shown() -> void:
	var net: Variant = root.get_node(^"Net").match_
	var events: Array = net.EVENTS
	for number: Array in [[net.HIT_CONFIRMED, &"hit_confirmed"], [net.DAMAGE_DEALT, &"damage_dealt"], [net.MELEE_HIT, &"melee_hit"], [net.BOLA_CAUGHT, &"bola_caught"]]:
		_check("%s has its number" % number[1], events[number[0]][1] == number[1], number[0])
	await _duel(8.0, Kit.RAILGUN, Kit.GUN)
	for event: Array in events:
		if not (_player.get(event[0]) as Object).has_signal(event[1]):
			_check("%s exists" % event[1], false, event)
	for i: int in 25:
		_both(FIRE)
	_player.abilities.wrap_legs()
	_player.health.ignite(_other.health, 1.5, 3.0)
	_player.health.current = 3.5
	net.players[7] = _player
	net.players[8] = _other
	net._looks[7] = [Vector2.ZERO, Vector2.ZERO]
	net._looks[8] = [Vector2.ZERO, Vector2.ZERO]
	var told: Array = net._describe(7)
	_other.health.authority = false
	var lit := []
	_other.health.burn_changed.connect(func(on: bool) -> void: lit.append(on))
	net._show(8, told, told, 0.5)
	_check("others see the charge, the bola and the fire", _other.weapons.data.kit == Kit.RAILGUN and _other.weapons.data.charge_ticks == 25
			and _other.abilities.is_wrapped() and _other.health.burn_ticks == 180 and lit == [true], [_other.weapons.data.charge_ticks, _other.abilities.data.bola_ticks, _other.health.burn_ticks])
	_check("and where and how they are", _other.health.current == 3.5 and _other.motor.data.position == _player.motor.data.position, _other.motor.data.position)
	_player.health.put_out()
	told = net._describe(7)
	net._show(8, told, told, 0.5)
	_check("and that it went out", lit == [true, false] and _other.health.burn_ticks == 0, lit)

	# The host lets them burn, and the kill is the caster's.
	await _duel(8.0, Kit.GRIMOIRE, Kit.GUN)
	net.players[7] = _player
	net.players[8] = _other
	NetState.peer_of[_player.get_instance_id()] = 7
	var acting := []
	_other.health.died.connect(func() -> void: acting.append(net._acting))
	_other.health.current = 1.5
	_both(FIRE)
	for i: int in 70:
		net._burn()
	_check("the host counts a burning kill for the caster", acting == [7] and net._acting == 0 and HealthComponent.acting == null, acting)
	net.players.clear()
	net._looks.clear()
	NetState.peer_of.clear()


## Random fights with everything, on a real map.
func _chaos() -> void:
	for kit: int in NEW:
		await _load_map("res://world/arena.tscn", Vector3(0, 0.02, 20))
		_arm(_player, kit)
		_chaos_run(["res://world/arena.tscn", Vector2(26, 32), 9.0], kit, [FIRE, Act.JUMP], [Act.CROUCH, BLOCK, Act.RELOAD, Act.NEXT_KIT])
		_check("%s was used" % Kit.find_key(kit), _data().total_shots > 0 or _data().next_projectile_id > 1, _data().total_shots)
