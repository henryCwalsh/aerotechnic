extends GameTest
## Checks sword, block, stamina and the shooting dummy.
## Groups: sword block shooter balance slash arms reach stab dashcut dagger daggerkits

const ATTACK: int = InputCommand.Action.FIRE
const BLOCK: int = InputCommand.Action.BLOCK
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const SWAP: int = InputCommand.Action.SWAP_KIT
const STAB: int = InputCommand.Action.STAB

var _hits: Array[MeleeHit] = []


func _groups() -> Dictionary[String, Callable]:
	return {"sword": _sword, "block": _block, "shooter": _shooter, "balance": _balance, "slash": _slash, "arms": _arms, "reach": _reach, "stab": _stab, "dashcut": _dash_cut, "dagger": _dagger, "daggerkits": _dagger_kits}


func _sword() -> void:
	await _sword_range(2.0)
	_steps(6, NONE, ATTACK)
	var early := _hits.size()
	_step(NONE, ATTACK)
	_check("blade hits after the 0.1 s windup", early == 0 and _hits.size() == 1, "%d, then %d" % [early, _hits.size()])
	_steps(22, NONE, ATTACK)
	_check("one hit per swing, 2 ticks", _hits.size() == 1 and _dummy().health.current == 3.0, _dummy().health.current)
	var ticks := 29
	while _dummy().health.is_alive() and ticks < 200:
		_step(NONE, ATTACK)
		ticks += 1
	_check("3 hits kill", _hits.size() == 3 and _hits[2].killed and ticks == 67, "%d hits, %.2f s" % [_hits.size(), ticks / 60.0])

	# How forgiving the hitbox is: [distance, look yaw, look pitch, should hit].
	for setup: Array in [[3.1, 0.0, 0.0, true], [3.4, 0.0, 0.0, false], [2.0, 30.0, 0.0, true], [2.0, -30.0, 0.0, true],
			[1.5, 0.0, -50.0, true], [1.5, 0.0, 35.0, true], [2.0, 90.0, 0.0, false], [2.0, 180.0, 0.0, false]]:
		await _sword_range(setup[0])
		for i: int in 20:
			_step(NONE, ATTACK, deg_to_rad(float(setup[1])), deg_to_rad(float(setup[2])))
		_check("swing at %.1f m, yaw %d, pitch %d -> %s" % setup, (_hits.size() == 1) == bool(setup[3]), _hits.size())

	await _sword_range(2.2, [_box(Vector3(0, 0, -1.2), Vector3(4, 3, 0.2))])
	_steps(20, NONE, ATTACK)
	_check("no hitting through walls", _hits.is_empty(), _hits.size())

	await _sword_range(2.0)
	_steps(3, NONE, ATTACK)
	_step(NONE, SWAP)
	_steps(30, NONE)
	_check("swapping away cancels a swing", _hits.is_empty() and _player.weapons.data.swing_tick == 0, _hits.size())


