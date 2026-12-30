class_name MantleState
extends MovementState
## Climbs onto a ledge along a checked path, then hands momentum back.


## The ledge a press of jump would climb now, or Vector3.INF. You only need to
## look at it. Pushing sideways picks one that is a bit to that side.
static func find(motor: MovementMotor, facing: Vector3, wish: Vector3) -> Vector3:
	var along := wish.dot(facing)
	if wish.length() >= 0.5 and along < -0.3 * wish.length():
		return Vector3.INF  # Backing away.
	if wish.length() >= 0.5 and along >= 0.5 * wish.length():
		return motor.find_ledge(wish.normalized())
	return motor.find_ledge(facing)


## In the air: climbs if jump was just pressed.
static func try_press(motor: MovementMotor, command: InputCommand) -> bool:
	return motor.data.climb_buffer_ticks > 0 and try_start(motor, command)


## On the ground a jump comes first, unless it would not get you up there or
## you are standing still in front of the ledge.
static func try_from_ground(motor: MovementMotor, command: InputCommand) -> bool:
	if motor.data.jump_buffer_ticks == 0:
		return false
	var target := find(motor, command.facing(), command.wish_direction())
	if target == Vector3.INF:
		return false
	var too_high := target.y - motor.body_position().y > motor.tuning.jump_height
	return (too_high or motor.data.velocity.length() < 3.0) and try_start(motor, command)


## Starts a climb if a ledge is within reach.
static func try_start(motor: MovementMotor, command: InputCommand) -> bool:
	var target := find(motor, command.facing(), command.wish_direction())
	if target == Vector3.INF:
		return false

	var data := motor.data
	var tuning := motor.tuning
	data.mantle_from = motor.body_position()
	data.mantle_to = target
	data.mantle_tick = 0
	data.jump_buffer_ticks = 0
	data.climb_buffer_ticks = 0
	data.grounded = false
	var path := target - data.mantle_from
	var direction := MovementMotor.flatten(path).normalized()
	var distance := absf(path.y) + MovementMotor.flatten(path).length()
	data.mantle_total_ticks = maxi(6, Ticks.from_seconds(distance / tuning.mantle_speed))
	var speed := MovementMotor.flatten(data.velocity).dot(direction)
	data.velocity = direction * maxf(speed, tuning.mantle_min_exit_speed)
	return true


func tick(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	data.mantle_tick += 1
	var progress := float(data.mantle_tick) / data.mantle_total_ticks
	# Up first, then over.
	var up := smoothstep(0.0, 0.7, progress)
	var over := clampf((progress - 0.5) / 0.5, 0.0, 1.0)
	var position := data.mantle_from.lerp(data.mantle_to, over)
	position.y = lerpf(data.mantle_from.y, data.mantle_to.y, up)
	motor.set_body_position(position)
	if data.mantle_tick < data.mantle_total_ticks:
		return MovementMotor.StateId.MANTLE

	if not motor.has_room(data.mantle_to, data.body_height):
		motor.set_body_height(motor.tuning.crouch_height)
	if not motor.update_ground():
		return MovementMotor.StateId.AIR
	if command.is_held(InputCommand.Action.CROUCH) and motor.can_slide():
		return MovementMotor.StateId.SLIDE
	return MovementMotor.StateId.GROUND
