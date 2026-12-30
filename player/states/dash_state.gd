class_name DashState
extends MovementState
## A short burst in a straight line that eases out into running. Ignores
## gravity in the air, and goes through people.


func enter(motor: MovementMotor, command: InputCommand) -> void:
	var data := motor.abilities.data
	var tuning := motor.abilities.sword_tuning
	var wish := command.wish_direction()
	data.dash_direction = wish.normalized() if wish.length() > 0.1 else command.facing()
	data.dash_ticks = maxi(1, Ticks.from_seconds(tuning.dash_time))
	data.passing = true
	data.dash_exit_speed = maxf(tuning.dash_exit_speed, MovementMotor.flatten(motor.data.velocity).length())


func tick(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var ability := motor.abilities.data
	motor.update_crouch(command.is_held(InputCommand.Action.CROUCH))
	if data.grounded and data.jump_buffer_ticks > 0:
		_finish(motor)
		motor.try_jump()
		return AirState.fly(motor, command)

	data.velocity = ability.dash_direction * _speed(ability, motor.abilities.sword_tuning)
	if data.grounded:
		data.velocity = MovementMotor.follow_floor(data.velocity, data.ground_normal)
	var from := motor.body_position()
	motor.move_and_slide_along()
	motor.abilities.dash_moved(from)
	motor.update_ground()
	ability.dash_ticks -= 1
	if ability.dash_ticks > 0:
		return MovementMotor.StateId.DASH

	_finish(motor)
	if not data.grounded:
		return MovementMotor.StateId.AIR
	if command.is_held(InputCommand.Action.CROUCH) and motor.can_slide():
		return MovementMotor.StateId.SLIDE
	return MovementMotor.StateId.GROUND


## Full speed at once, so it answers right away, then a smooth slowdown.
static func _speed(ability: AbilityData, tuning: SwordMovementTuning) -> float:
	var total := maxi(1, Ticks.from_seconds(tuning.dash_time))
	var passed := 1.0 - (ability.dash_ticks - 0.5) / total
	var slowing := smoothstep(tuning.dash_ease_start, 1.0, passed)
	return lerpf(maxf(tuning.dash_speed, ability.dash_exit_speed), ability.dash_exit_speed, slowing)


## Slows to the exit speed, or less if a wall stopped the dash.
static func _finish(motor: MovementMotor) -> void:
	motor.data.velocity = motor.data.velocity.limit_length(motor.abilities.data.dash_exit_speed)
	if not motor.data.grounded:
		motor.data.velocity.y = minf(motor.data.velocity.y, 0.0)