## The drawn cut: edge first, wide, and in front of you while it can hit.
func _slash() -> void:
	await _sword_range(20.0)
	var view := _player.get_node(^"PlayerView/Camera3D/WeaponView/Sword") as SwordView
	var tuning := _player.weapons.sword.tuning
	for side: float in [1.0, -1.0]:
		var worst := 1.0
		var crossing := -1.0
		var start := view.cut_pose(tuning.swing_time, side, view.transform)
		var tips: Array[Vector3] = []
		var biggest_jump := 0.0
		var time := tuning.windup_time * 0.9
		while time < tuning.windup_time + tuning.active_time * 1.2:
			var now := view.cut_pose(time, side, start)
			var next := view.cut_pose(time + 0.001, side, start)
			var tip := view.blade_point(now, SwordView.BLADE_TIP) + WeaponView.REST
			var middle := view.blade_point(now, SwordView.BLADE_BASE.lerp(SwordView.BLADE_TIP, 0.6))
			var travel := view.blade_point(next, SwordView.BLADE_BASE.lerp(SwordView.BLADE_TIP, 0.6)) - middle
			tips.append(tip)
			worst = minf(worst, travel.normalized().dot(view.edge_direction(now)))
			if crossing < 0.0 and (tip.x < 0.0 if side > 0.0 else tip.x > 0.0):
				crossing = time
			time += 0.001
		time = 0.0
		while time < tuning.swing_time:
			var step := view.cut_pose(time + 0.002, side, start).origin - view.cut_pose(time, side, start).origin
			biggest_jump = maxf(biggest_jump, step.length())
			time += 0.002
		var name := "right" if side > 0.0 else "left"
		_check("cut from the %s: the edge leads all the way" % name, worst > 0.95, "%.3f of 1" % worst)
		_check("cut from the %s: passes the middle during the hit" % name, crossing > tuning.windup_time
				and crossing < tuning.windup_time + tuning.active_time, "%.3f s" % crossing)
		# Down to the left, and back up to the right.
		var path := (tips[-1] - tips[0]) * side
		_check("cut from the %s: long and slanted, no jumps" % name, path.x < -0.5 and path.y < -0.5 and biggest_jump < 0.035,
				"%.2f, %.2f m, step %.3f m" % [path.x, path.y, biggest_jump])


## The drawn arms: hands on the handle, wrists that a person could do, and
## forearms that do not pass through each other.
func _arms() -> void:
	await _sword_range(20.0)
	var camera := _player.get_node(^"PlayerView/Camera3D")
	var arms := camera.get_node(^"Arms") as ArmView
	var sword := camera.get_node(^"WeaponView/Sword") as SwordView
	var tuning := _player.weapons.sword.tuning
	var rest := SwordView._pose(SwordView.REST)
	sword.visible = true
	for side: float in [1.0, -1.0, 0.0]:  # 0 is the stab.
		var most_bend := 0.0
		var closest := INF
		var slip := 0.0
		var time := 0.0
		while time < (tuning.swing_time if side else tuning.stab_time):
			sword.transform = sword.cut_pose(time, side, rest) if side else sword.stab_pose(time, rest)
			sword.elbows = sword.cut_elbows(time, side, SwordView.REST_ELBOWS) if side else sword.stab_elbows(time, SwordView.REST_ELBOWS)
			arms._process(0.0)
			var lines: Array[Vector3] = []
			for arm: Skeleton3D in [arms._right, arms._left]:
				var poses := arms.right_poses if arm == arms._right else arms.left_poses
				var forearm := arm.global_transform * arm.get_bone_global_pose(arm.find_bone("wrist"))
				var way := forearm.basis.y.normalized()
				most_bend = maxf(most_bend, rad_to_deg(way.angle_to(arm.global_basis.z)))
				slip = maxf(slip, arm.global_position.distance_to(sword._model.global_transform * poses[&"katana"].hand.origin))
				lines.append_array([arm.global_position + way * 0.03, arm.global_position + way * 0.26])
			var near := Geometry3D.get_closest_points_between_segments(lines[0], lines[1], lines[2], lines[3])
			closest = minf(closest, near[0].distance_to(near[1]))
			time += 0.005
		var name := "right" if side > 0.0 else "left" if side else "hip (stab)"
		_check("cut from the %s: hands stay on the handle" % name, slip < 0.001, "%.4f m" % slip)
		_check("cut from the %s: wrists stay within their limit" % name, most_bend < rad_to_deg(ArmView.MOST_BEND) + 0.5, "%.0f" % most_bend)
		_check("cut from the %s: forearms stay apart" % name, closest > 0.055, "%.3f m" % closest)


