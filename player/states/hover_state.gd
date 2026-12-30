class_name HoverState
extends MovementState
## Short jetpack hover. Lasts while jump is held and fuel remains.


func tick(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var ability := motor.abilities.data
	var tuning := motor.abilities.gun_tuning
	data.jump_buffer_ticks = 0  # The press that started the hover is used up.
	if not command.is_held(InputCommand.Action.JUMP) or ability.fuel <= 0.0:
		return AirState.fly(motor, command)
	ability.fuel = maxf(0.0, ability.fuel - Ticks.DELTA)
	ability.fuel_delay_ticks = Ticks.from_seconds(tuning.fuel_refill_delay)
	motor.update_crouch(command.is_held(InputCommand.Action.CROUCH))

	var wish := command.wish_direction()
	# Jump is already held, so flying at a ledge is enough.
	if wish.dot(command.facing()) > 0.5 and MantleState.try_start(motor, command):
		return MovementMotor.StateId.MANTLE
	AirState.steer(motor, wish)
	data.velocity.y = move_toward(
			data.velocity.y, tuning.hover_rise_speed, tuning.hover_acceleration * Ticks.DELTA)
	motor.move_and_slide_along()
	if motor.update_ground():
		return MovementMotor.StateId.GROUND
	return MovementMotor.StateId.HOVER
