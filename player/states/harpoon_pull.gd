class_name HarpoonPull
## A harpoon pull that builds speed: every hook starts from the speed you
## already have, adds some, and lets go beside the target without slowing down.
## Used by GrappleState for classes that have it, on anything but enemies.
## Keeps no state of its own; see AbilityData.pull_speed and pull_goal.

## Room needed before and behind the target to fly past it.
const CLEAR_BEFORE: float = 5.0
const CLEAR_BEHIND: float = 3.0


static func enter(motor: MovementMotor) -> void:
	var ability := motor.abilities.data
	var tuning := motor.abilities.updraft_tuning
	var speed := motor.data.velocity.length()
	ability.pull_speed = maxf(speed, clampf(speed + tuning.speed_gain, tuning.pull_speed_min, tuning.pull_speed_max))
	ability.pull_goal = _way_past(motor, ability.grapple_point)


static func tick(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var ability := motor.abilities.data
	var tuning := motor.abilities.updraft_tuning
	var to_goal := ability.pull_goal - _middle(motor)
	ability.grapple_ticks -= 1
	# Flying past, it holds on until the target is cleared.
	var stop := tuning.let_go_distance
	if ability.pull_goal != ability.grapple_point:
		stop = maxf(0.3, data.velocity.length() * Ticks.DELTA)
	if (to_goal.length() <= stop or ability.grapple_ticks <= 0
			or ability.grapple_stuck_ticks >= GrappleState.STUCK_TICKS):
		GrappleState.release(motor)
		return AirState.fly(motor, command)

	var toward := to_goal.normalized()
	var along := move_toward(data.velocity.dot(toward), ability.pull_speed, tuning.pull_acceleration * Ticks.DELTA)
	var sideways := data.velocity.slide(toward).move_toward(Vector3.ZERO, tuning.pull_turning * Ticks.DELTA)
	data.velocity = (toward * along + sideways).limit_length(ability.pull_speed)
	var before := motor.body_position()
	motor.move_and_slide_along()
	var slow := before.distance_to(motor.body_position()) < 2.0 * Ticks.DELTA
	ability.grapple_stuck_ticks = ability.grapple_stuck_ticks + 1 if slow else 0
	return MovementMotor.StateId.GRAPPLE


## Keeps all the speed, but turns most of a climb into speed forward, so that
## letting go never launches you.
static func let_go(motor: MovementMotor) -> void:
	var velocity := motor.data.velocity
	var most := motor.abilities.updraft_tuning.let_go_rise
	if velocity.y <= most:
		return
	var flat := MovementMotor.flatten(velocity)
	var forward := minf(sqrt(velocity.length_squared() - most * most), flat.length() * 1.5)
	motor.data.velocity = flat.normalized() * forward + Vector3.UP * most


## Where to fly to: just over, beside or under the hook, if you fit through
## there. Otherwise straight at it.
static func _way_past(motor: MovementMotor, hook: Vector3) -> Vector3:
	var middle := _middle(motor)
	var side := MovementMotor.flatten(hook - middle).normalized().cross(Vector3.UP)
	for offset: Vector3 in [Vector3.UP * 1.7, side * 1.4, side * -1.4, Vector3.DOWN * 1.8, Vector3.UP * 2.6]:
		var goal := hook + offset
		var way := (goal - middle).normalized()
		var start := goal - way * minf(CLEAR_BEFORE, goal.distance_to(middle))
		if motor.is_way_free(start - Vector3.UP * motor.data.body_height * 0.5, way * (start.distance_to(goal) + CLEAR_BEHIND)):
			return goal
	return hook


static func _middle(motor: MovementMotor) -> Vector3:
	return motor.body_position() + Vector3.UP * motor.data.body_height * 0.5