## [distance, how far the dummy is turned, damage]. At 0 it looks away from the player.
func _stab() -> void:
	for case: Array in [[2.0, 0.0, 5.0], [2.0, 50.0, 5.0], [2.0, -50.0, 5.0], [2.0, 70.0, 2.5], [2.0, 90.0, 2.5],
			[2.0, 180.0, 2.5], [2.9, 180.0, 2.5], [1.0, 180.0, 2.5], [3.2, 0.0, 0.0]]:
		await _sword_range(case[0])
		_dummy().rotation_degrees.y = case[1]
		_step(NONE, GRAPPLE)
		var hooked := _player.abilities.data.harpoon != AbilityData.Harpoon.STOWED
		var ticks := 1
		while _hits.is_empty() and ticks < 40:
			_step(NONE)
			ticks += 1
		var dealt := 5.0 - _dummy().health.current
		_check("stab at %.1f m, turned %d -> %.1f ticks" % case, dealt == case[2] and hooked == (case[2] == 0.0)
				and _hits.size() == int(dealt > 0.0), "%.1f ticks after %d ticks, grapple %s" % [dealt, ticks, hooked])
	await _sword_range(2.0)
	_dummy().rotation_degrees.y = 180.0
	_step(NONE, GRAPPLE)
	_steps(45, NONE, BLOCK)
	_check("no slash or second hit until it is over", _hits.size() == 1 and _player.weapons.data.stabbing, _hits.size())
	_step(NONE, GRAPPLE)
	_steps(20, NONE)
	_check("two from the front kill", _hits.size() == 2 and _hits[1].killed, _hits.size())

	await _sword_range(2.0)
	_dummy().rotation_degrees.y = 180.0
	_step(NONE, ATTACK)
	_steps(4, NONE)
	_step(NONE, GRAPPLE)
	_steps(30, NONE)
	_check("pressed during a slash, follows it", _hits.size() == 2 and _hits[1].stab and _dummy().health.current == 0.5, _hits.size())

	await _sword_range(2.2, [_box(Vector3(0, 0, -1.2), Vector3(4, 3, 0.2))])
	_step(NONE, GRAPPLE)
	_steps(30, NONE)
	_check("not through walls", _hits.is_empty() and not _player.weapons.data.stabbing, _hits.size())
	await _sword_range(2.0)
	_step(NONE, GRAPPLE)
	_step(NONE, SWAP)
	_steps(30, NONE)
	_check("putting the sword away stops it", _hits.is_empty(), _hits.size())
	await _sword_range(2.9)
	_step(NONE, GRAPPLE)
	_steps(25, NONE)
	var gap := _player.global_position.distance_to(_dummy().global_position)
	_check("steps in, but not into them", gap < 2.0 and gap > 1.0, "%.2f m" % gap)


