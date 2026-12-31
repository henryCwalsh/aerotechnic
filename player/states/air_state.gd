class_name AirState
extends MovementState
## Jumping and falling.

## Pushing further back than this against the way you fly brakes.
const BRAKING: float = -0.5
## How far to the side a side key takes you after a ramp.
const DRIFT: float = 0.2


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

	if data.surf_normal != Vector3.ZERO:
		_surf(motor, command, wish)
	elif not _drift(motor, command) and not _strafe(motor, command, wish):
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
	var speed := flat.length()
	var run := motor.tuning.run_speed * data.speed_scale
	if speed > run and wish.length() > 0.1 and wish.normalized().dot(flat / speed) > BRAKING:
		flat = _turn(motor, flat, wish)
	else:
		flat = (flat + wish * motor.tuning.air_acceleration * Ticks.DELTA).limit_length(maxf(run, speed))
	data.velocity = Vector3(flat.x, data.velocity.y, flat.z)


## Turns a flat velocity and keeps its speed.
static func _turn(motor: MovementMotor, flat: Vector3, wish: Vector3) -> Vector3:
	var most := maxf(deg_to_rad(motor.tuning.air_turn_degrees_per_second), motor.tuning.air_acceleration / flat.length())
	most *= wish.length() * Ticks.DELTA
	return flat.rotated(Vector3.UP, clampf(flat.signed_angle_to(wish, Vector3.UP), -most, most))


## After a ramp, with only left or right held: you go where you look, and a
## little to that side. So you leave a ramp straight, and the mouse steers.
static func _drift(motor: MovementMotor, command: InputCommand) -> bool:
	var data := motor.data
	var flat := MovementMotor.flatten(data.velocity)
	if not data.surfed or absf(command.move.x) < 0.1 or absf(command.move.y) > 0.1 or flat.length() < motor.tuning.run_speed:
		return false
	var way := command.facing().rotated(Vector3.UP, -signf(command.move.x) * DRIFT)
	if way.dot(flat.normalized()) < BRAKING:
		return false
	flat = _turn(motor, flat, way * absf(command.move.x))
	data.velocity = Vector3(flat.x, data.velocity.y, flat.z)
	return true


## Turns you along a steep ramp onto the line you look along, while you hold
## into the ramp. Looking up the ramp climbs, looking away from it drops.
static func _surf(motor: MovementMotor, command: InputCommand, wish: Vector3) -> void:
	var data := motor.data
	var normal := data.surf_normal
	var out := MovementMotor.flatten(normal).normalized()
	var speed := data.velocity.length()
	if speed < 0.5 or wish.length() < 0.1:
		return
	# Forward does not count next to a side key.
	if absf(command.move.x) > 0.1:
		wish = Basis(Vector3.UP, command.yaw) * Vector3.RIGHT * command.move.x
	var into := -wish.dot(out)
	if into < -0.3:
		steer(motor, wish)  # Off the ramp.
	elif absf(command.move.x) <= 0.1 and wish.dot(data.velocity) < BRAKING * speed * wish.length():
		data.velocity = data.velocity.move_toward(Vector3.ZERO, motor.tuning.air_acceleration * wish.length() * Ticks.DELTA)
	elif into > 0.15:
		var line := command.facing().slide(normal).normalized()
		if line.dot(data.velocity) < 0.0 and MovementMotor.flatten(data.velocity).dot(command.facing()) < 0.0:
			line = -line  # Surfing backwards.
		var flow := data.velocity.slide(normal).normalized()
		var most := deg_to_rad(motor.tuning.surf_turn_degrees_per_second) * minf(1.0, into * 1.5) * Ticks.DELTA
		var angle := flow.signed_angle_to(line, normal)
		data.velocity = flow.rotated(normal, clampf(angle, -most, most)) * speed


## Only left or right held: pushes sideways without holding on to the old
## speed, so turning the same way keeps adding to it. False if it does not apply.
static func _strafe(motor: MovementMotor, command: InputCommand, wish: Vector3) -> bool:
	if not motor.abilities.mobility.air_strafe or absf(command.move.x) < 0.1 or absf(command.move.y) > 0.1:
		return false
	var data := motor.data
	var tuning := motor.abilities.avatar_tuning
	var flat := MovementMotor.flatten(data.velocity)
	# Too slow to build on: normal steering gets you going.
	if flat.length() < motor.tuning.run_speed * data.speed_scale * 0.9:
		return false
	var way := wish.normalized()
	var push := minf(tuning.air_strafe_width - flat.dot(way), tuning.air_strafe_acceleration * Ticks.DELTA)
	if push > 0.0:
		flat = (flat + way * push).limit_length(maxf(tuning.air_strafe_speed_cap, flat.length()))
	data.velocity = Vector3(flat.x, data.velocity.y, flat.z)
	return true


static func _apply_gravity(data: MoveData, tuning: MovementTuning) -> void:
	var gravity := tuning.gravity
	if data.on_curve and data.velocity.y > 0.0 and data.velocity.length() < tuning.fling_speed_cap:
		gravity *= tuning.fling_climb_gravity
	elif data.surf_normal != Vector3.ZERO and data.velocity.y > 0.0:
		var speed := data.velocity.length()
		var help := smoothstep(tuning.surf_climb_speeds.x, tuning.surf_climb_speeds.y, speed)
		help *= 1.0 - smoothstep(tuning.surf_climb_speeds.z - 4.0, tuning.surf_climb_speeds.z, speed)
		gravity *= lerpf(1.0, tuning.surf_climb_gravity, help)
	data.velocity.y = maxf(data.velocity.y - gravity * Ticks.DELTA * 0.5, -tuning.max_fall_speed)
