class_name DashState
extends MovementState
## A short burst in a straight line. Ignores gravity in the air.


func enter(motor: MovementMotor, command: InputCommand) -> void:
	var data := motor.abilities.data
	var tuning := motor.abilities.sword_tuning
	var wish := command.wish_direction()
	data.dash_direction = wish.normalized() if wish.length() > 0.1 else command.facing()
	data.dash_ticks = maxi(1, Ticks.from_seconds(tuning.dash_time))
	data.dash_exit_speed = maxf(tuning.dash_exit_speed, MovementMotor.flatten(motor.data.velocity).length())


func tick(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var ability := motor.abilities.data
	motor.update_crouch(command.is_held(InputCommand.Action.CROUCH))
	if data.grounded and data.jump_buffer_ticks > 0:
		_finish(motor)
		motor.try_jump()
		return AirState.fly(motor, command)

	data.velocity = ability.dash_direction * motor.abilities.sword_tuning.dash_speed
	if data.grounded:
		data.velocity = MovementMotor.follow_floor(data.velocity, data.ground_normal)
	motor.move_and_slide_along()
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


## Slows to the exit speed, or less if a wall stopped the dash.
static func _finish(motor: MovementMotor) -> void:
	motor.data.velocity = motor.data.velocity.limit_length(motor.abilities.data.dash_exit_speed)
	if not motor.data.grounded:
		motor.data.velocity.y = minf(motor.data.velocity.y, 0.0)