func _dash_cut() -> void:
	const DASH: int = InputCommand.Action.DASH
	for distance: float in [1.0, 2.0, 3.0, 4.2, 4.6]:
		await _sword_range(distance)
		_step(NONE, DASH)
		var slowest := INF
		while _player.motor.data.state == MovementMotor.StateId.DASH:
			slowest = minf(slowest, _player.motor.data.velocity.length())
			_step(NONE)
		_check("from %.1f m: one cut of 30, without slowing down" % distance, _hits.size() == 1 and _hits[0].dash
				and _dummy().health.current == 3.5 and slowest > 10.9, "%d hits, health %.1f, slowest %.1f" % [_hits.size(), _dummy().health.current, slowest])
		_steps(40, NONE)
		var gap := _player.global_position.distance_to(_dummy().global_position)
		_check("ends up clear of them, and on the floor", gap > 0.7 and not _player.abilities.data.passing and absf(_player.global_position.y) < 0.05,
				"z %.2f, gap %.2f" % [_player.global_position.z, gap])
		if distance <= 3.0:
			_check("on the other side", _player.global_position.z < -distance, _player.global_position.z)
	_steps(60, Vector2(0, -1))
	_check("people are solid again", _player.global_position.distance_to(_dummy().global_position) > 0.7
			and (_player.collision_mask & 2) != 0, _player.global_position)

	await _sword_range(2.0)
	_player.global_position.x = 1.0
	_player.motor.data.position.x = 1.0
	_step(NONE, DASH)
	_steps(20, NONE)
	_check("no cut going past at 1 m", _hits.is_empty(), _hits.size())

	await _sword_range(2.0, [_box(Vector3(0, 0, -1.2), Vector3(4, 3, 0.2))])
	_step(NONE, DASH)
	_steps(20, NONE)
	_check("not through walls", _hits.is_empty() and _player.global_position.z > -0.8, _player.global_position.z)

	# Someone with their back to a wall: no room behind them.
	await _sword_range(2.0, [_box(Vector3(0, 0, -2.65), Vector3(9, 3, 0.2))])
	_step(NONE, DASH)
	_steps(60, NONE)
	var spare := _player.global_position.distance_to(_dummy().global_position)
	_check("against a wall you slip out beside them", _hits.size() == 1 and spare > 0.7 and _player.global_position.z > -2.55
			and not _player.abilities.data.passing, "%s, %.2f m" % [_player.global_position, spare])

	await _sword_range(2.0)
	_player.abilities.data.smoke_ticks = 1
	_step(NONE, DASH)
	_steps(20, NONE)
	_check("no cut while smoking, but still through", _hits.is_empty() and _player.global_position.z < -2.5, _player.global_position.z)

	# Blink goes backwards, with the rifle.
	await _range(3.0)
	_step(NONE, DASH, PI)
	for i: int in 30:
		_step(NONE, 0, PI)
	_check("a blink goes through and does not hurt", _player.global_position.z < -5.0 and _dummy().health.current == 5.0, _player.global_position.z)

	# Both are players: the one dashed through must not be shoved.
	await _sword_range(30.0)
	var other := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	other.position = Vector3(0, 0.02, -4.4)
	_world.add_child(other)
	other.set_physics_process(false)
	await physics_frame
	await physics_frame
	var stood := other.global_position
	var lowest := INF
	for i: int in 60:
		_step(NONE, DASH if i == 0 else 0)
		_drive(other, NONE, 0, 0.0)
		await physics_frame
		lowest = minf(lowest, other.global_position.y)
	_check("a player is cut and stays where they were", other.health.current == 3.5 and MovementMotor.flatten(other.global_position - stood).length() < 0.02
			and lowest > -0.05 and _player.global_position.distance_to(other.global_position) > 0.7, "health %.1f, moved %.3f, gap %.2f" % [
			other.health.current, other.global_position.distance_to(stood), _player.global_position.distance_to(other.global_position)])


## The crosshair's reach mark must agree with what a slash really hits.
func _reach() -> void:
	var wrong: Array[String] = []
	var near := 0
	for step: int in 12:
		for yaw: float in [0.0, 0.3, 0.6, 1.2]:
			await _range(1.0 + step * 0.25)
			_step(NONE, InputCommand.Action.TAKE_SWORD)
			_steps(25, NONE)
			var shown := _player.weapons.sword.enemy_in_reach(_player.weapons, yaw, 0.0)
			for i: int in 30:
				_step(NONE, InputCommand.Action.FIRE, yaw)
			near += int(shown)
			if shown != (_dummy().health.current < 5.0):
				wrong.append("%.2f m, %.1f" % [1.0 + step * 0.25, yaw])
	_check("the crosshair shows exactly what a slash reaches", wrong.is_empty() and near > 5 and near < 43, "%d of 48 in reach %s" % [near, wrong])


