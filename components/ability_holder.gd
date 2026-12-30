class_name AbilityHolder
extends Node
## Decides when movement abilities may start, and keeps their cooldowns.
## The moves themselves are movement states in player/states.
## The signals are for effects and sound only.

signal dashed
signal grapple_fired
signal grapple_hit
signal grapple_missed
## The cooldown just ran out.
signal grapple_ready
signal blinked
signal blink_failed

const SWORD_STATES: Array[int] = [
	MovementMotor.StateId.DASH, MovementMotor.StateId.WALL_RUN, MovementMotor.StateId.GRAPPLE]
const ENEMY_MASK: int = 2
## Too little fuel to be worth starting the jet, in seconds.
const MIN_HOVER_FUEL: float = 0.1
## A blink shorter than this does not happen, and costs nothing.
const MIN_BLINK_DISTANCE: float = 0.5

@export var sword_tuning: SwordMovementTuning
@export var gun_tuning: GunMovementTuning

var data: AbilityData = AbilityData.new()

var _body: CharacterBody3D
var _motor: MovementMotor
var _weapons: WeaponHolder


func setup(body: CharacterBody3D, motor: MovementMotor, weapons: WeaponHolder) -> void:
	_body = body
	_motor = motor
	_weapons = weapons
	motor.abilities = self
	reset()


func reset() -> void:
	data = AbilityData.new()
	data.fuel = gun_tuning.fuel_time


func set_tuning(sword: SwordMovementTuning, gun: GunMovementTuning) -> void:
	sword_tuning = sword
	gun_tuning = gun
	data.fuel = gun.fuel_time


## Runs before movement each tick.
func simulate(command: InputCommand) -> void:
	data.dash_cooldown_ticks = maxi(0, data.dash_cooldown_ticks - 1)
	if data.grapple_cooldown_ticks > 0:
		data.grapple_cooldown_ticks -= 1
		if data.grapple_cooldown_ticks == 0:
			grapple_ready.emit()
	data.blink_cooldown_ticks = maxi(0, data.blink_cooldown_ticks - 1)
	if _motor.data.grounded:
		data.wall_normal = Vector3.ZERO  # Touching the ground makes every wall fresh.
		_refill_fuel()
	_stop_moves_of_other_kit(command)
	if _motor.data.state != MovementMotor.StateId.MANTLE:
		var pressed := command.buttons & ~_motor.data.previous_buttons
		if has_sword_moves():
			_simulate_sword(command, pressed)
		elif has_gun_moves():
			_simulate_gun(command, pressed)
	_simulate_harpoon(command)


func _simulate_sword(command: InputCommand, pressed: int) -> void:
	if pressed & InputCommand.Action.GRAPPLE:
		_press_grapple(command)
	elif pressed & InputCommand.Action.DASH and can_dash():
		data.dash_cooldown_ticks = Ticks.from_seconds(sword_tuning.dash_cooldown)
		_motor.change_state(MovementMotor.StateId.DASH, command)
		dashed.emit()


## Sword in hand and ready.
func has_sword_moves() -> bool:
	return _weapons.data.kit == WeaponHolder.Kit.SWORD and _weapons.data.swap_ticks == 0


## Gun in hand and ready.
func has_gun_moves() -> bool:
	return _weapons.data.kit == WeaponHolder.Kit.GUN and _weapons.data.swap_ticks == 0


func can_dash() -> bool:
	return data.dash_cooldown_ticks == 0 and not _weapons.data.blocking


## What the grapple would grab: {} for nothing, otherwise "point" and "enemy",
## where enemy is an instance id or 0 for a surface.
func find_grapple_target(yaw: float, pitch: float) -> Dictionary:
	var direction := Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3.FORWARD
	return _find_hook(_motor.eye_position(), direction, sword_tuning.grapple_range)


## The first thing a harpoon would catch on a straight path.
func _find_hook(from: Vector3, direction: Vector3, distance: float) -> Dictionary:
	var space := _body.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
			from, from + direction * distance, Hitscan.HIT_MASK, [_body.get_rid()])
	var hit := space.intersect_ray(ray)
	if not hit.is_empty() and _is_enemy(hit.collider as Node):
		return {"point": hit.position, "enemy": (hit.collider as Object).get_instance_id()}

	# A near miss still catches an enemy, as long as nothing is in the way.
	var free_distance := distance
	if not hit.is_empty():
		free_distance = from.distance_to(hit.position as Vector3)
	var ball := SphereShape3D.new()
	ball.radius = sword_tuning.grapple_enemy_assist
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = ball
	sweep.transform = Transform3D(Basis.IDENTITY, from)
	sweep.motion = direction * free_distance
	sweep.collision_mask = ENEMY_MASK
	sweep.exclude = [_body.get_rid()]
	var fractions := space.cast_motion(sweep)
	if fractions[1] < 1.0:
		sweep.transform.origin = from + sweep.motion * fractions[1]
		sweep.motion = Vector3.ZERO
		sweep.margin = 0.05
		for overlap: Dictionary in space.intersect_shape(sweep, 4):
			var enemy := overlap.collider as Node3D
			var middle := enemy.global_position + Vector3.UP * 0.9
			var sight := PhysicsRayQueryParameters3D.create(from, middle, MovementMotor.WORLD_MASK)
			if _is_enemy(enemy) and space.intersect_ray(sight).is_empty():
				return {"point": middle, "enemy": enemy.get_instance_id()}
	if hit.is_empty():
		return {}
	return {"point": hit.position, "enemy": 0}


