class_name AbilityHolder
extends Node
## Decides when movement abilities may start, and keeps their cooldowns.
## The moves themselves are movement states in player/states.
## The signals are for effects and sound only.

signal dashed
signal grapple_fired
signal grapple_missed
signal blinked
signal blink_failed
signal satchel_thrown
signal satchel_stuck
signal satchel_exploded(center: Vector3, hurt: bool, killed: bool)
signal hopped
signal wall_kicked(normal: Vector3)

const SWORD_STATES: Array[int] = [
	MovementMotor.StateId.DASH, MovementMotor.StateId.WALL_RUN, MovementMotor.StateId.GRAPPLE]
const ENEMY_MASK: int = 2
## Too little fuel to be worth starting the jet, in seconds.
const MIN_HOVER_FUEL: float = 0.1
## A blink shorter than this does not happen, and costs nothing.
const MIN_BLINK_DISTANCE: float = 0.5

@export var sword_tuning: SwordMovementTuning
@export var gun_tuning: GunMovementTuning
@export var blast_tuning: BlastMovementTuning
## Which of the moves below this player has.
@export var mobility: MobilityClass

var data: AbilityData = AbilityData.new()

var _body: CharacterBody3D
var _motor: MovementMotor
var _weapons: WeaponHolder


func setup(owner_body: CharacterBody3D, owner_motor: MovementMotor, weapons: WeaponHolder) -> void:
	_body = owner_body
	_motor = owner_motor
	_weapons = weapons
	owner_motor.abilities = self
	reset()


func reset() -> void:
	data = AbilityData.new()
	data.fuel = gun_tuning.fuel_time
	data.satchel_charges = blast_tuning.satchel_charges


func set_tuning(sword: SwordMovementTuning, gun: GunMovementTuning) -> void:
	sword_tuning = sword
	gun_tuning = gun
	data.fuel = gun.fuel_time


## Runs before movement each tick.
func simulate(command: InputCommand) -> void:
	data.dash_cooldown_ticks = maxi(0, data.dash_cooldown_ticks - 1)
	data.grapple_cooldown_ticks = maxi(0, data.grapple_cooldown_ticks - 1)
	data.blink_cooldown_ticks = maxi(0, data.blink_cooldown_ticks - 1)
	data.wall_kick_cooldown_ticks = maxi(0, data.wall_kick_cooldown_ticks - 1)
	if _motor.data.grounded:
		data.wall_normal = Vector3.ZERO  # Touching the ground makes every wall fresh.
		data.boost_chain = 0
		data.push_lift_used = false
		_refill_fuel()
	_stop_moves_of_other_kit(command)
	_stop_moves_of_other_class(command)
	var pressed := command.buttons & ~_motor.data.previous_buttons
	if mobility.satchels:
		Satchel.simulate(self, command, (pressed & InputCommand.Action.SATCHEL) != 0)
	if _motor.data.state == MovementMotor.StateId.MANTLE:
		return
	if has_sword_moves():
		_simulate_sword(command, pressed)
	elif has_gun_moves():
		_simulate_gun(command, pressed)


func _simulate_sword(command: InputCommand, pressed: int) -> void:
	if pressed & InputCommand.Action.GRAPPLE and mobility.grapple:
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


func can_wall_run() -> bool:
	return mobility.wall_run and has_sword_moves()


func can_dash() -> bool:
	return data.dash_cooldown_ticks == 0 and not _weapons.data.blocking


## What the grapple would grab: {} for nothing, otherwise "point" and "enemy",
## where enemy is an instance id or 0 for a surface.
func find_grapple_target(yaw: float, pitch: float) -> Dictionary:
	var eye := _motor.eye_position()
	var direction := Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3.FORWARD
	var space := _body.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
			eye, eye + direction * sword_tuning.grapple_range, Hitscan.HIT_MASK, [_body.get_rid()])
	var hit := space.intersect_ray(ray)
	if not hit.is_empty() and _is_enemy(hit.collider as Node):
		return {"point": hit.position, "enemy": (hit.collider as Object).get_instance_id()}

	# A near miss still catches an enemy, as long as nothing is in the way.
	var free_distance := sword_tuning.grapple_range
	if not hit.is_empty():
		free_distance = eye.distance_to(hit.position as Vector3)
	var ball := SphereShape3D.new()
	ball.radius = sword_tuning.grapple_enemy_assist
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = ball
	sweep.transform = Transform3D(Basis.IDENTITY, eye)
	sweep.motion = direction * free_distance
	sweep.collision_mask = ENEMY_MASK
	sweep.exclude = [_body.get_rid()]
	var fractions := space.cast_motion(sweep)
	if fractions[1] < 1.0:
		sweep.transform.origin = eye + sweep.motion * fractions[1]
		sweep.motion = Vector3.ZERO
		sweep.margin = 0.05
		for overlap: Dictionary in space.intersect_shape(sweep, 4):
			var enemy := overlap.collider as Node3D
			var middle := enemy.global_position + Vector3.UP * 0.9
			var sight := PhysicsRayQueryParameters3D.create(eye, middle, MovementMotor.WORLD_MASK)
			if _is_enemy(enemy) and space.intersect_ray(sight).is_empty():
				return {"point": middle, "enemy": enemy.get_instance_id()}
	if hit.is_empty():
		return {}
	return {"point": hit.position, "enemy": 0}


func _simulate_gun(command: InputCommand, pressed: int) -> void:
	if pressed & InputCommand.Action.DASH and mobility.blink and data.blink_cooldown_ticks == 0:
		_blink(command)
	elif pressed & InputCommand.Action.JUMP and _can_hover():
		_motor.change_state(MovementMotor.StateId.HOVER, command)


