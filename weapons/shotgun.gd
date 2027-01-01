class_name Shotgun
extends Rifle
## Fires a handful of pellets at once. Reloading, recoil and cooldown are the
## rifle's; only the shot itself is different.


## NONE also covers a button that was already down when a reload ended: that
## should not fire by surprise. SPENT fired, and must be let go before it aims.
enum Click { NONE, PUSH, SPENT }


## The first click of the block button after a reload fires a normal shell that
## also pushes you backwards. Later clicks aim down the sight, see RifleStance.
func tick(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	var reloading := data.reload_ticks > 0
	var ready := data.reload_ticks == 0 and data.ammo > 0 and data.fire_cooldown_ticks == 0
	if (ready and data.push_click == Click.PUSH
			and holder.motor.data.state != MovementMotor.StateId.MANTLE):
		_fire(holder, command)
		_push(holder, command)
		data.push_used = true
		data.push_click = Click.SPENT
		return
	super(holder, command)
	if reloading and data.reload_ticks == 0:
		data.push_used = false


## Runs every tick, also while the shotgun is put away.
static func read_click(holder: WeaponHolder, command: InputCommand, in_hand: bool) -> void:
	var data := holder.data
	if not in_hand or data.reload_ticks > 0 or not command.is_held(InputCommand.Action.BLOCK):
		data.push_click = Click.NONE
	elif holder.motor.abilities.mobility.slow_pace:
		data.push_used = true  # No push, so the button aims.
		data.push_click = Click.NONE
	elif holder.was_pressed(InputCommand.Action.BLOCK) and not data.push_used:
		data.push_click = Click.PUSH


static func can_aim(data: WeaponData) -> bool:
	return data.push_used and data.push_click == Click.NONE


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
	holder.push_fired.emit()


func _pellet_tuning() -> ShotgunTuning:
	return tuning as ShotgunTuning


## The pattern does not change with movement, so the crosshair stays put. Only
## aiming makes it tighter.
func spread(data: WeaponData, _motor: MovementMotor) -> float:
	return _pellet_tuning().pellet_spread * lerpf(1.0, tuning.aim_spread_multiplier, data.aim)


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
	var volley := _blast(holder, aim, random)
	_kick(data, Vector2(tuning.recoil_side * random.randf_range(-1.0, 1.0), tuning.recoil_up))
	holder.volley_fired.emit(volley)


## What comes out of one shell.
func _blast(holder: WeaponHolder, aim: Basis, random: RandomNumberGenerator) -> Array[ShotResult]:
	var volley: Array[ShotResult] = []
	HealthComponent.start_volley()
	for offset: Vector2 in pattern(random, spread(holder.data, holder.motor)):
		var direction := aim * Vector3(offset.x, offset.y, -1.0).normalized()
		volley.append(Hitscan.fire(
				holder.body, holder.motor.eye_position(), direction, tuning.max_range, damage_at,
				0, _pellet_tuning().pellet_block_cost, tuning.headshot_multiplier))
	HealthComponent.end_volley(volley)
	return volley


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