func _simulate_gun(command: InputCommand, pressed: int) -> void:
	if pressed & InputCommand.Action.DASH and data.blink_cooldown_ticks == 0:
		_blink(command)
	elif pressed & InputCommand.Action.JUMP and _can_hover():
		_motor.change_state(MovementMotor.StateId.HOVER, command)


func _can_hover() -> bool:
	var move := _motor.data
	if move.state != MovementMotor.StateId.AIR or move.coyote_ticks > 1 or data.fuel < MIN_HOVER_FUEL:
		return false
	# About to land: let the press count as an early jump instead.
	var fall := maxf(0.0, -move.velocity.y) * _motor.tuning.jump_buffer_time
	return fall == 0.0 or not _motor.is_floor_within(fall)


func _refill_fuel() -> void:
	if data.fuel_delay_ticks > 0:
		data.fuel_delay_ticks -= 1
		return
	var per_second := gun_tuning.fuel_time / maxf(gun_tuning.fuel_refill_time, Ticks.DELTA)
	data.fuel = minf(data.fuel + per_second * Ticks.DELTA, gun_tuning.fuel_time)


## Always straight back from where you look, whatever keys are held.
func _blink(command: InputCommand) -> void:
	var back := -command.facing()
	if _motor.blink(back, gun_tuning.blink_distance) < MIN_BLINK_DISTANCE:
		blink_failed.emit()
		return
	data.blink_cooldown_ticks = Ticks.from_seconds(gun_tuning.blink_cooldown)
	_motor.data.velocity = back * gun_tuning.blink_exit_speed
	var on_ground := _motor.data.grounded and _motor.update_ground()
	_motor.change_state(MovementMotor.StateId.GROUND if on_ground else MovementMotor.StateId.AIR, command)
	blinked.emit()


func _stop_moves_of_other_kit(command: InputCommand) -> void:
	var state := _motor.data.state
	if ((state in SWORD_STATES and not has_sword_moves())
			or (state == MovementMotor.StateId.HOVER and not has_gun_moves())):
		_motor.change_state(MovementMotor.StateId.AIR, command)


func _press_grapple(command: InputCommand) -> void:
	if _motor.data.state == MovementMotor.StateId.GRAPPLE:
		GrappleState.release(_motor)
		_motor.change_state(MovementMotor.StateId.AIR, command)
		return
	if data.grapple_cooldown_ticks > 0 or data.harpoon != AbilityData.Harpoon.STOWED:
		return
	data.harpoon = AbilityData.Harpoon.FLYING
	data.harpoon_position = _motor.eye_position()
	data.harpoon_direction = Basis.from_euler(Vector3(command.pitch, command.yaw, 0.0)) * Vector3.FORWARD
	data.harpoon_distance = 0.0
	data.harpoon_ticks = 0
	grapple_fired.emit()


func _simulate_harpoon(command: InputCommand) -> void:
	# The harpoon comes back if the pull ended or the sword was put away.
	if data.harpoon == AbilityData.Harpoon.PULLING and _motor.data.state != MovementMotor.StateId.GRAPPLE:
		data.harpoon_position = data.grapple_point
		data.harpoon = AbilityData.Harpoon.REELING
	elif (data.harpoon in [AbilityData.Harpoon.FLYING, AbilityData.Harpoon.STUCK]
			and not has_sword_moves()):
		data.harpoon = AbilityData.Harpoon.REELING

	match data.harpoon:
		AbilityData.Harpoon.FLYING:
			_fly_harpoon()
		AbilityData.Harpoon.REELING:
			var hand := _motor.eye_position()
			data.harpoon_position = data.harpoon_position.move_toward(
					hand, sword_tuning.harpoon_reel_speed * Ticks.DELTA)
			if data.harpoon_position.is_equal_approx(hand):
				data.harpoon = AbilityData.Harpoon.STOWED

	# A climb is finished first; the harpoon waits where it stuck.
	if data.harpoon == AbilityData.Harpoon.STUCK and _motor.data.state != MovementMotor.StateId.MANTLE:
		data.harpoon = AbilityData.Harpoon.PULLING
		_motor.change_state(MovementMotor.StateId.GRAPPLE, command)


func _fly_harpoon() -> void:
	data.harpoon_ticks += 1
	var step := minf(sword_tuning.harpoon_speed * Ticks.DELTA, sword_tuning.grapple_range - data.harpoon_distance)
	var hook := _find_hook(data.harpoon_position, data.harpoon_direction, step)
	if not hook.is_empty():
		data.grapple_point = hook.point
		data.grapple_enemy = hook.enemy
		data.harpoon_position = hook.point
		data.harpoon = AbilityData.Harpoon.STUCK
		# Only a hit costs the cooldown, and it counts from the shot.
		data.grapple_cooldown_ticks = maxi(
				1, Ticks.from_seconds(sword_tuning.grapple_cooldown) - data.harpoon_ticks)
		grapple_hit.emit()
		return
	data.harpoon_position += data.harpoon_direction * step
	data.harpoon_distance += step
	if data.harpoon_distance >= sword_tuning.grapple_range - 0.001:
		data.harpoon = AbilityData.Harpoon.REELING
		grapple_missed.emit()


static func _is_enemy(node: Node) -> bool:
	var health := HealthComponent.of(node)
	return health != null and health.is_alive()