func _can_hover() -> bool:
	var move := _motor.data
	if not mobility.hover:
		return false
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


func body() -> CharacterBody3D:
	return _body


func motor() -> MovementMotor:
	return _motor


## Throws the player up and away from a blast. steer picks the way when the
## blast is right underneath; without it that goes straight up.
func launch(center: Vector3, tuning: BlastMovementTuning, steer: Vector3) -> void:
	var move := _motor.data
	if move.state == MovementMotor.StateId.MANTLE:
		return  # Halfway up a ledge there may be no room to be thrown.
	var away := MovementMotor.flatten(_motor.body_position() - center)
	if away.length() < 0.1:
		away = steer
	var flat := MovementMotor.flatten(move.velocity)
	var limit := maxf(tuning.speed_cap(), flat.length())
	flat = (flat + away.normalized() * tuning.launch_away).limit_length(limit)
	# Falling never weakens a launch.
	var rise := maxf(move.velocity.y, 0.0) * tuning.launch_rise_carry + tuning.launch_up
	move.velocity = Vector3(flat.x, rise, flat.z)
	move.grounded = false
	move.coyote_ticks = 0
	move.state = MovementMotor.StateId.AIR


## Runs right after movement each tick, with the state it wants next and the
## velocity from before it. Returns the state to really use.
func react(next: int, before: Vector3, command: InputCommand) -> int:
	if _motor.data.state == MovementMotor.StateId.MANTLE:
		data.hops_left = 0  # Climbing up is not a landing.
	elif data.hops_left > 0 and next in [MovementMotor.StateId.GROUND, MovementMotor.StateId.SLIDE]:
		if command.is_held(InputCommand.Action.JUMP):
			_hop(before)
			return MovementMotor.StateId.AIR
		data.hops_left = 0
	elif mobility.wall_kick and next == MovementMotor.StateId.AIR:
		_try_wall_kick(before)
		_fade_burst()
	return next


func _hop(before: Vector3) -> void:
	data.hops_left -= 1
	var move := _motor.data
	var flat := MovementMotor.flatten(move.velocity)
	var arriving := MovementMotor.flatten(before)
	var speed := maxf(flat.length(), arriving.length())
	if flat.length() < 0.5:
		flat = arriving
	speed = blast_tuning.boosted(speed, blast_tuning.hop_speed_multiplier, data.boost_chain)
	data.boost_chain += 1
	data.push_lift_used = false
	move.velocity = flat.normalized() * speed + Vector3.UP * _motor.tuning.jump_speed()
	move.grounded = false
	move.jump_buffer_ticks = 0
	hopped.emit()


func _try_wall_kick(before: Vector3) -> void:
	if _motor.touched_wall == Vector3.ZERO or data.wall_kick_cooldown_ticks > 0:
		return
	if MovementMotor.flatten(before).length() < blast_tuning.kick_min_travel_speed:
		return
	var normal := _motor.find_wall(-_motor.touched_wall * 0.2)
	var impact := -before.dot(normal)
	if normal == Vector3.ZERO or impact < blast_tuning.kick_min_impact:
		return
	var along := MovementMotor.flatten(before).slide(normal)
	var arriving := MovementMotor.flatten(before).length()
	var leaving := along + normal * maxf(impact, blast_tuning.kick_min_speed)
	# The push off the wall changes where you go; only the boost adds speed.
	var speed := maxf(blast_tuning.boosted(arriving, blast_tuning.kick_speed_multiplier, data.boost_chain),
			minf(leaving.length(), blast_tuning.kick_min_speed))
	data.boost_chain += 1
	var move := _motor.data
	move.velocity = leaving.normalized() * speed + Vector3.UP * maxf(move.velocity.y, blast_tuning.kick_up)
	data.wall_kick_cooldown_ticks = Ticks.from_seconds(blast_tuning.kick_cooldown)
	wall_kicked.emit(normal)


## Burst speed is a spike: it drains back to a comfortable speed in the air.
func _fade_burst() -> void:
	if blast_tuning.speed_feel != BlastMovementTuning.SpeedFeel.BURST:
		return
	var move := _motor.data
	var flat := MovementMotor.flatten(move.velocity)
	if flat.length() <= blast_tuning.comfortable_speed:
		return
	var speed := move_toward(flat.length(), blast_tuning.comfortable_speed, blast_tuning.burst_fade * Ticks.DELTA)
	flat = flat.normalized() * speed
	move.velocity = Vector3(flat.x, move.velocity.y, flat.z)


## Only matters when the class changes in the middle of a move.
func _stop_moves_of_other_class(command: InputCommand) -> void:
	var state := _motor.data.state
	if ((state == MovementMotor.StateId.WALL_RUN and not mobility.wall_run)
			or (state == MovementMotor.StateId.GRAPPLE and not mobility.grapple)
			or (state == MovementMotor.StateId.HOVER and not mobility.hover)):
		_motor.change_state(MovementMotor.StateId.AIR, command)


func _press_grapple(command: InputCommand) -> void:
	if _motor.data.state == MovementMotor.StateId.GRAPPLE:
		GrappleState.release(_motor)
		_motor.change_state(MovementMotor.StateId.AIR, command)
		return
	if data.grapple_cooldown_ticks > 0:
		return
	var target := find_grapple_target(command.yaw, command.pitch)
	if target.is_empty():
		grapple_missed.emit()
		return
	data.grapple_point = target.point
	data.grapple_enemy = target.enemy
	data.grapple_cooldown_ticks = Ticks.from_seconds(sword_tuning.grapple_cooldown)
	_motor.change_state(MovementMotor.StateId.GRAPPLE, command)
	grapple_fired.emit()


static func _is_enemy(node: Node) -> bool:
	var health := HealthComponent.of(node)
	return health != null and health.is_alive()
