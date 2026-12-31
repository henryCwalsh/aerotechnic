class_name PoundState
extends MovementState
## Hangs for a moment, then slams straight down. The landing hurts and throws
## everyone near it. The further the fall, the stronger.

## Share of the damage, size and throw that even the shortest fall has.
const LEAST_POWER: float = 0.35
## Share of the damage left at the edge.
const EDGE_DAMAGE: float = 0.4


func enter(motor: MovementMotor, _command: InputCommand) -> void:
	var data := motor.abilities.data
	data.pound_ticks = 1
	data.pound_start_height = motor.body_position().y
	data.pound_cooldown_ticks = Ticks.from_seconds(motor.abilities.avatar_tuning.pound_cooldown)
	data.pound_window_ticks = 0
	data.hops_left = 0
	motor.data.velocity = Vector3.ZERO
	motor.data.coyote_ticks = 0
	motor.abilities.pound_started.emit()


func tick(motor: MovementMotor, command: InputCommand) -> int:
	var ability := motor.abilities.data
	var tuning := motor.abilities.avatar_tuning
	motor.update_crouch(command.is_held(InputCommand.Action.CROUCH))
	if ability.pound_ticks <= Ticks.from_seconds(tuning.pound_windup):
		ability.pound_ticks += 1
		motor.data.velocity = Vector3.ZERO
		return MovementMotor.StateId.POUND

	motor.data.velocity = Vector3.DOWN * tuning.pound_speed
	var before := motor.body_position()
	motor.move_and_slide_along()
	# Wedged between steep slopes there is no floor, but that is the end of it too.
	var wedged := before.distance_to(motor.body_position()) < 0.01
	if not motor.update_ground() and not wedged:
		return MovementMotor.StateId.POUND
	return _land(motor, command)


static func _land(motor: MovementMotor, command: InputCommand) -> int:
	var data := motor.data
	var ability := motor.abilities.data
	var tuning := motor.abilities.avatar_tuning
	ability.pound_fallen = maxf(0.0, ability.pound_start_height - motor.body_position().y)
	ability.pound_ticks = 0
	ability.pound_cooldown_ticks = Ticks.from_seconds(tuning.pound_cooldown)
	ability.pound_window_ticks = Ticks.from_seconds(tuning.pound_window) + 1
	data.velocity = Vector3.ZERO
	var share := clampf(ability.pound_fallen / tuning.pound_full_height, 0.0, 1.0)
	_blast(motor, lerpf(LEAST_POWER, 1.0, share))
	if not data.grounded:
		return MovementMotor.StateId.AIR
	if command.is_held(InputCommand.Action.CROUCH):
		var wish := command.wish_direction()
		var way := wish.normalized() if wish.length() > 0.1 else command.facing()
		var speed := lerpf(motor.tuning.run_speed, maxf(tuning.pound_slide_speed, motor.tuning.run_speed), share)
		data.velocity = MovementMotor.follow_floor(way * speed, data.ground_normal)
		if motor.can_slide():
			return MovementMotor.StateId.SLIDE
	return MovementMotor.StateId.GROUND


static func _blast(motor: MovementMotor, power: float) -> void:
	var holder := motor.abilities
	var tuning := holder.avatar_tuning
	var center := motor.body_position() + Vector3.UP * 0.3
	var radius := tuning.pound_radius * lerpf(0.5, 1.0, power)
	var space := holder.body().get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.collision_mask = Satchel.TARGET_MASK
	query.exclude = [holder.body().get_rid()]
	var hurt := false
	var killed := false
	for overlap: Dictionary in space.intersect_shape(query, 16):
		var target := overlap.collider as Node3D
		if not Satchel._reaches(space, center, target):
			continue
		if target is Player:
			_throw(target as Player, center, tuning.pound_lift * power)
		var health := HealthComponent.of(target)
		if health == null or not health.is_alive() or tuning.pound_damage <= 0.0:
			continue
		var away := clampf(Satchel._distance_to(center, target) / radius, 0.0, 1.0)
		HealthComponent.cause = &"pound"
		hurt = health.apply_damage(tuning.pound_damage * power * lerpf(1.0, EDGE_DAMAGE, away)) > 0.0 or hurt
		HealthComponent.cause = &""
		killed = killed or not health.is_alive()
	holder.pounded.emit(center, hurt, killed)


## Up, and a little away from the middle.
static func _throw(target: Player, center: Vector3, lift: float) -> void:
	var move := target.motor.data
	if move.state == MovementMotor.StateId.MANTLE or lift <= 0.0:
		return
	var away := MovementMotor.flatten(target.motor.body_position() - center).normalized()
	move.velocity += away * lift * 0.4
	move.velocity.y = maxf(move.velocity.y, 0.0) * 0.5 + lift
	move.grounded = false
	move.coyote_ticks = 0
	move.state = MovementMotor.StateId.AIR