func _block() -> void:
	await _sword_range(20.0)
	var stamina := _player.stamina
	_step(NONE, BLOCK)
	_check("block goes up instantly", _player.weapons.data.blocking, _player.weapons.data.blocking)
	_steps(59, NONE, BLOCK)
	_check("holding costs 10 stamina a second", absf(stamina.current - 90.0) < 0.2, stamina.current)
	var shot := _bullet(0.0)
	_check("front bullet stopped for 10 stamina", shot.blocked and _player.health.current == 5.0
			and absf(stamina.current - 80.0) < 0.2, stamina.current)
	for setup: Array in [[50.0, true], [-50.0, true], [70.0, false], [-70.0, false], [180.0, false]]:
		await _sword_range(20.0)
		_step(NONE, BLOCK)
		shot = _bullet(setup[0])
		_check("bullet from %d degrees -> %s" % [setup[0], "blocked" if setup[1] else "hurts"],
				shot.blocked == bool(setup[1]) and (_player.health.current == 5.0) == bool(setup[1]), _player.health.current)

	# Bullets go back to whoever fired them, less precisely the further they fly.
	var hits_at: Dictionary[int, int] = {}
	for distance: int in [5, 40]:
		await _sword_range(float(distance))
		var returned: Array[ShotResult] = []
		_player.weapons.bullet_returned.connect(func(back: ShotResult) -> void: returned.append(back))
		hits_at[distance] = 0
		for i: int in 20:
			_player.stamina.reset()
			_step(NONE, BLOCK)
			_dummy().health.reset(5.0)
			var chest := _player.global_position + Vector3(i * 0.01 - 0.1, 1.2, 0)
			var from := _dummy().global_position + Vector3(0, 1.2, 0)
			Hitscan.fire(_dummy(), from, (chest - from).normalized(), 200.0, func(_d: float) -> float: return 0.5)
			hits_at[distance] += int(_dummy().health.current == 4.5)
		_check("every blocked bullet flies back from %d m" % distance, returned.size() == 20 and _player.health.current == 5.0, returned.size())
	_check("returned bullets hit up close, rarely from afar", hits_at[5] == 20 and hits_at[40] < 12, hits_at)

	# Real rifle fire rate against a held block.
	await _sword_range(20.0)
	var breaks: Array[int] = []
	_player.weapons.block_broken.connect(func() -> void: breaks.append(_player.current_tick))
	var ticks := 0
	var stopped := 0
	while _player.health.current == 5.0 and ticks < 300:
		_step(NONE, BLOCK)
		if ticks % 6 == 0:
			stopped += int(_bullet(0.0).blocked)
		ticks += 1
	_check("accurate rifle fire breaks block in about 0.9 s", breaks.size() == 1 and stopped in [9, 10] and ticks > 48 and ticks < 62,
			"%.2f s, %d bullets stopped" % [ticks / 60.0, stopped])
	while not _player.weapons.data.blocking and _player.current_tick < breaks[0] + 300:
		_step(NONE, BLOCK)
	ticks = _player.current_tick - breaks[0]
	_check("broken block returns after about 1.8 s", absf(ticks - 108) < 6, "%.2f s" % (ticks / 60.0))
	_steps(330, NONE)
	_check("stamina refills", _player.stamina.current == 100.0, _player.stamina.current)

	await _sword_range(20.0)
	_steps(60, Vector2(0, -1), BLOCK)
	_check("blocking slows running to 60%", absf(_speed() - 4.8) < 0.01, _speed())
	_steps(20, Vector2(0, -1))
	_check("full speed returns after", absf(_speed() - 8.0) < 0.01, _speed())
	_steps(3, NONE, BLOCK | ATTACK)
	_check("no attacking while blocking", _player.weapons.data.swing_tick == 0, _player.weapons.data.swing_tick)
	_step(NONE, SWAP)
	_steps(40, NONE, BLOCK)
	_check("rifle kit cannot block", not _player.weapons.data.blocking, _player.weapons.kit_name())

	# Restoring all saved state must replay the same.
	await _sword_range(2.5)
	_steps(5, NONE, BLOCK)
	var move := _player.motor.data.copy()
	var weapon := _player.weapons.data.copy()
	var saved := Vector2(_player.stamina.current, _player.stamina.regen_delay_ticks)
	var ends: Array[Array] = []
	for run: int in 2:
		_player.motor.restore(move)
		_player.weapons.data = weapon.copy()
		_player.stamina.current = saved.x
		_player.stamina.regen_delay_ticks = int(saved.y)
		_dummy().health.reset(5.0)
		_steps(20, FORWARD, BLOCK)
		_steps(50, NONE, ATTACK)
		_steps(40, Vector2(1, 0), BLOCK)
		ends.append([_player.global_position, _player.stamina.current, _dummy().health.current, _player.weapons.data.swing_tick])
	_check("replay from saved state matches", ends[0] == ends[1], ends[0])


