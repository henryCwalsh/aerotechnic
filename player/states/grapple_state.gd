class_name GrappleState
extends MovementState
## Pulls the player to a surface or an enemy. Jump or grapple again lets go.
## Some classes swing from surfaces instead, see Swing.

const STUCK_TICKS: int = 8


func enter(motor: MovementMotor, _command: InputCommand) -> void:
	motor.data.grounded = false
	motor.data.jump_buffer_ticks = 0  # A jump made while the harpoon flew must not let go.
	motor.abilities.data.grapple_ticks = Ticks.from_seconds(motor.abilities.sword_tuning.grapple_max_time)
	motor.abilities.data.grapple_stuck_ticks = 0
	if _swings(motor):
		Swing.enter(motor)


func tick(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var ability := motor.abilities.data
	var tuning := motor.abilities.sword_tuning
	motor.update_crouch(false)

	if ability.grapple_enemy != 0 and not _follow_enemy(ability):
		release(motor)
		return AirState.fly(motor, command)
	if data.jump_buffer_ticks > 0:
		data.jump_buffer_ticks = 0
		release(motor)
		data.velocity.y = maxf(data.velocity.y, motor.tuning.jump_speed())
		return AirState.fly(motor, command)

	if _swings(motor):
		return Swing.tick(motor, command)

	var middle := motor.body_position() + Vector3.UP * data.body_height * 0.5
	var to_point := ability.grapple_point - middle
	var stop := tuning.grapple_enemy_stop_distance if ability.grapple_enemy != 0 else tuning.grapple_stop_distance
	ability.grapple_ticks -= 1
	if to_point.length() <= stop or ability.grapple_ticks <= 0 or ability.grapple_stuck_ticks >= STUCK_TICKS:
		release(motor)
		return AirState.fly(motor, command)

	data.velocity = data.velocity.move_toward(
			to_point.normalized() * tuning.grapple_speed, tuning.grapple_acceleration * Ticks.DELTA)
	# Never overshoot the point within one tick.
	data.velocity = data.velocity.limit_length(maxf(1.0, to_point.length() / Ticks.DELTA))
	var before := motor.body_position()
	motor.move_and_slide_along()
	var slow := before.distance_to(motor.body_position()) < 2.0 * Ticks.DELTA
	ability.grapple_stuck_ticks = ability.grapple_stuck_ticks + 1 if slow else 0
	return MovementMotor.StateId.GRAPPLE


## Ends the pull but keeps some of its speed.
static func release(motor: MovementMotor) -> void:
	var tuning := motor.abilities.sword_tuning
	var limit := tuning.grapple_exit_speed
	if motor.abilities.data.grapple_enemy != 0:
		limit = tuning.grapple_enemy_exit_speed
	if _swings(motor):
		var swing := motor.abilities.updraft_tuning
		limit = maxf(swing.swing_speed_cap, motor.data.velocity.length())
		motor.data.velocity.x *= swing.let_go_boost
		motor.data.velocity.z *= swing.let_go_boost
	motor.data.velocity = motor.data.velocity.limit_length(limit)
	motor.abilities.data.grapple_enemy = 0
	if motor.abilities.mobility.swing:
		motor.abilities.data.hops_left = motor.abilities.updraft_tuning.grapple_hops


static func _swings(motor: MovementMotor) -> bool:
	return motor.abilities.mobility.swing and motor.abilities.data.grapple_enemy == 0


## Keeps the hook on a moving enemy. False once it is gone or dead.
static func _follow_enemy(ability: AbilityData) -> bool:
	var enemy := instance_from_id(ability.grapple_enemy) as Node3D
	var health := HealthComponent.of(enemy)
	if health == null or not health.is_alive():
		return false
	ability.grapple_point = enemy.global_position + Vector3.UP * 0.9
	return true
