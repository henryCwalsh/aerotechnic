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
		if data.swing_tick > Ticks.from_seconds(tuning.stab_time if data.stabbing else tuning.swing_time):
			data.swing_tick = 0
	_start_waiting_stab(holder)
	_update_block(holder, command)
	var smoking := holder.motor.abilities.data.smoke_ticks > 0
	if data.swing_tick == 0 and not data.blocking and not smoking and command.is_held(InputCommand.Action.FIRE):
		data.swing_tick = 1
		data.stabbing = false
		data.swing_hits.clear()
		holder.swung.emit()
	if data.stabbing and data.swing_tick > 0 and data.swing_tick <= _last_active_tick(data):
		_step_in(holder, command)
	if _blade_is_active(data):
		_strike(holder, command)


func put_away(data: WeaponData) -> void:
	data.blocking = false
	data.swing_tick = 0
	data.stab_buffer_ticks = 0
	data.swing_hits.clear()


## The stab key. False if nobody is close enough, so the key is free for the grapple.
func try_stab(holder: WeaponHolder, command: InputCommand) -> bool:
	var ability := holder.motor.abilities.data
	if (ability.smoke_ticks > 0 or holder.is_unarmed() or holder.motor.data.state == MovementMotor.StateId.MANTLE
			or ability.harpoon in [AbilityData.Harpoon.FLYING, AbilityData.Harpoon.STUCK]
			or stab_target(holder, command.yaw, command.pitch) == null):
		return false
	holder.data.stab_buffer_ticks = Ticks.from_seconds(tuning.stab_buffer_time)
	return true


## Who a stab now would be aimed at, or null.
func stab_target(holder: WeaponHolder, yaw: float, pitch: float) -> Node3D:
	return _nearest(holder, targets_ahead(holder, yaw, pitch, Vector3(tuning.stab_width, tuning.stab_height, tuning.stab_start_reach)))


## True if the target has its back to this player.
func is_behind(holder: WeaponHolder, target: Node3D) -> bool:
	if not target.has_method(&"facing_yaw"):
		return false
	var facing := Basis(Vector3.UP, target.call(&"facing_yaw")) * Vector3.FORWARD
	var way := MovementMotor.flatten(target.global_position - holder.body.global_position).normalized()
	return facing.dot(way) >= cos(deg_to_rad(tuning.backstab_arc_degrees * 0.5))


## A slash finishes its strike first. After that a stab cuts it short.
func _start_waiting_stab(holder: WeaponHolder) -> void:
	var data := holder.data
	if data.stab_buffer_ticks == 0:
		return
	data.stab_buffer_ticks -= 1
	if data.swing_tick > 0 and (data.stabbing or data.swing_tick <= _last_active_tick(data)):
		return
	data.stab_buffer_ticks = 0
	data.swing_tick = 1
	data.stabbing = true
	data.swing_hits.clear()
	holder.stabbed.emit()


## Closes the last bit of distance, so the blade really goes through.
func _step_in(holder: WeaponHolder, command: InputCommand) -> void:
	var move := holder.motor.data
	var target := _nearest(holder, targets_ahead(holder, command.yaw, command.pitch,
			Vector3(tuning.stab_width, tuning.stab_height, tuning.stab_reach)))
	if target == null or move.state in [MovementMotor.StateId.DASH, MovementMotor.StateId.MANTLE]:
		return
	var way := MovementMotor.flatten(target.global_position - holder.body.global_position)
	if way.length() <= tuning.stab_step_until:
		return
	way = way.normalized()
	move.velocity += way * maxf(0.0, tuning.stab_step_speed - move.velocity.dot(way))


