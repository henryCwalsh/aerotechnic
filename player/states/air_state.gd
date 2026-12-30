class_name AirState
extends MovementState
## Jumping and falling.


func tick(motor: MovementMotor, command: InputCommand) -> int:
	motor.try_jump()  # Coyote jump.
	return fly(motor, command)


## One tick of flight. Also used by other states on the tick they jump.
static func fly(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var tuning := motor.tuning
	motor.update_crouch(command.is_held(InputCommand.Action.CROUCH))

	var wish := command.wish_direction()
	if MantleState.try_press(motor, command):
		return MovementMotor.StateId.MANTLE
	if WallClimbState.try_start(motor, command):
		return MovementMotor.StateId.WALL_CLIMB
	if WallRunState.try_start(motor, wish):
		return MovementMotor.StateId.WALL_RUN

	steer(motor, wish)

	# Half the gravity before moving and half after gives the exact jump height.
	_apply_gravity(data, tuning)
	motor.move_and_slide_along()
	_apply_gravity(data, tuning)

	if not motor.update_ground():
		return MovementMotor.StateId.AIR
	data.coyote_ticks = 0
	if command.is_held(InputCommand.Action.CROUCH) and motor.can_slide():
		return MovementMotor.StateId.SLIDE
	return MovementMotor.StateId.GROUND


## Turns and speeds up in the air, without adding speed beyond what you had.
static func steer(motor: MovementMotor, wish: Vector3) -> void:
	var data := motor.data
	var flat := MovementMotor.flatten(data.velocity)
	var speed_limit := maxf(motor.tuning.run_speed * data.speed_scale, flat.length())
	flat = (flat + wish * motor.tuning.air_acceleration * Ticks.DELTA).limit_length(speed_limit)
	data.velocity = Vector3(flat.x, data.velocity.y, flat.z)


static func _apply_gravity(data: MoveData, tuning: MovementTuning) -> void:
	data.velocity.y = maxf(data.velocity.y - tuning.gravity * Ticks.DELTA * 0.5, -tuning.max_fall_speed)
