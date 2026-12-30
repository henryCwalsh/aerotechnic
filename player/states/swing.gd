class_name Swing
## A grapple that swings you like a pendulum instead of pulling you in. Used by
## GrappleState for classes that have it, on anything but enemies.
## Keeps no state of its own; see AbilityData.rope_length and grapple_ticks.

## The rope is taut and the feet are off the floor by then.
const START_TICKS: int = 15


static func enter(motor: MovementMotor) -> void:
	var ability := motor.abilities.data
	var tuning := motor.abilities.updraft_tuning
	ability.grapple_ticks = Ticks.from_seconds(tuning.swing_max_time)
	ability.rope_length = maxf(_middle(motor).distance_to(ability.grapple_point), tuning.shortest_rope)
	motor.data.velocity.y = maxf(motor.data.velocity.y, tuning.swing_lift)


static func tick(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var ability := motor.abilities.data
	var tuning := motor.abilities.updraft_tuning
	var passed := Ticks.from_seconds(tuning.swing_max_time) - ability.grapple_ticks
	ability.grapple_ticks -= 1

	var hook := ability.grapple_point
	var middle := _middle(motor)
	if ability.grapple_ticks <= 0 or (passed > START_TICKS and _is_over(motor, middle - hook)):
		return _let_go(motor, command)

	var most := maxf(tuning.swing_speed_cap, data.velocity.length())
	data.velocity += _push(motor, command, (middle - hook).normalized()) * Ticks.DELTA
	data.velocity.y -= motor.tuning.gravity * Ticks.DELTA
	data.velocity = data.velocity.limit_length(most)

	# Slack is taken up at once, or the rope would catch later with a jerk.
	ability.rope_length = minf(ability.rope_length, maxf((middle - hook).length(), tuning.shortest_rope))
	# It also shortens until the lowest point of the swing clears the floor.
	ability.rope_length = move_toward(ability.rope_length,
			minf(ability.rope_length, _wanted_length(motor, hook)), tuning.reel_speed * Ticks.DELTA)
	var stretched := middle + data.velocity * Ticks.DELTA - hook
	if stretched.length() > ability.rope_length:
		data.velocity = _along_rope(data.velocity, stretched, ability.rope_length, tuning.reel_speed).limit_length(most)
	if hook.y > middle.y:
		_clear_floor(motor)
	var speed := data.velocity.length()
	motor.move_and_slide_along()

	if motor.touched_wall != Vector3.ZERO:
		# The rope carries you up and over, unless something is in the way.
		var climbing := _middle(motor).y > middle.y + 0.01
		ability.grapple_stuck_ticks = 0 if climbing else ability.grapple_stuck_ticks + 1
		data.velocity.y = maxf(data.velocity.y, clampf(speed * 0.7, tuning.slowest_climb, tuning.reel_speed))
	if passed > START_TICKS and motor.update_ground():
		GrappleState.release(motor)
		return MovementMotor.StateId.GROUND
	return MovementMotor.StateId.GRAPPLE


## A taut rope turns speed away from the hook into speed around it, so nothing
## is lost, and pulls in what is too long.
static func _along_rope(velocity: Vector3, stretched: Vector3, length: float, reel_speed: float) -> Vector3:
	var out := stretched.normalized()
	var around := velocity.slide(out)
	if velocity.dot(out) > 0.0 and around.length() > 0.5:
		around = around.normalized() * velocity.length()
	var pull := minf((stretched.length() - length) / Ticks.DELTA + maxf(0.0, -velocity.dot(out)), reel_speed)
	return around - out * pull


## Far enough up the other side to fly on forward, level with the hook, or
## stuck under something.
static func _is_over(motor: MovementMotor, out: Vector3) -> bool:
	var velocity := motor.data.velocity
	if motor.abilities.data.grapple_stuck_ticks >= GrappleState.STUCK_TICKS:
		return true
	if velocity.y <= 0.0:
		return false
	var angle := out.angle_to(Vector3.DOWN)
	var leaving := velocity.dot(MovementMotor.flatten(out).normalized()) > velocity.length() * 0.3
	return out.y > 0.0 or (leaving and angle > deg_to_rad(motor.abilities.updraft_tuning.let_go_angle))


## A long rope would drag you over the floor. Levels out just above it instead,
## at full speed.
static func _clear_floor(motor: MovementMotor) -> void:
	var data := motor.data
	var gap := motor.floor_below(_middle(motor)) + motor.abilities.updraft_tuning.floor_gap - motor.body_position().y
	var lowest := minf(gap / Ticks.DELTA, 3.0)
	var flat := MovementMotor.flatten(data.velocity)
	if data.velocity.y >= lowest or flat.length() < 0.5:
		return
	var speed := data.velocity.length()
	data.velocity = flat.normalized() * sqrt(maxf(0.0, speed * speed - lowest * lowest)) + Vector3.UP * lowest


## Keys steer the swing. Without them it still gains speed the way it is going.
static func _push(motor: MovementMotor, command: InputCommand, out: Vector3) -> Vector3:
	var tuning := motor.abilities.updraft_tuning
	var wish := command.wish_direction()
	if wish != Vector3.ZERO:
		return wish.slide(out) * tuning.swing_push
	return MovementMotor.flatten(motor.data.velocity).limit_length(1.0).slide(out) * tuning.swing_push * 0.5


static func _wanted_length(motor: MovementMotor, hook: Vector3) -> float:
	var tuning := motor.abilities.updraft_tuning
	var floor_y := motor.floor_below(_middle(motor))
	if is_inf(floor_y):
		return INF
	return maxf(tuning.shortest_rope, hook.y - floor_y - tuning.floor_gap - motor.data.body_height * 0.5)


static func _let_go(motor: MovementMotor, command: InputCommand) -> int:
	GrappleState.release(motor)
	return AirState.fly(motor, command)


static func _middle(motor: MovementMotor) -> Vector3:
	return motor.body_position() + Vector3.UP * motor.data.body_height * 0.5