func _nearest(holder: WeaponHolder, targets: Array[Node3D]) -> Node3D:
	var best: Node3D = null
	for target: Node3D in targets:
		if best == null or (holder.body.global_position.distance_squared_to(target.global_position)
				< holder.body.global_position.distance_squared_to(best.global_position)):
			best = target
	return best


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
	var striking := data.swing_tick > 0 and data.swing_tick <= _last_active_tick(data)
	# Smoking takes both hands. Firing the harpoon takes the left hand off the sword.
	var busy := (holder.motor.abilities.data.smoke_ticks > 0 or holder.motor.data.state in [MovementMotor.StateId.DASH, MovementMotor.StateId.GRAPPLE]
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
	var windup := tuning.stab_windup_time if data.stabbing else tuning.windup_time
	return data.swing_tick > Ticks.from_seconds(windup) and data.swing_tick <= _last_active_tick(data)


func _last_active_tick(data: WeaponData) -> int:
	if data.stabbing:
		return Ticks.from_seconds(tuning.stab_windup_time) + maxi(1, Ticks.from_seconds(tuning.stab_active_time))
	return Ticks.from_seconds(tuning.windup_time) + maxi(1, Ticks.from_seconds(tuning.active_time))


## True if a slash now would reach an enemy.
func enemy_in_reach(holder: WeaponHolder, yaw: float, pitch: float) -> bool:
	return not targets_ahead(holder, yaw, pitch, _slash_size()).is_empty()


## Hurts everything in reach once per swing.
func _strike(holder: WeaponHolder, command: InputCommand) -> void:
	var stab := holder.data.stabbing
	var area := Vector3(tuning.stab_width, tuning.stab_height, tuning.stab_reach) if stab else _slash_size()
	for target: Node3D in targets_ahead(holder, command.yaw, command.pitch, area):
		var id := target.get_instance_id()
		if holder.data.swing_hits.has(id):
			continue
		holder.data.swing_hits.append(id)
		var hit := MeleeHit.new()
		hit.stab = stab
		hit.from_behind = stab and is_behind(holder, target)
		_hurt(holder, target, hit, tuning.backstab_damage if hit.from_behind else tuning.stab_damage if stab else tuning.damage)


## Cuts everyone on the way of one tick of a dash, each once per dash.
func cut_through(holder: WeaponHolder, from: Vector3, to: Vector3) -> void:
	var way := MovementMotor.flatten(to - from)
	if way.length() < 0.001 or holder.motor.abilities.data.smoke_ticks > 0 or holder.is_unarmed():
		return  # Hardly moved, or the sword is held aside.
	var height := holder.motor.body_height()
	var radius := holder.motor.tuning.body_radius
	var size := Vector3(tuning.dash_cut_width, height, way.length() + radius)
	var middle := from + way.normalized() * size.z * 0.5 + Vector3.UP * (height + to.y - from.y) * 0.5
	var chest := to + Vector3.UP * height * 0.5
	for target: Node3D in _inside(holder, Transform3D(Basis.looking_at(way), middle), size, chest):
		var id := target.get_instance_id()
		if holder.data.dash_hits.has(id):
			continue
		holder.data.dash_hits.append(id)
		holder.dash_cut.emit()
		var hit := MeleeHit.new()
		hit.dash = true
		_hurt(holder, target, hit, tuning.dash_damage)


func _hurt(holder: WeaponHolder, target: Node3D, hit: MeleeHit, damage: float) -> void:
	var health := HealthComponent.of(target)
	hit.position = target.global_position + Vector3.UP * 0.8
	HealthComponent.blade = true
	hit.damage = health.apply_damage(damage)
	HealthComponent.blade = false
	hit.killed = not health.is_alive()
	if health.authority:
		holder.melee_hit.emit(hit)


func _slash_size() -> Vector3:
	return Vector3(tuning.hit_width, tuning.hit_height, tuning.reach)


## Everyone alive inside a box in front of the eyes.
func targets_ahead(holder: WeaponHolder, yaw: float, pitch: float, size: Vector3) -> Array[Node3D]:
	var eye := holder.motor.eye_position()
	var aim := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	return _inside(holder, Transform3D(aim, eye + aim * Vector3.FORWARD * size.z * 0.5), size, eye)


## Everyone alive inside a box, unless a wall is between them and a point.
func _inside(holder: WeaponHolder, place: Transform3D, size: Vector3, from: Vector3) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = place
	query.collision_mask = TARGET_MASK
	query.exclude = [holder.body.get_rid()]
	var space := holder.body.get_world_3d().direct_space_state
	var own := HealthComponent.of(holder.body)
	for overlap: Dictionary in space.intersect_shape(query, 16):
		var target := overlap.collider as Node3D
		var health := HealthComponent.of(target)
		if health == null or not health.is_alive() or health.is_friend_of(own):
			continue
		var middle := target.global_position + Vector3.UP * 0.8
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, middle, WORLD_MASK)).is_empty():
			found.append(target)
	return found
