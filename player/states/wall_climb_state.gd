class_name WallClimbState
extends MovementState
## Runs straight up a wall for a short time, and onto a ledge if there is one.
## Works once until you touch the ground. Holding jump keeps you on.

const REACH: float = 0.3
## How squarely you must push into the wall to start. Flatter is a wall run.
const HEAD_ON: float = 0.75
## Stored as where the wall was touched, so that it can still be run along after.
const FRESH_WALL: float = 10000.0
const ACCELERATION: float = 50.0


## Whether these keys would climb a wall that faces this way.
static func is_wanted(motor: MovementMotor, command: InputCommand, normal: Vector3) -> bool:
	return (motor.abilities.mobility.wall_climb and not motor.abilities.data.climb_used
			and command.is_held(InputCommand.Action.JUMP) and not command.is_held(InputCommand.Action.CROUCH)
			and command.wish_direction().dot(-normal) > HEAD_ON)


## The wall that could be climbed now, or zero.
static func find(motor: MovementMotor, command: InputCommand) -> Vector3:
	var wish := command.wish_direction()
	if wish.length() < 0.5 or not is_wanted(motor, command, -wish.normalized()):
		return Vector3.ZERO
	# Straight at the wall, or a slanted approach would only brush its corner.
	var normal := motor.find_wall(wish.normalized() * REACH)
	return normal if normal != Vector3.ZERO and is_wanted(motor, command, normal) else Vector3.ZERO


static func try_start(motor: MovementMotor, command: InputCommand) -> bool:
	var tuning := motor.abilities.avatar_tuning
	if motor.data.velocity.y > tuning.wall_climb_speed:
		return false  # Already rising faster.
	var normal := find(motor, command)
	if normal == Vector3.ZERO:
		return false
	var ability := motor.abilities.data
	ability.climb_used = true
	ability.climb_ticks = Ticks.from_seconds(tuning.wall_climb_time)
	ability.wall_normal = normal
	ability.wall_start_height = FRESH_WALL
	motor.data.velocity = Vector3.UP * maxf(motor.data.velocity.y, tuning.wall_climb_speed * 0.6)
	motor.data.jump_buffer_ticks = 0
	return true


func tick(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var ability := motor.abilities.data
	var tuning := motor.abilities.avatar_tuning
	motor.update_crouch(false)
	ability.climb_ticks -= 1
	if motor.was_pressed(InputCommand.Action.JUMP):
		data.jump_buffer_ticks = 0
		data.climb_buffer_ticks = 0
		data.velocity = ability.wall_normal * tuning.wall_climb_jump_push + Vector3.UP * maxf(data.velocity.y, motor.tuning.jump_speed())
		return AirState.fly(motor, command)
	var pushing := command.wish_direction().dot(-ability.wall_normal) > 0.3
	if not command.is_held(InputCommand.Action.JUMP) or command.is_held(InputCommand.Action.CROUCH) or not pushing:
		return AirState.fly(motor, command)
	if MantleState.try_start(motor, command):
		return MovementMotor.StateId.MANTLE
	var normal := motor.find_wall(-ability.wall_normal * (REACH + 0.1))
	if ability.climb_ticks <= 0 or normal == Vector3.ZERO or normal.dot(ability.wall_normal) < 0.7:
		return AirState.fly(motor, command)
	ability.wall_normal = normal

	var rise := move_toward(data.velocity.y, tuning.wall_climb_speed, ACCELERATION * Ticks.DELTA)
	# A light push keeps you against the wall.
	data.velocity = Vector3.UP * rise - normal * 2.0
	var before := motor.body_position().y
	motor.move_and_slide_along()
	if motor.body_position().y - before < 0.5 * Ticks.DELTA:
		return MovementMotor.StateId.AIR  # Under a ceiling.
	return MovementMotor.StateId.WALL_CLIMB
