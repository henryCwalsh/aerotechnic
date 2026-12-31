class_name Satchel
## Throws, flies and sets off one player's satchel charge. Keeps no state of its
## own; see AbilityData.

enum Stage { NONE, FLYING, STUCK }

## Keeps the satchel just clear of the surface it sits on.
const SURFACE_GAP: float = 0.08
const MAX_FLIGHT_TIME: float = 10.0
const TARGET_MASK: int = 2


## Runs every tick, before movement. pressed is the satchel button going down.
static func simulate(holder: AbilityHolder, command: InputCommand, pressed: bool) -> void:
	var data := holder.data
	var tuning := holder.blast_tuning
	_recharge(data, tuning)
	if data.satchel_stage != Stage.NONE:
		data.satchel_ticks += 1
		if pressed:
			data.satchel_triggered = true
	elif pressed and data.satchel_charges > 0:
		_throw(holder, command)
		return
	if data.satchel_stage == Stage.FLYING:
		_fly(holder)
	if (data.satchel_stage != Stage.NONE and data.satchel_triggered
			and data.satchel_ticks >= Ticks.from_seconds(tuning.satchel_arm_time)):
		_explode(holder, command)


static func _recharge(data: AbilityData, tuning: BlastMovementTuning) -> void:
	if data.satchel_charges >= tuning.satchel_charges:
		return
	data.satchel_recharge_ticks -= 1
	if data.satchel_recharge_ticks <= 0:
		data.satchel_charges += 1
		data.satchel_recharge_ticks = Ticks.from_seconds(tuning.satchel_recharge)


static func _throw(holder: AbilityHolder, command: InputCommand) -> void:
	var data := holder.data
	var tuning := holder.blast_tuning
	if data.satchel_charges == tuning.satchel_charges:
		data.satchel_recharge_ticks = Ticks.from_seconds(tuning.satchel_recharge)
	data.satchel_charges -= 1
	data.satchel_stage = Stage.FLYING
	data.satchel_ticks = 0
	data.satchel_triggered = false
	data.satchel_normal = Vector3.UP
	data.satchel_position = holder.motor().eye_position()
	var aim := Basis.from_euler(Vector3(command.pitch, command.yaw, 0.0))
	data.satchel_velocity = aim * Vector3.FORWARD * tuning.throw_speed
	holder.satchel_thrown.emit()


static func _fly(holder: AbilityHolder) -> void:
	var data := holder.data
	if data.satchel_ticks > Ticks.from_seconds(MAX_FLIGHT_TIME):
		data.satchel_stage = Stage.NONE  # Fell out of the world.
		return
	var fall := Vector3.DOWN * holder.blast_tuning.satchel_gravity * Ticks.DELTA
	var next := data.satchel_position + (data.satchel_velocity + fall * 0.5) * Ticks.DELTA
	data.satchel_velocity += fall
	var hit := holder.body().get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(
					data.satchel_position, next, Hitscan.HIT_MASK, [holder.body().get_rid()]))
	if hit.is_empty():
		data.satchel_position = next
		return
	var normal := hit.normal as Vector3
	data.satchel_position = (hit.position as Vector3) + normal * SURFACE_GAP
	if HealthComponent.of(hit.collider as Object):
		data.satchel_velocity = data.satchel_velocity.bounce(normal) * 0.15  # Drops at their feet.
		return
	data.satchel_normal = normal
	data.satchel_velocity = Vector3.ZERO
	data.satchel_stage = Stage.STUCK
	holder.satchel_stuck.emit()


static func _explode(holder: AbilityHolder, command: InputCommand) -> void:
	var data := holder.data
	var tuning := holder.blast_tuning
	var center := data.satchel_position
	data.satchel_stage = Stage.NONE
	data.satchel_triggered = false

	var space := holder.body().get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = tuning.blast_radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.collision_mask = TARGET_MASK
	query.exclude = [holder.body().get_rid()]
	# The thrower is checked directly: only the launch applies, never damage.
	if _distance_to(center, holder.body()) <= tuning.blast_radius and _reaches(space, center, holder.body()):
		holder.launch(center, tuning, command.wish_direction())
		data.hops_left = tuning.hop_count

	var hurt := false
	var killed := false
	for overlap: Dictionary in space.intersect_shape(query, 16):
		var target := overlap.collider as Node3D
		if not _reaches(space, center, target):
			continue
		if target is Player:
			(target as Player).abilities.launch(center, tuning, Vector3.ZERO)
		var health := HealthComponent.of(target)
		if health == null or not health.is_alive():
			continue
		var falloff := clampf(inverse_lerp(tuning.blast_full_damage_radius, tuning.blast_radius,
				_distance_to(center, target)), 0.0, 1.0)
		HealthComponent.cause = &"satchel"
		hurt = health.apply_damage(lerpf(tuning.blast_damage, tuning.blast_damage_at_edge, falloff)) > 0.0 or hurt
		HealthComponent.cause = &""
		killed = killed or not health.is_alive()
	holder.satchel_exploded.emit(center, hurt, killed)


## From the blast to the nearest part of a standing body.
static func _distance_to(center: Vector3, target: Node3D) -> float:
	var feet := target.global_position
	var nearest := Geometry3D.get_closest_point_to_segment(
			center, feet + Vector3.UP * 0.4, feet + Vector3.UP * 1.4)
	return maxf(0.0, center.distance_to(nearest) - 0.4)


## Walls block the blast, unless it can reach either the legs or the chest.
static func _reaches(space: PhysicsDirectSpaceState3D, center: Vector3, target: Node3D) -> bool:
	for height: float in [0.3, 1.0]:
		var ray := PhysicsRayQueryParameters3D.create(
				center, target.global_position + Vector3.UP * height, MovementMotor.WORLD_MASK)
		if space.intersect_ray(ray).is_empty():
			return true
	return false
