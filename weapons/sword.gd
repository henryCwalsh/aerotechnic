class_name Sword
extends RefCounted
## Light attack and held block. Keeps no state of its own; see WeaponData.

const TARGET_MASK: int = 2  # Players and dummies.
const WORLD_MASK: int = 1

var tuning: SwordTuning


func _init(sword_tuning: SwordTuning) -> void:
	tuning = sword_tuning


## Runs every tick while the sword is held and ready.
func tick(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	if data.swing_tick > 0:
		data.swing_tick += 1
		if data.swing_tick > Ticks.from_seconds(tuning.swing_time):
			data.swing_tick = 0
	_update_block(holder, command)
	var injecting := holder.motor.abilities.data.inject_ticks > 0
	if data.swing_tick == 0 and not data.blocking and not injecting and command.is_held(InputCommand.Action.FIRE):
		data.swing_tick = 1
		data.swing_hits.clear()
		holder.swung.emit()
	if _blade_is_active(data):
		_strike(holder, command)


func put_away(data: WeaponData) -> void:
	data.blocking = false
	data.swing_tick = 0
	data.swing_hits.clear()


## Called when a bullet reaches the player. True if the block stops it.
func try_block_bullet(holder: WeaponHolder, from: Vector3, cost_share: float) -> bool:
	if not is_covered(holder, from):
		return false
	# The bullet that empties stamina is still stopped, but it breaks the block.
	_spend(holder, tuning.stamina_per_bullet * cost_share)
	holder.bullet_blocked.emit()
	return true


## True if a raised block faces this point.
func is_covered(holder: WeaponHolder, from: Vector3) -> bool:
	var data := holder.data
	if not data.blocking:
		return false
	var facing := Basis(Vector3.UP, data.facing_yaw) * Vector3.FORWARD
	var to_shooter := (from - holder.motor.eye_position()).normalized()
	return facing.dot(to_shooter) >= cos(deg_to_rad(tuning.block_arc_degrees * 0.5))


func _update_block(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	# A swing must finish its strike first. After that, block can cut it short.
	var striking := data.swing_tick > 0 and data.swing_tick <= _last_active_tick()
	# An injection takes both hands. Firing the harpoon takes the left hand off the sword.
	var busy := (holder.motor.abilities.data.inject_ticks > 0 or holder.motor.data.state in [MovementMotor.StateId.DASH, MovementMotor.StateId.GRAPPLE]
			or holder.motor.abilities.data.harpoon in [AbilityData.Harpoon.FLYING, AbilityData.Harpoon.STUCK])
	var needed := 0.0 if data.blocking else tuning.stamina_to_raise
	data.blocking = (command.is_held(InputCommand.Action.BLOCK) and not striking and not busy
			and holder.stamina.current > 0.0 and holder.stamina.current >= needed)
	if data.blocking:
		_spend(holder, tuning.stamina_per_second * Ticks.DELTA)


func _spend(holder: WeaponHolder, amount: float) -> void:
	if not holder.stamina.spend(amount):
		holder.data.blocking = false
		holder.block_broken.emit()


func _blade_is_active(data: WeaponData) -> bool:
	return data.swing_tick > Ticks.from_seconds(tuning.windup_time) and data.swing_tick <= _last_active_tick()


func _last_active_tick() -> int:
	return Ticks.from_seconds(tuning.windup_time) + maxi(1, Ticks.from_seconds(tuning.active_time))


## True if a slash now would reach an enemy.
func enemy_in_reach(holder: WeaponHolder, yaw: float, pitch: float) -> bool:
	return not _targets(holder, yaw, pitch).is_empty()


## Hurts everything in reach once per swing.
func _strike(holder: WeaponHolder, command: InputCommand) -> void:
	for target: Node3D in _targets(holder, command.yaw, command.pitch):
		var id := target.get_instance_id()
		if holder.data.swing_hits.has(id):
			continue
		holder.data.swing_hits.append(id)
		var health := HealthComponent.of(target)
		var hit := MeleeHit.new()
		hit.position = target.global_position + Vector3.UP * 0.8
		hit.damage = health.apply_damage(tuning.damage)
		hit.killed = not health.is_alive()
		if health.authority:
			holder.melee_hit.emit(hit)


## Everyone alive inside a box in front of the eyes, unless a wall is between.
func _targets(holder: WeaponHolder, yaw: float, pitch: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var eye := holder.motor.eye_position()
	var aim := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var box := BoxShape3D.new()
	box.size = Vector3(tuning.hit_width, tuning.hit_height, tuning.reach)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(aim, eye + aim * Vector3.FORWARD * tuning.reach * 0.5)
	query.collision_mask = TARGET_MASK
	query.exclude = [holder.body.get_rid()]
	var space := holder.body.get_world_3d().direct_space_state
	for overlap: Dictionary in space.intersect_shape(query, 16):
		var target := overlap.collider as Node3D
		var health := HealthComponent.of(target)
		if health == null or not health.is_alive():
			continue
		var middle := target.global_position + Vector3.UP * 0.8
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, middle, WORLD_MASK)).is_empty():
			found.append(target)
	return found
