class_name GroundState
extends MovementState
## Running, standing and crouching.


func tick(motor: MovementMotor, command: InputCommand) -> int:
	if MantleState.try_from_ground(motor, command):
		return MovementMotor.StateId.MANTLE
	if motor.try_jump():
		_use_charge(motor)
		return AirState.fly(motor, command)
	var data := motor.data
	var tuning := motor.tuning
	motor.update_crouch(command.is_held(InputCommand.Action.CROUCH))

	_charge(motor, command)

	var max_speed := tuning.crouch_speed if motor.is_crouched() else motor.abilities.run_speed(command)
	max_speed *= data.speed_scale
	var flat := _accelerate(motor.flat_velocity(), command.wish_direction(), max_speed, tuning, data.on_curve)
	if motor.was_pressed(InputCommand.Action.CROUCH) and motor.can_slide():
		return MovementMotor.StateId.SLIDE

	data.velocity = MovementMotor.follow_floor(flat, data.ground_normal)
	motor.move_and_slide_along()
	if not motor.update_ground():
		data.coyote_ticks = Ticks.from_seconds(tuning.coyote_time) + 1
		return MovementMotor.StateId.AIR
	return MovementMotor.StateId.GROUND


## Crouching without running charges a high jump.
static func _charge(motor: MovementMotor, command: InputCommand) -> void:
	var slow := motor.data.velocity.length() <= minf(motor.tuning.crouch_speed, motor.tuning.run_speed) + 0.5
	if motor.abilities.mobility.charge_jump and slow and command.is_held(InputCommand.Action.CROUCH):
		motor.abilities.data.charge_ticks += 1
	else:
		motor.abilities.data.charge_ticks = 0


static func _use_charge(motor: MovementMotor) -> void:
	var ability := motor.abilities.data
	var tuning := motor.abilities.avatar_tuning
	if ability.charge_ticks == 0 or not motor.abilities.mobility.charge_jump:
		return
	var share := minf(1.0, float(ability.charge_ticks) / maxi(1, Ticks.from_seconds(tuning.charge_jump_time)))
	ability.charge_ticks = 0
	var height := lerpf(motor.tuning.jump_height, tuning.charge_jump_height, share)
	motor.data.velocity.y = maxf(motor.data.velocity.y, sqrt(2.0 * motor.tuning.gravity * height))
	if share >= 0.9:
		motor.abilities.charge_jumped.emit()


static func _accelerate(flat: Vector3, wish: Vector3, max_speed: float, tuning: MovementTuning, keep_speed: bool) -> Vector3:
	if wish.is_zero_approx():
		return flat.move_toward(Vector3.ZERO, tuning.ground_deceleration * Ticks.DELTA)
	var target_speed := max_speed
	if flat.length() > max_speed:
		# Extra speed fades instead of being cut off, so momentum carries over.
		var fade := 0.0 if keep_speed else tuning.overspeed_deceleration * Ticks.DELTA
		target_speed = maxf(max_speed, flat.length() - fade)
	return flat.move_toward(wish * target_speed, tuning.ground_acceleration * Ticks.DELTA)
