class_name Shotgun
extends Rifle
## Fires a handful of pellets at once. Reloading, recoil and cooldown are the
## rifle's; only the shot itself is different.


func _pellet_tuning() -> ShotgunTuning:
	return tuning as ShotgunTuning


## The pattern does not change with movement, so the crosshair stays put.
func spread(_data: WeaponData, _motor: MovementMotor) -> float:
	return _pellet_tuning().pellet_spread


func _fire(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	data.ammo -= 1
	data.total_shots += 1
	data.fire_cooldown_ticks = maxi(1, roundi(Ticks.RATE / tuning.shots_per_second))
	data.ticks_since_shot = 0

	# Seeded like the rifle, so a server gets the same pattern from the same input.
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector2i(command.tick, data.total_shots))
	var pitch := clampf(command.pitch + data.recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	var aim := Basis.from_euler(Vector3(pitch, command.yaw + data.recoil.x, 0.0))
	var volley: Array[ShotResult] = []
	for offset: Vector2 in pattern(random):
		var direction := aim * Vector3(offset.x, offset.y, -1.0).normalized()
		volley.append(Hitscan.fire(
				holder.body, holder.motor.eye_position(), direction, tuning.max_range, damage_at))

	data.recoil += Vector2(
			deg_to_rad(tuning.recoil_side) * random.randf_range(-1.0, 1.0), deg_to_rad(tuning.recoil_up))
	data.recoil.y = minf(data.recoil.y, deg_to_rad(tuning.recoil_max_up))
	holder.volley_fired.emit(volley)


## Where each pellet goes, as sideways and upward slopes from the aim.
## Rings keep it even: never a hole in the middle, never one lucky clump.
func pattern(random: RandomNumberGenerator) -> Array[Vector2]:
	var values := _pellet_tuning()
	var edge := tan(deg_to_rad(values.pellet_spread))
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
