class_name Shotgun
extends Rifle
## Fires a handful of pellets at once, and is loaded one shell at a time. Recoil
## and cooldown are the rifle's.
##
## The block button fires the Flint-Knock: one shell in a tighter blast that
## reaches further, pushes you backwards and knocks back the enemies it hits.
## Until the next one see WeaponHolder.COOLING.


func tick(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	data.fire_buffer_ticks = maxi(0, data.fire_buffer_ticks - 1)
	data.flint_buffer_ticks = maxi(0, data.flint_buffer_ticks - 1)
	if data.reload_ticks > 0:
		_load_shell(holder)
		if data.reload_ticks > 0 and not _is_reload_cut(holder):
			data.fire_buffer_ticks = 0
			data.flint_buffer_ticks = 0
			return
		data.reload_ticks = 0
	if holder.was_pressed(InputCommand.Action.FIRE):
		data.fire_buffer_ticks = maxi(data.fire_buffer_ticks, Ticks.from_seconds(tuning.fire_buffer_time) + 1)
	if holder.was_pressed(InputCommand.Action.BLOCK):
		_ask_for_flint(holder)
	if data.ammo == 0 or holder.was_pressed(InputCommand.Action.RELOAD) and data.ammo < tuning.magazine_size:
		data.flint_buffer_ticks = 0
		_start_reload(holder)
		return
	if (data.flint_buffer_ticks > 0 and data.fire_cooldown_ticks == 0 and holder.cooling(WeaponHolder.Kit.SHOTGUN) == 0
			and holder.motor.data.state != MovementMotor.StateId.MANTLE):
		_fire_flint(holder, command)
		return
	_pull_trigger(holder, command)


func _start_reload(holder: WeaponHolder) -> void:
	holder.data.loaded_shells = 0
	super(holder)


## reload_ticks is what is left of this shell.
func _load_shell(holder: WeaponHolder) -> void:
	var data := holder.data
	data.reload_ticks -= 1
	if data.reload_ticks > 0:
		return
	data.ammo += 1
	data.loaded_shells += 1
	holder.reload_finished.emit()
	if data.ammo < tuning.magazine_size:
		data.reload_ticks = maxi(1, Ticks.from_seconds(tuning.reload_time))


## With one shell in, a click fires instead of loading the rest. If the last shot
## was only just now, it fires as soon as the gun is ready again.
func _is_reload_cut(holder: WeaponHolder) -> bool:
	var data := holder.data
	if data.loaded_shells == 0:
		return false
	if holder.was_pressed(InputCommand.Action.FIRE):
		data.fire_buffer_ticks = data.fire_cooldown_ticks + 1
		return true
	return holder.was_pressed(InputCommand.Action.BLOCK) and _ask_for_flint(holder)


## A click during the pump, or a moment too early, still counts. True if the
## shot is coming.
func _ask_for_flint(holder: WeaponHolder) -> bool:
	var data := holder.data
	var early := Ticks.from_seconds(_pellet_tuning().flint_buffer_time)
	var wait := holder.cooling(WeaponHolder.Kit.SHOTGUN)
	if wait > maxi(early, data.fire_cooldown_ticks):
		return false
	data.flint_buffer_ticks = maxi(early, data.fire_cooldown_ticks) + 1
	return true


func _fire_flint(holder: WeaponHolder, command: InputCommand) -> void:
	var values := _pellet_tuning()
	holder.data.flint_buffer_ticks = 0
	holder.data.fire_buffer_ticks = 0
	holder.start_cooling(WeaponHolder.Kit.SHOTGUN, values.flint_cooldown)
	holder.flint_fired.emit()
	_shoot(holder, command, true)
	# At the pace of Bomb defusal nobody is thrown around.
	if not holder.motor.abilities.mobility.slow_pace:
		_push(holder, command)


## Adds to the speed you have, so it can stretch, bend or brake a satchel launch.
func _push(holder: WeaponHolder, command: InputCommand) -> void:
	var values := _pellet_tuning()
	var move := holder.motor.data
	var away := Basis.from_euler(Vector3(command.pitch, command.yaw, 0.0)) * Vector3.BACK
	var push := away * values.push_speed
	var ability := holder.motor.abilities.data
	# Never less than the full lift, however fast you were falling.
	var least_rise := -INF
	if away.y > 0.0 and not ability.push_lift_used:
		least_rise = away.y * values.push_down_lift
	var flat := MovementMotor.flatten(move.velocity)
	var back := MovementMotor.flatten(push)
	if move.grounded:
		# Running forward would cancel the push, so that part of your speed goes first.
		var direction := back.normalized()
		flat -= direction * minf(flat.dot(direction), 0.0)
		push.y = maxf(push.y, values.push_ground_lift)
		move.velocity.y = 0.0
		move.grounded = false
		move.coyote_ticks = 0
		move.state = MovementMotor.StateId.AIR
	if away.y > 0.5:
		ability.push_lift_used = true
	var limit := maxf(holder.motor.abilities.blast_tuning.speed_cap(), flat.length())
	flat = (flat + back).limit_length(limit)
	move.velocity = Vector3(flat.x, maxf(move.velocity.y + push.y, least_rise), flat.z)


func _pellet_tuning() -> ShotgunTuning:
	return tuning as ShotgunTuning


## The pattern does not change with movement, so the crosshair stays put.
func spread(_data: WeaponData, _motor: MovementMotor) -> float:
	return _pellet_tuning().pellet_spread


func flint_damage_at(distance: float) -> float:
	var values := _pellet_tuning()
	return _fall_off(distance, values.flint_falloff_start, values.flint_falloff_end)


## How fast an enemy is thrown away by the Flint-Knock, in m/s.
func knock_speed_at(distance: float) -> float:
	var values := _pellet_tuning()
	return lerpf(values.knock_speed, values.knock_speed_far,
			clampf(inverse_lerp(values.knock_near, values.flint_falloff_end, distance), 0.0, 1.0))


func _fire(holder: WeaponHolder, command: InputCommand) -> void:
	_shoot(holder, command, false)


func _shoot(holder: WeaponHolder, command: InputCommand, flint: bool) -> void:
	var data := holder.data
	data.ammo -= 1
	data.fire_buffer_ticks = 0
	data.total_shots += 1
	data.fire_cooldown_ticks = maxi(1, roundi(Ticks.RATE / tuning.shots_per_second))
	data.ticks_since_shot = 0

	# Seeded like the rifle, so a server gets the same pattern from the same input.
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector2i(command.tick, data.total_shots))
	var pitch := clampf(command.pitch + data.recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	var aim := Basis.from_euler(Vector3(pitch, command.yaw + data.recoil.x, 0.0))
	var volley := _blast(holder, aim, random, flint)
	_kick(data, Vector2(tuning.recoil_side * random.randf_range(-1.0, 1.0),
			_pellet_tuning().flint_recoil_up if flint else tuning.recoil_up))
	holder.volley_fired.emit(volley)


## What comes out of one shell.
func _blast(holder: WeaponHolder, aim: Basis, random: RandomNumberGenerator, flint: bool) -> Array[ShotResult]:
	var values := _pellet_tuning()
	var volley: Array[ShotResult] = []
	var reach := flint_damage_at if flint else damage_at
	HealthComponent.start_volley()
	for offset: Vector2 in pattern(random, values.flint_spread if flint else spread(holder.data, holder.motor)):
		var direction := aim * Vector3(offset.x, offset.y, -1.0).normalized()
		volley.append(Hitscan.fire(
				holder.body, holder.motor.eye_position(), direction, tuning.max_range, reach,
				0, values.pellet_block_cost, tuning.headshot_multiplier))
	if flint and not holder.motor.abilities.mobility.slow_pace:
		_knock_back(holder, volley)  # First, so that whoever dies of it falls that way.
	HealthComponent.end_volley(volley, values.flint_most_damage if flint else INF)
	return volley


## Throws every enemy that was hit away from the shooter, once. Only the host
## decides that, like all harm, and a sword block stops it.
func _knock_back(holder: WeaponHolder, volley: Array[ShotResult]) -> void:
	var thrown: Array[Player] = []
	for shot: ShotResult in volley:
		var target := shot.victim as Player
		if (target == null or shot.blocked or thrown.has(target) or not target.health.authority
				or target.health.is_spared()):
			continue
		thrown.append(target)
		var way := MovementMotor.flatten(target.motor.data.position - holder.motor.data.position)
		if way.length() < 0.1:
			way = MovementMotor.flatten(shot.to - shot.from)
		target.abilities.knock_back(way.normalized(), knock_speed_at(shot.from.distance_to(shot.to)),
				_pellet_tuning().knock_lift)


## Where each pellet goes, as sideways and upward slopes from the aim.
## Rings keep it even: never a hole in the middle, never one lucky clump.
func pattern(random: RandomNumberGenerator, half_angle: float) -> Array[Vector2]:
	var values := _pellet_tuning()
	var edge := tan(deg_to_rad(half_angle))
	var inner := maxi(0, roundi((values.pellets - 1) / 3.0))
	var outer := maxi(0, values.pellets - 1 - inner)
	var turn := random.randf() * TAU
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for i: int in inner:
		offsets.append(Vector2.from_angle(turn + TAU * i / inner) * edge * 0.4)
	for i: int in outer:
		offsets.append(Vector2.from_angle(-turn + TAU * i / outer) * edge * 0.85)
	for i: int in offsets.size():
		var stray := Vector2.from_angle(random.randf() * TAU) * random.randf()
		offsets[i] = (offsets[i] + stray * edge * values.pellet_scatter).limit_length(edge)
	return offsets