func _shooter() -> void:
	await _sword_range(15.0)
	var shooter := await _add_shooter(Vector3(0, 0.01, 12))
	_dummy().queue_free()
	var first := -1
	for i: int in 420:
		shooter.simulate_tick()
		_step(NONE)
		if first < 0 and _player.health.current < 5.0:
			first = i
		if not _player.health.is_alive():
			break
	_check("shooter waits 0.5 s, then kills an idle player", first >= 30 and not _player.health.is_alive(), "first hit at %.2f s" % (first / 60.0))

	_player.respawn()
	for i: int in 90:
		shooter.simulate_tick()
		_step(NONE, BLOCK, PI)
	_check("blocking towards it takes no damage", _player.health.current == 5.0 and _player.stamina.current < 90.0,
			"%.0f stamina left" % _player.stamina.current)
	shooter.toggle()
	var stamina := _player.stamina.current
	for i: int in 200:
		shooter.simulate_tick()
		_step(NONE)
	_check("can be switched off", _player.health.current == 5.0 and _player.stamina.current > stamina, _player.health.current)
	shooter.toggle()

	# Out of range, and behind a wall.
	for setup: Array in [["out of range", Vector3(0, 0.01, 30), 0.0], ["behind a wall", Vector3(0, 0.01, 12), 1.0]]:
		var walls: Array[GrayboxBlock] = []
		if setup[2] > 0.0:
			walls.append(_box(Vector3(0, 0, 6), Vector3(8, 4, 1)))
		await _sword_range(15.0, walls)
		shooter = await _add_shooter(setup[1])
		for i: int in 200:
			shooter.simulate_tick()
			_step(NONE)
		_check("does not shoot when %s" % setup[0], _player.health.current == 5.0, _player.health.current)

	await _load_map("res://world/arena.tscn", Vector3(0, 0.02, 29))
	var placed := _world.get_node(^"ArenaTargets/Shooting") as ShootingDummy
	_check("arena shooter does not see the spawn", placed._find_target() == null, placed.global_position)
	_player.motor.teleport(Vector3(19.5, 0.02, -2))
	await physics_frame
	await physics_frame
	_check("arena shooter covers the lane", placed._find_target() == _player, _player.global_position)


