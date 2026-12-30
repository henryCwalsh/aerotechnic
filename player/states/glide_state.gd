class_name GlideState
extends MovementState
## Falls slowly and turns height into speed, and speed back into a bit of
## height. Lasts while jump is held.

## Share of the energy of falling that becomes speed, and what climbing costs.
## Together they lose height, so nobody stays up forever.
const GAIN: float = 0.75
const COST: float = 1.05
const MOST_ACCELERATION: float = 25.0
## Speed above the limit fades this fast.
const DRAG: float = 2.0
## How fast the fall changes, and how steep a climb gets.
const VERTICAL_ACCELERATION: float = 70.0
const CLIMB_SHARE: float = 0.9
## Share of the dive speed that a dive falls with.
const DIVE_FALL: float = 0.8


func tick(motor: MovementMotor, command: InputCommand) -> int:
	if not command.is_held(InputCommand.Action.JUMP):
		motor.abilities.data.glide_armed = false
		return AirState.fly(motor, command)
	motor.update_crouch(command.is_held(InputCommand.Action.CROUCH))
	var wish := command.wish_direction()
	if wish.dot(command.facing()) > 0.5 and MantleState.try_start(motor, command):
		return MovementMotor.StateId.MANTLE
	if WallClimbState.try_start(motor, command):
		return MovementMotor.StateId.WALL_CLIMB
	if WallRunState.try_start(motor, wish):
		return MovementMotor.StateId.WALL_RUN

	_fly(motor, command)
	motor.move_and_slide_along()
	if not motor.update_ground():
		return MovementMotor.StateId.GLIDE
	if command.is_held(InputCommand.Action.CROUCH) and motor.can_slide():
		return MovementMotor.StateId.SLIDE
	return MovementMotor.StateId.GROUND


static func _fly(motor: MovementMotor, command: InputCommand) -> void:
	var tuning := motor.abilities.avatar_tuning
	var gravity := motor.tuning.gravity
	var data := motor.data
	var flat := MovementMotor.flatten(data.velocity)
	var speed := flat.length()
	var heading := command.facing()
	if speed > 0.5:
		var most := deg_to_rad(tuning.glide_turn_degrees_per_second) * Ticks.DELTA
		var angle := (flat / speed).signed_angle_to(heading, Vector3.UP)
		heading = (flat / speed).rotated(Vector3.UP, clampf(angle, -most, most))

	var down := maxf(0.0, -sin(command.pitch))
	var up := maxf(0.0, sin(command.pitch))
	var fall := lerpf(tuning.glide_fall_speed, maxf(tuning.glide_fall_speed, tuning.glide_dive_speed * DIVE_FALL), down)
	# Only speed above a slow glide lifts you, less and less as it runs out.
	var slow := tuning.glide_speed * 0.6
	var lift := up * CLIMB_SHARE * maxf(0.0, speed - slow)
	var wanted := lift - fall
	data.velocity.y = move_toward(data.velocity.y, wanted, VERTICAL_ACCELERATION * Ticks.DELTA)

	var rise := data.velocity.y
	var limit := lerpf(tuning.glide_speed, maxf(tuning.glide_speed, tuning.glide_dive_speed), down)
	if rise > 0.0:
		speed = maxf(slow, speed - COST * gravity * rise / maxf(speed, 1.0) * Ticks.DELTA)
	elif speed < limit:
		var gain := minf(GAIN * gravity * -rise / maxf(speed, 1.0), MOST_ACCELERATION)
		speed = minf(limit, speed + gain * Ticks.DELTA)
	if speed > limit:
		speed = maxf(limit, speed - DRAG * Ticks.DELTA)
	data.velocity = heading * speed + Vector3.UP * rise
