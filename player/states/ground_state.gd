class_name GroundState
extends MovementState
## Running, standing and crouching.


func tick(motor: MovementMotor, command: InputCommand) -> int:
	if MantleState.try_from_ground(motor, command):
		return MovementMotor.StateId.MANTLE
	if motor.try_jump():
		return AirState.fly(motor, command)
	var data := motor.data
	var tuning := motor.tuning
	motor.update_crouch(command.is_held(InputCommand.Action.CROUCH))

	var max_speed := tuning.crouch_speed if motor.is_crouched() else tuning.run_speed
	max_speed *= data.speed_scale
	var flat := _accelerate(motor.flat_velocity(), command.wish_direction(), max_speed, tuning)
	if motor.was_pressed(InputCommand.Action.CROUCH) and motor.can_slide():
		return MovementMotor.StateId.SLIDE

	data.velocity = MovementMotor.follow_floor(flat, data.ground_normal)
	motor.move_and_slide_along()
	if not motor.update_ground():
		data.coyote_ticks = Ticks.from_seconds(tuning.coyote_time) + 1
		return MovementMotor.StateId.AIR
	return MovementMotor.StateId.GROUND


static func _accelerate(flat: Vector3, wish: Vector3, max_speed: float, tuning: MovementTuning) -> Vector3:
	if wish.is_zero_approx():
		return flat.move_toward(Vector3.ZERO, tuning.ground_deceleration * Ticks.DELTA)
	var target_speed := max_speed
	if flat.length() > max_speed:
		# Extra speed fades instead of being cut off, so momentum carries over.
		target_speed = maxf(max_speed, flat.length() - tuning.overspeed_deceleration * Ticks.DELTA)
	return flat.move_toward(wish * target_speed, tuning.ground_acceleration * Ticks.DELTA)