## Two real players: a perfect-aim gunner who stands still, and a sword player
## who runs straight at them. Runs in real time because both can move.
func _balance() -> void:
	for setup: Array in [
			["30 m open ground, no block", 30.0, false, false, false, 1.0],
			# Up close the bullets that fly back win it. From further away most of them
			# miss, and the block breaks on the way.
			["16 m open ground, block held", 16.0, true, false, true, 1.0],
			["30 m open ground, block held", 30.0, true, false, false, 1.0],
			["12 m, just as the reload starts", 12.0, false, true, true, 1.0],
			["the same against a head hunter", 12.0, false, true, true, 1.62],
			["6 m against a head hunter, block held", 6.0, true, false, true, 1.62]]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(200, 1, 200))], Vector3(0, 0.02, 0))
		var gunner := _player
		var charger := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
		charger.position = Vector3(0, 0.02, -float(setup[1]))
		_world.add_child(charger)
		charger.set_physics_process(false)
		_drive(charger, NONE, SWAP, PI)
		for i: int in 25:
			_drive(charger, NONE, 0, PI)
			_drive(gunner, NONE, 0, 0.0)
		if setup[3]:
			gunner.weapons.data.ammo = 0
		await physics_frame
		await physics_frame
		var ticks := 0
		while gunner.health.is_alive() and charger.health.is_alive() and ticks < 480:
			await physics_frame
			var gap := gunner.global_position.distance_to(charger.global_position)
			var buttons := 0
			if gap < 2.6:
				buttons = ATTACK
			elif setup[2]:
				buttons = BLOCK
			_drive(charger, FORWARD if gap > 1.5 else NONE, buttons, PI)
			var look := charger.global_position + Vector3.UP * float(setup[5]) - gunner.motor.eye_position()
			var recoil := gunner.weapons.data.recoil
			_drive(gunner, NONE, ATTACK, atan2(-look.x, -look.z) - recoil.x,
					atan2(look.y, Vector2(look.x, look.z).length()) - recoil.y)
			ticks += 1
		var sword_won := not gunner.health.is_alive()
		_check("%s -> %s wins" % [setup[0], "sword" if setup[4] else "gun"], sword_won == bool(setup[4]) and ticks < 480,
				"%.2f s, %.1f m apart, gunner %.1f ticks, sword %.1f ticks" % [ticks / 60.0,
				gunner.global_position.distance_to(charger.global_position), gunner.health.current, charger.health.current])


# --- Helpers ---

## The melee key with the rifle in hand.
func _dagger() -> void:
	# [distance, how far the dummy is turned, damage]. At 0 it looks away.
	for case: Array in [[1.0, 180.0, 0.75], [2.0, 180.0, 0.75], [2.0, 0.0, 0.75], [2.9, 180.0, 0.0]]:
		await _dagger_range(case[0])
		_dummy().rotation_degrees.y = case[1]
		_step(NONE, STAB)
		_steps(11, NONE)
		var early := _hits.size()
		_steps(30, NONE)
		var dealt := 5.0 - _dummy().health.current
		_check("dagger at %.1f m, turned %d -> %.2f ticks" % case, dealt == case[2] and early == 0
				and _hits.size() == int(dealt > 0.0), "%.2f ticks, %d hits, %d early" % [dealt, _hits.size(), early])
	await _dagger_range(2.0)
	var ticks := 0
	while _dummy().health.is_alive() and ticks < 400:
		_step(NONE, STAB if ticks % 2 else 0)
		ticks += 1
	_check("seven kill, and it says what did it", _hits.size() == 7 and _hits[6].killed and _dummy().health.killed_with == &"dagger"
			and not _dummy().health.killed_by_blade and ticks > 240, "%d hits in %d ticks, %s" % [_hits.size(), ticks, _dummy().health.killed_with])

	await _dagger_range(2.0, [_box(Vector3(0, 0, -1.2), Vector3(4, 3, 0.2))])
	_step(NONE, STAB)
	_steps(40, NONE)
	_check("no dagger through walls", _hits.is_empty(), _hits.size())

	# The gun waits, its reload is off, and then it works again.
	await _dagger_range(20.0)
	var data := _player.weapons.data
	data.ammo = 3
	_step(NONE, InputCommand.Action.RELOAD)
	_steps(5, NONE)
	_step(NONE, STAB)
	_check("the dagger stops a reload", data.reload_ticks == 0 and data.dagger_tick == 1, data.reload_ticks)
	_steps(38, NONE, ATTACK | BLOCK)
	_check("no shooting or aiming meanwhile", _shots.is_empty() and data.aim == 0.0 and data.ammo == 3, "%d shots, aim %.2f" % [_shots.size(), data.aim])
	_steps(3, NONE, ATTACK)
	_check("then the gun fires again", _shots.size() == 1 and data.dagger_tick == 0, "%d shots" % _shots.size())

	await _dagger_range(2.0)
	_step(NONE, STAB)
	_steps(3, NONE)
	_step(NONE, InputCommand.Action.TAKE_SWORD)
	_steps(60, NONE)
	_check("changing weapons puts the dagger away", _hits.is_empty() and _player.weapons.data.dagger_tick == 0, _hits.size())
	_dummy().rotation_degrees.y = 180.0
	_step(NONE, STAB)
	_steps(40, NONE)
	_check("with the katana the key is its own stab", _hits.size() == 1 and not _hits[0].dagger and _dummy().health.current == 2.5, _dummy().health.current)


