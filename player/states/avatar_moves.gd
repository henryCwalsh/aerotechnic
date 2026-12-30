class_name AvatarMoves
## Starts the moves that only classes with free moves have. Keeps no state of its own.

## The ground must be further below than this to pound it.
const POUND_CLEARANCE: float = 1.0
## Gliding starts when falling at least this fast, and this far above the floor.
const GLIDE_FALL: float = 1.0
const GLIDE_CLEARANCE: float = 2.0


static func simulate(holder: AbilityHolder, command: InputCommand, pressed: int) -> void:
	var data := holder.data
	var motor := holder.motor()
	var move := motor.data
	var jump_pressed := (pressed & InputCommand.Action.JUMP) != 0
	if move.state in [MovementMotor.StateId.WALL_RUN, MovementMotor.StateId.WALL_CLIMB, MovementMotor.StateId.GRAPPLE]:
		data.air_jumps_used = 0
	if move.grounded or not command.is_held(InputCommand.Action.JUMP):
		data.glide_armed = false
	elif jump_pressed and move.coyote_ticks <= 1:
		data.glide_armed = true

	if move.grounded:
		if data.pound_window_ticks > 0 and (jump_pressed or move.jump_buffer_ticks > 0):
			_bounce(holder)
		return
	if pressed & InputCommand.Action.POUND and _can_pound(holder):
		if move.state == MovementMotor.StateId.GRAPPLE:
			GrappleState.release(motor)
		motor.change_state(MovementMotor.StateId.POUND, command)
		return
	if move.state != MovementMotor.StateId.AIR:
		return
	if jump_pressed:
		if _can_air_jump(holder, command):
			_air_jump(holder, command)
		elif holder._can_hover(command):
			motor.change_state(MovementMotor.StateId.HOVER, command)
	elif (data.glide_armed and holder.mobility.glide and move.velocity.y < -GLIDE_FALL
			and not motor.is_floor_within(GLIDE_CLEARANCE)):
		motor.change_state(MovementMotor.StateId.GLIDE, command)


static func _can_pound(holder: AbilityHolder) -> bool:
	return (holder.mobility.ground_pound and holder.data.pound_cooldown_ticks == 0
			and holder.motor().data.state not in [MovementMotor.StateId.POUND, MovementMotor.StateId.MANTLE]
			and not holder.motor().is_floor_within(POUND_CLEARANCE))


## The same press can also climb a ledge or a wall, or be an early jump for the
## landing. Those come first.
static func _can_air_jump(holder: AbilityHolder, command: InputCommand) -> bool:
	var motor := holder.motor()
	if not holder.mobility.air_jump or motor.data.coyote_ticks > 1:
		return false
	if holder.data.air_jumps_used >= holder.avatar_tuning.air_jump_count or holder.is_about_to_land():
		return false
	if MantleState.find(motor, command.facing(), command.wish_direction()) != Vector3.INF:
		return false
	return WallClimbState.find(motor, command) == Vector3.ZERO


static func _air_jump(holder: AbilityHolder, command: InputCommand) -> void:
	var motor := holder.motor()
	var tuning := holder.avatar_tuning
	var velocity := motor.data.velocity
	var flat := MovementMotor.flatten(velocity)
	var wish := command.wish_direction()
	if wish.length() > 0.1:
		# Never slower, and from standing still at least a step in that direction.
		var speed := maxf(flat.length(), motor.tuning.run_speed * 0.5 * wish.length())
		var heading := flat.normalized() if flat.length() > 0.5 else wish.normalized()
		flat = heading.rotated(Vector3.UP, heading.signed_angle_to(wish, Vector3.UP) * tuning.air_jump_turn) * speed
	var up := maxf(velocity.y, sqrt(2.0 * motor.tuning.gravity * tuning.air_jump_height))
	motor.data.velocity = flat + Vector3.UP * up
	holder.data.air_jumps_used += 1
	holder.air_jumped.emit()


## A jump right after a ground pound gives back part of the fall.
static func _bounce(holder: AbilityHolder) -> void:
	var motor := holder.motor()
	var tuning := holder.avatar_tuning
	var height := minf(motor.tuning.jump_height + holder.data.pound_fallen * tuning.pound_bounce,
			maxf(tuning.pound_bounce_most, motor.tuning.jump_height))
	var move := motor.data
	move.velocity = MovementMotor.flatten(move.velocity) + Vector3.UP * sqrt(2.0 * motor.tuning.gravity * height)
	move.grounded = false
	move.state = MovementMotor.StateId.AIR
	move.coyote_ticks = 0
	move.jump_buffer_ticks = 0
	move.climb_buffer_ticks = 0
	move.hop_window_ticks = 0
	holder.data.pound_window_ticks = 0
	holder.pound_bounced.emit()
