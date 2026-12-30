class_name Rifle
extends RefCounted
## Mid-range hitscan rifle. Keeps no state of its own; see WeaponData.

const HIT_MASK: int = 3  # World and players.

var tuning: RifleTuning


func _init(rifle_tuning: RifleTuning) -> void:
	tuning = rifle_tuning


## Runs every tick, even while the rifle is put away.
func cool_down(data: WeaponData) -> void:
	data.fire_cooldown_ticks = maxi(0, data.fire_cooldown_ticks - 1)
	data.ticks_since_shot += 1
	if data.ticks_since_shot <= Ticks.from_seconds(tuning.recoil_recovery_delay):
		return
	data.burst_shots = 0
	data.recoil = data.recoil.move_toward(
			Vector2.ZERO, deg_to_rad(tuning.recoil_recovery_speed) * Ticks.DELTA)
	data.shot_spread = move_toward(data.shot_spread, 0.0, tuning.spread_recovery_speed * Ticks.DELTA)


## Runs every tick while the rifle is held and ready.
func tick(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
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
	if command.is_held(InputCommand.Action.FIRE) and data.fire_cooldown_ticks == 0:
		_fire(holder, command)


## Current spread in degrees.
func spread(data: WeaponData, motor: MovementMotor) -> float:
	var speed := MovementMotor.flatten(motor.data.velocity).length()
	var total := tuning.spread_base
	total += tuning.spread_moving * clampf(speed / motor.tuning.run_speed, 0.0, 1.0)
	if not motor.data.grounded:
		total += tuning.spread_air
	elif motor.data.state == MovementMotor.StateId.GROUND and motor.is_crouched():
		total *= tuning.spread_crouch_multiplier
	return total + data.shot_spread


func damage_at(distance: float) -> float:
	var falloff := clampf(inverse_lerp(tuning.falloff_start, tuning.falloff_end, distance), 0.0, 1.0)
	return lerpf(tuning.damage, tuning.damage_at_falloff_end, falloff)


func _start_reload(holder: WeaponHolder) -> void:
	holder.data.reload_ticks = maxi(1, Ticks.from_seconds(tuning.reload_time))
	holder.reload_started.emit()


func _fire(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	data.ammo -= 1
	data.total_shots += 1
	data.fire_cooldown_ticks = maxi(1, roundi(Ticks.RATE / tuning.shots_per_second))
	data.ticks_since_shot = 0

	var shot := _trace(holder, _aim(holder, command))
	# The kick comes after the bullet, so the first shot goes exactly where you aim.
	var kick := Vector2(
			sin(data.burst_shots * 0.9) * tuning.recoil_side, tuning.recoil_up)
	data.recoil += Vector2(deg_to_rad(kick.x), deg_to_rad(kick.y))
	data.recoil.y = minf(data.recoil.y, deg_to_rad(tuning.recoil_max_up))
	data.burst_shots += 1
	data.shot_spread = minf(data.shot_spread + tuning.spread_per_shot, tuning.spread_per_shot_max)
	holder.fired.emit(shot)


func _aim(holder: WeaponHolder, command: InputCommand) -> Vector3:
	var data := holder.data
	# Seeded by tick and shot, so a server gets the same spread from the same input.
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector2i(command.tick, data.total_shots))
	var angle := random.randf() * TAU
	var offset := tan(deg_to_rad(spread(data, holder.motor))) * sqrt(random.randf())
	var pitch := clampf(command.pitch + data.recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	var aim := Basis.from_euler(Vector3(pitch, command.yaw + data.recoil.x, 0.0))
	return aim * Vector3(cos(angle) * offset, sin(angle) * offset, -1.0).normalized()


func _trace(holder: WeaponHolder, direction: Vector3) -> ShotResult:
	var shot := ShotResult.new()
	shot.from = holder.motor.eye_position()
	shot.to = shot.from + direction * tuning.max_range
	var query := PhysicsRayQueryParameters3D.create(shot.from, shot.to, HIT_MASK, [holder.body.get_rid()])
	var hit := holder.body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return shot
	shot.hit_something = true
	shot.to = hit.position
	shot.normal = hit.normal
	var health := HealthComponent.of(hit.collider as Object)
	if health:
		shot.damage = health.apply_damage(damage_at(shot.from.distance_to(shot.to)))
		shot.killed = shot.damage > 0.0 and not health.is_alive()
	return shot