## Everything but the katana, and how it looks: one dagger, and no weapon with it.
func _dagger_kits() -> void:
	for kit: int in WeaponHolder.Kit.values():
		if kit == WeaponHolder.Kit.SWORD:
			continue
		await _dagger_range(1.8)
		var holder := _player.weapons
		holder._allowed_kits.assign([kit, WeaponHolder.Kit.SWORD])
		holder.start_with_first()
		_steps(60, NONE)
		var view := _player.get_node(^"PlayerView/Camera3D/WeaponView") as WeaponView
		var arms := _player.get_node(^"PlayerView/Camera3D/Arms") as ArmView
		_step(NONE, STAB)
		var shown := 0
		var wrong: Array[String] = []
		var bend := 0.0
		for i: int in 45:
			_step(NONE)
			view._process(Ticks.DELTA)
			arms._process(Ticks.DELTA)
			if view.dagger.out:
				shown += 1
				for other: Node3D in view.find_children("*", "Node3D", false, false):
					if other != view.dagger and other.visible and other.get_child_count() and other.name in [&"Gun", &"Shotgun", &"Sniper", &"NewGuns", &"Sword", &"Grimoire", &"Thrown", &"Pen", &"Bow", &"Launcher"] \
							and not (other is NewGunsView and not view.new_guns.shown):
						wrong.append("%s at %d" % [other.name, i])
				var right := arms._right
				var wrist := right.global_transform * right.get_bone_global_pose(right.find_bone("wrist"))
				bend = maxf(bend, rad_to_deg(wrist.basis.y.normalized().angle_to(right.global_basis.z)))
		_check("%s: dagger out alone, hits once, wrist %.0f" % [holder.kit_name(), bend], shown > 15 and wrong.is_empty() and _hits.size() == 1
				and _dummy().health.current == 4.25 and not view.dagger.out and bend < rad_to_deg(ArmView.MOST_BEND) + 0.5,
				"%d frames, %d hits, health %.2f %s" % [shown, _hits.size(), _dummy().health.current, wrong.slice(0, 3)])


func _dagger_range(distance: float, extra: Array[GrayboxBlock] = []) -> void:
	await _range(distance, extra)
	_hits = []
	_player.weapons.melee_hit.connect(func(hit: MeleeHit) -> void: _hits.append(hit))
	_steps(20, NONE)


func _sword_range(distance: float, extra: Array[GrayboxBlock] = []) -> void:
	await _range(distance, extra)
	_hits = []
	_player.weapons.melee_hit.connect(func(hit: MeleeHit) -> void: _hits.append(hit))
	_step(NONE, SWAP)
	_steps(20, NONE)


func _add_shooter(at: Vector3) -> ShootingDummy:
	var shooter := (load("res://world/shooting_dummy.tscn") as PackedScene).instantiate() as ShootingDummy
	shooter.position = at
	_world.add_child(shooter)
	shooter.set_physics_process(false)
	await physics_frame
	await physics_frame
	return shooter


## One half tick bullet from 10 m away, at an angle from straight ahead.
func _bullet(degrees: float) -> ShotResult:
	var chest := _player.global_position + Vector3.UP * 1.2
	var from := chest + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees)) * 10.0
	return Hitscan.fire(_dummy(), from, (chest - from).normalized(), 50.0, func(_distance: float) -> float: return 0.5)
