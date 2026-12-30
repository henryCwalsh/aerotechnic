class_name WallRunState
extends MovementState
## Runs along a wall for a short time. Jump pushes off.

## A floor closer than this means you are not really in the air.
const MIN_HEIGHT: float = 0.8
## Losing the wall sooner than this was only a clipped corner.
const SLIP_TICKS: int = 6


## Starts a wall run if a usable wall is beside the player.
static func try_start(motor: MovementMotor, wish: Vector3) -> bool:
	var abilities := motor.abilities
	if not abilities.can_wall_run() or wish.length() < 0.5:
		return false
	var data := motor.data
	var tuning := abilities.sword_tuning
	var flat := MovementMotor.flatten(data.velocity)
	if flat.length() < tuning.wall_run_min_speed or data.velocity.y > motor.tuning.jump_speed() * 0.9:
		return false
	var side := flat.normalized().cross(Vector3.UP)
	var normal := motor.find_wall(side * tuning.wall_run_reach)
	if normal == Vector3.ZERO:
		normal = motor.find_wall(-side * tuning.wall_run_reach)
	if normal == Vector3.ZERO or motor.is_floor_within(MIN_HEIGHT):
		return false
	var along := flat.slide(normal)
	if along.length() < tuning.wall_run_min_speed or wish.dot(along.normalized()) < 0.3:
		return false
	# The same wall again only counts from lower down, so it cannot be climbed.
	var feet := motor.body_position().y
	if normal.dot(abilities.data.wall_normal) > 0.9 and feet > abilities.data.wall_start_height - 0.5:
		return false

	abilities.data.wall_normal = normal
	abilities.data.wall_start_height = feet
	abilities.data.wall_ticks = Ticks.from_seconds(tuning.wall_run_time)
	var lift := clampf(data.velocity.y, tuning.wall_run_lift_min, tuning.wall_run_lift_max)
	data.velocity = along.normalized() * flat.length() + Vector3.UP * lift
	return true


func tick(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var ability := motor.abilities.data
	var tuning := motor.abilities.sword_tuning
	motor.update_crouch(false)
	ability.wall_ticks -= 1

	var normal := motor.find_wall(-ability.wall_normal * (tuning.wall_run_reach + 0.1))
	if normal == Vector3.ZERO or normal.dot(ability.wall_normal) < 0.7:
		if ability.wall_ticks >= Ticks.from_seconds(tuning.wall_run_time) - SLIP_TICKS:
			ability.wall_normal = Vector3.ZERO  # Does not count, so it can be grabbed again.
		return AirState.fly(motor, command)
	ability.wall_normal = normal
	if data.jump_buffer_ticks > 0:
		data.jump_buffer_ticks = 0
		data.climb_buffer_ticks = 0
		data.velocity = MovementMotor.flatten(data.velocity) + normal * tuning.wall_jump_push
		data.velocity.y = motor.tuning.jump_speed()
		return AirState.fly(motor, command)

	var along := MovementMotor.flatten(data.velocity).slide(normal)
	var direction := along.normalized()
	var letting_go := (command.is_held(InputCommand.Action.CROUCH)
			or command.wish_direction().dot(direction) < 0.1)
	if letting_go or ability.wall_ticks <= 0 or along.length() < tuning.wall_run_min_speed * 0.5:
		return AirState.fly(motor, command)

	var speed := move_toward(along.length(), maxf(along.length(), tuning.wall_run_speed * motor.abilities.speed_boost()),
			tuning.wall_run_acceleration * Ticks.DELTA)
	var rise := data.velocity.y - motor.tuning.gravity * tuning.wall_run_gravity * Ticks.DELTA
	# A light push keeps you against the wall.
	data.velocity = direction * speed + Vector3.UP * rise - normal * 2.0
	motor.move_and_slide_along()
	if motor.update_ground():
		return MovementMotor.StateId.GROUND
	return MovementMotor.StateId.WALL_RUN
