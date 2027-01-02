class_name Rifle
extends RefCounted
## Mid-range hitscan rifle, and every other gun that fires one bullet at a time:
## what sets those apart is in their tuning files. Keeps no state of its own; see WeaponData.

var tuning: RifleTuning
## Multiplies the kick. What the player picked, see AvatarBuild.recoil.
var recoil_share: float = 1.0


func _init(rifle_tuning: RifleTuning) -> void:
	tuning = rifle_tuning


## Runs every tick, even while the rifle is put away.
func cool_down(data: WeaponData) -> void:
	data.fire_cooldown_ticks = maxi(0, data.fire_cooldown_ticks - 1)
	data.ticks_since_shot += 1
	if data.ticks_since_shot <= Ticks.from_seconds(tuning.recoil_recovery_delay):
		return
	data.burst_shots = 0
	# Quick at first, then gentle, so the sight does not stop with a jolt.
	var left := data.recoil.distance_to(data.recoil_kept)
	data.recoil = data.recoil.move_toward(data.recoil_kept, left * (1.0 - exp(-tuning.recoil_recovery_rate * Ticks.DELTA))
			+ deg_to_rad(tuning.recoil_recovery_speed) * Ticks.DELTA)
	data.shot_spread = move_toward(data.shot_spread, 0.0, tuning.spread_recovery_speed * Ticks.DELTA)


## Runs every tick while the rifle is held and ready.
func tick(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	data.fire_buffer_ticks = maxi(0, data.fire_buffer_ticks - 1)
	if holder.was_pressed(InputCommand.Action.FIRE):
		data.fire_buffer_ticks = Ticks.from_seconds(tuning.fire_buffer_time) + 1
	if data.reload_ticks > 0:
		data.reload_ticks -= 1
		if data.reload_ticks == 0:
			data.ammo = tuning.magazine_size
			holder.reload_finished.emit()
		return
	if holder.was_pressed(InputCommand.Action.RELOAD) and data.ammo < tuning.magazine_size:
		_start_reload(holder)
		return
	if data.ammo == 0:
		_start_reload(holder)
		return
	_pull_trigger(holder, command)


## Loaded and not reloading. Fires if the player wants to.
func _pull_trigger(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	var held := tuning.automatic and command.is_held(InputCommand.Action.FIRE)
	if (held or data.fire_buffer_ticks > 0) and data.fire_cooldown_ticks == 0:
		_fire(holder, command)


## Current spread in degrees.
func spread(data: WeaponData, motor: MovementMotor) -> float:
	var speed := MovementMotor.flatten(motor.data.velocity).length()
	var total := tuning.spread_base
	if motor.abilities.mobility.slow_pace:
		if motor.data.grounded and motor.is_crouched():
			total *= tuning.spread_crouch_multiplier
		return ((total + data.shot_spread) * lerpf(1.0, tuning.aim_spread_multiplier, data.aim)
				+ motor.abilities.slow_tuning.extra_spread(speed / motor.tuning.run_speed, motor.data.grounded, data.aim))
	var moving := tuning.spread_moving * clampf(speed / motor.tuning.run_speed, 0.0, 1.0)
	if motor.data.state == MovementMotor.StateId.SLIDE:
		moving *= motor.abilities.gun_tuning.slide_spread_share
	total += moving
	var in_air := 0.0
	if not motor.data.grounded:
		in_air = tuning.spread_air * lerpf(1.0, tuning.aim_air_spread_multiplier, data.aim)
	elif motor.data.state == MovementMotor.StateId.GROUND and motor.is_crouched():
		total *= tuning.spread_crouch_multiplier
	return (total + data.shot_spread) * lerpf(1.0, tuning.aim_spread_multiplier, data.aim) + in_air


func damage_at(distance: float) -> float:
	return _fall_off(distance, tuning.falloff_start, tuning.falloff_end)


func _fall_off(distance: float, start: float, end: float) -> float:
	var falloff := clampf(inverse_lerp(start, end, distance), 0.0, 1.0)
	return lerpf(tuning.damage, tuning.damage_at_falloff_end, falloff)


func _start_reload(holder: WeaponHolder) -> void:
	holder.data.reload_ticks = maxi(1, Ticks.from_seconds(tuning.reload_time))
	holder.reload_started.emit()


func _fire(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	data.ammo -= 1
	data.fire_buffer_ticks = 0
	data.total_shots += 1
	data.fire_cooldown_ticks = maxi(1, roundi(Ticks.RATE / tuning.shots_per_second))
	data.ticks_since_shot = 0

	# Only for the kill feed. Decided now, whatever the scope does after the shot.
	HealthComponent.no_scope = data.kit == WeaponHolder.Kit.SNIPER and not PlayerView.scope_is_up(data.aim)
	var shot := Hitscan.fire(holder.body, holder.motor.eye_position(),
			_aim(holder, command), tuning.max_range, damage_at, 0, tuning.block_cost, tuning.headshot_multiplier,
			Hitscan.Kind.RAIL if tuning.goes_through_blocks else Hitscan.Kind.BULLET)
	HealthComponent.no_scope = false
	shot.left = tuning.is_pair and data.total_shots % 2 == 0
	# The kick comes after the bullet, so the first shot goes exactly where you aim.
	var kick := Vector2(
			sin(data.burst_shots * 0.9) * tuning.recoil_side, tuning.recoil_up)
	kick *= lerpf(1.0, tuning.aim_recoil_multiplier, data.aim)
	_kick(data, kick)
	data.burst_shots += 1
	data.shot_spread = minf(data.shot_spread + tuning.spread_per_shot, tuning.spread_per_shot_max)
	holder.fired.emit(shot)


## Moves the aim by this many degrees, sideways and up.
func _kick(data: WeaponData, degrees: Vector2) -> void:
	data.recoil += Vector2(deg_to_rad(degrees.x), deg_to_rad(degrees.y)) * recoil_share
	data.recoil.y = minf(data.recoil.y, deg_to_rad(tuning.recoil_max_up) * recoil_share)


func _aim(holder: WeaponHolder, command: InputCommand) -> Vector3:
	var data := holder.data
	# Seeded by tick and shot, so a server gets the same spread from the same input.
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector2i(command.tick, data.total_shots))
	var pitch := clampf(command.pitch + data.recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	var aim := Basis.from_euler(Vector3(pitch, command.yaw + data.recoil.x, 0.0))
	return Hitscan.spread_direction(aim, spread(data, holder.motor), random)
