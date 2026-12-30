class_name MantleState
extends MovementState
## Climbs onto a ledge along a checked path, then hands momentum back.


## Starts a mantle if the player is pushing towards a ledge within reach.
static func try_start(motor: MovementMotor, command: InputCommand, wish: Vector3) -> bool:
	if wish.length() < 0.5:
		return false
	var direction := wish.normalized()
	if direction.dot(command.facing()) < 0.5:
		return false
	var target := motor.find_ledge(direction)
	if target == Vector3.INF:
		return false

	var data := motor.data
	var tuning := motor.tuning
	data.mantle_from = motor.body_position()
	data.mantle_to = target
	data.mantle_tick = 0
	var path := target - data.mantle_from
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
