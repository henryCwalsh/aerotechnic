class_name SlideState
extends MovementState
## Low friction slide. Slopes speed it up or slow it down.


func enter(motor: MovementMotor, _command: InputCommand) -> void:
	var data := motor.data
	var tuning := motor.tuning
	motor.set_body_height(tuning.crouch_height)
	var boost := tuning.slide_boost
	var cap := tuning.slide_boost_speed_cap
	# Faster than running: out of a sprint, a dash or a good landing.
	var fast := data.velocity.length() > tuning.run_speed * motor.abilities.speed_boost() * 1.1
	motor.abilities.data.power_sliding = motor.abilities.mobility.power_slide and fast
	if motor.abilities.data.power_sliding:
		boost = motor.abilities.avatar_tuning.power_slide_boost
		cap = motor.abilities.avatar_tuning.power_slide_speed_cap
	if data.slide_boost_cooldown_ticks > 0:
		return
	var speed := data.velocity.length()
	var boosted := minf(speed + boost, cap * motor.abilities.speed_boost())
	if boosted > speed:
		data.velocity = data.velocity.normalized() * boosted
		data.slide_boost_cooldown_ticks = Ticks.from_seconds(tuning.slide_boost_cooldown)
		if motor.abilities.data.power_sliding:
			motor.abilities.power_slid.emit()


func tick(motor: MovementMotor, command: InputCommand) -> int:
	var hopping := motor.data.hop_window_ticks > 0  # A bunny hop has its own gain.
	if motor.try_jump():
		if motor.abilities.mobility.slide_jump and not hopping:
			_leap(motor)
		return AirState.fly(motor, command)
	var data := motor.data
	var tuning := motor.tuning

	var start_speed := data.velocity.length()
	var downhill := (Vector3.DOWN * tuning.gravity).slide(data.ground_normal)
	data.velocity += downhill * tuning.slide_slope_strength * Ticks.DELTA
	var friction := tuning.slide_friction
	if motor.abilities.data.power_sliding:
		friction *= motor.abilities.avatar_tuning.power_slide_friction
	var speed := maxf(0.0, data.velocity.length() - friction * Ticks.DELTA)
	speed = minf(speed, maxf(start_speed, tuning.slide_max_speed))

	var heading := _steer(MovementMotor.flatten(data.velocity).normalized(), command.wish_direction(), tuning)
	data.velocity = MovementMotor.follow_floor(heading * speed, data.ground_normal)
	motor.move_and_slide_along()
	if not motor.update_ground():
		data.coyote_ticks = Ticks.from_seconds(tuning.coyote_time) + 1
		return MovementMotor.StateId.AIR

	if not command.is_held(InputCommand.Action.CROUCH) or data.velocity.length() < tuning.slide_end_speed:
		return MovementMotor.StateId.GROUND
	return MovementMotor.StateId.SLIDE


## Throws a jump out of a slide forward and higher.
static func _leap(motor: MovementMotor) -> void:
	var data := motor.data
	var tuning := motor.abilities.avatar_tuning
	var flat := MovementMotor.flatten(data.velocity)
	var speed := maxf(flat.length(), minf(flat.length() + tuning.slide_jump_boost, tuning.slide_jump_speed_cap))
	flat = flat.normalized() * speed
	var rise := maxf(data.velocity.y, sqrt(2.0 * motor.tuning.gravity * tuning.slide_jump_height))
	data.velocity = Vector3(flat.x, rise, flat.z)
	motor.abilities.slide_jumped.emit()


static func _steer(heading: Vector3, wish: Vector3, tuning: MovementTuning) -> Vector3:
	# Holding back does not spin the slide around.
	if wish.is_zero_approx() or heading.is_zero_approx() or heading.dot(wish.normalized()) < -0.5:
		return heading
	var limit := deg_to_rad(tuning.slide_steer_degrees_per_second) * Ticks.DELTA
	var angle := heading.signed_angle_to(wish, Vector3.UP)
	return heading.rotated(Vector3.UP, clampf(angle, -limit, limit))
