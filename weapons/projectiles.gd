class_name Projectiles
## Flies arrows, grenades, shurikens and bolas in the fixed tick. They keep going after a swap.

const WORLD_MASK: int = 1
const BODY_MASK: int = 2
## Slower than this into the floor, a grenade rolls instead of bouncing.
const ROLL_SPEED: float = 1.2
const ROLL_FRICTION: float = 0.97


static func simulate(holder: WeaponHolder) -> void:
	var data := holder.data
	var flying: Array[ProjectileData] = []
	for projectile: ProjectileData in data.projectiles:
		projectile.previous_position = projectile.position
		var going := false
		match projectile.kind:
			ProjectileData.Kind.GRENADE: going = _fly_grenade(holder, projectile)
			ProjectileData.Kind.BOLA: going = _fly_bola(holder, projectile)
			_: going = _fly_arrow(holder, projectile)
		if going:
			flying.append(projectile)
	data.projectiles = flying


## All three return false once the projectile is gone. Shurikens fly like arrows.
static func _fly_arrow(holder: WeaponHolder, arrow: ProjectileData) -> bool:
	arrow.ticks_left -= 1
	if arrow.ticks_left <= 0:
		return false
	var is_star := arrow.kind == ProjectileData.Kind.SHURIKEN
	arrow.velocity.y -= (holder.shuriken.tuning.gravity if is_star else holder.bow.tuning.gravity) * Ticks.DELTA
	var next := arrow.position + arrow.velocity * Ticks.DELTA
	var query := PhysicsRayQueryParameters3D.create(
			arrow.position, next, Hitscan.HIT_MASK, [holder.body.get_rid()])
	var contact := _space(holder).intersect_ray(query)
	if contact.is_empty():
		arrow.position = next
		return true
	var hit := _new_hit(arrow, contact.position, contact.normal)
	var health := HealthComponent.of(contact.collider as Object)
	if health == null:
		hit.hit_world = true
	elif health.is_alive():
		if _blocked(health, arrow, contact.position):
			return false
		hit.headshot = is_star and Hitscan.hits_head(contact.collider as Node3D, arrow.position, hit.direction)
		HealthComponent.cause = &"shuriken" if is_star else &"bow"
		hit.damage = health.apply_damage(
				arrow.damage * (holder.shuriken_tuning.headshot_multiplier if hit.headshot else 1.0), hit.headshot)
		HealthComponent.cause = &""
		hit.killed = hit.damage > 0.0 and not health.is_alive()
	holder.projectile_hit.emit(hit)
	return false


static func _fly_grenade(holder: WeaponHolder, grenade: ProjectileData) -> bool:
	var tuning := holder.launcher.tuning
	grenade.ticks_left -= 1
	if grenade.ticks_left <= 0:
		_explode(holder, grenade, Vector3.UP, null)
		return false
	grenade.velocity.y -= tuning.gravity * Ticks.DELTA
	var contact := _move_ball(holder, grenade, tuning.grenade_radius)
	if contact.is_empty():
		return true
	var health: HealthComponent = contact.health
	if health and health.is_alive():
		if _blocked(health, grenade, grenade.position):
			return false
		_explode(holder, grenade, contact.normal, health)
		return false
	_bounce(holder, grenade, contact.normal)
	return true


## Ties up the legs of whoever it hits. It does no harm.
static func _fly_bola(holder: WeaponHolder, bola: ProjectileData) -> bool:
	bola.ticks_left -= 1
	if bola.ticks_left <= 0:
		return false
	bola.velocity.y -= holder.bola.tuning.gravity * Ticks.DELTA
	var contact := _move_ball(holder, bola, holder.bola_tuning.radius)
	if contact.is_empty():
		return true
	var hit := _new_hit(bola, bola.position, contact.normal)
	var health: HealthComponent = contact.health
	if health == null:
		hit.hit_world = true
	elif health.is_alive():
		if _blocked(health, bola, bola.position):
			return false
		# In a joined game the host decides, and the legs come with its next word.
		if health.authority and health.guard and not health.is_spared() and health.guard.motor.abilities.wrap_legs():
			holder.bola_caught.emit()
	holder.projectile_hit.emit(hit)
	return false


## Moves something round for one tick, up to what it hits: {} for nothing,
## otherwise "normal" and "health", which is null for walls.
static func _move_ball(holder: WeaponHolder, projectile: ProjectileData, radius: float) -> Dictionary:
	var motion := projectile.velocity * Ticks.DELTA
	var ball := SphereShape3D.new()
	ball.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = projectile.position
	query.motion = motion
	query.collision_mask = Hitscan.HIT_MASK
	query.exclude = [holder.body.get_rid()]
	var space := _space(holder)
	var shares := space.cast_motion(query)
	projectile.position += motion * shares[0]
	if shares[0] >= 1.0:
		return {}
	query.transform.origin = projectile.position + motion * (shares[1] - shares[0])
	query.motion = Vector3.ZERO
	query.margin = 0.02
	var contact := space.get_rest_info(query)
	return {"normal": contact.get("normal", -motion.normalized()),
			"health": HealthComponent.of(instance_from_id(contact.collider_id)) if contact else null}


static func _bounce(holder: WeaponHolder, grenade: ProjectileData, normal: Vector3) -> void:
	var into := grenade.velocity.dot(normal)
	if into >= 0.0:
		return
	var along := grenade.velocity - normal * into
	if normal.y > 0.7 and into > -ROLL_SPEED:
		grenade.velocity = along * ROLL_FRICTION
		return
	var tuning := holder.launcher.tuning
	grenade.velocity = along * tuning.bounce_grip - normal * into * tuning.bounciness
	holder.grenade_bounced.emit(grenade.position)


## Hurts everyone in range who is not behind a wall, including the shooter.
static func _explode(holder: WeaponHolder, grenade: ProjectileData, normal: Vector3,
		touched: HealthComponent) -> void:
	var tuning := holder.launcher.tuning
	var hit := _new_hit(grenade, grenade.position, normal)
	var ball := SphereShape3D.new()
	ball.radius = tuning.blast_radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = grenade.position
	query.collision_mask = BODY_MASK
	for found: Dictionary in _space(holder).intersect_shape(query):
		var target := found.collider as Node3D
		var health := HealthComponent.of(target)
		if health == null or not health.is_alive():
			continue
		var damage := tuning.direct_damage
		if health != touched:
			damage = _blast_damage(holder, grenade.position, target)
		HealthComponent.cause = &"launcher"
		if target == holder.body:
			health.apply_damage(damage * tuning.self_damage_share)
			HealthComponent.cause = &""
			continue
		var dealt := health.apply_damage(damage)
		HealthComponent.cause = &""
		hit.damage += dealt
		hit.killed = hit.killed or (dealt > 0.0 and not health.is_alive())
	holder.projectile_hit.emit(hit)


## Falls off with the distance to the nearest part of the body. 0 behind cover.
static func _blast_damage(holder: WeaponHolder, center: Vector3, target: Node3D) -> float:
	var tuning := holder.launcher.tuning
	var collider := target.get_node(^"CollisionShape3D") as CollisionShape3D
	var capsule := collider.shape as CapsuleShape3D
	var half := Vector3.UP * (capsule.height * 0.5 - capsule.radius)
	var middle := collider.global_position
	var nearest := Geometry3D.get_closest_point_to_segment(center, middle - half, middle + half)
	if not _sees(holder, center, nearest) and not _sees(holder, center, middle + half):
		return 0.0
	var distance := maxf(0.0, center.distance_to(nearest) - capsule.radius - tuning.grenade_radius)
	var share := clampf(distance / tuning.blast_radius, 0.0, 1.0)
	return lerpf(tuning.blast_damage, tuning.blast_damage_at_edge, share)


static func _sees(holder: WeaponHolder, from: Vector3, to: Vector3) -> bool:
	return _space(holder).intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)).is_empty()


## A sword block sends it back, and from then on it belongs to the blocker. A bola
## only stops. In a joined game it vanishes here, and returns with the host's
## next word.
static func _blocked(health: HealthComponent, projectile: ProjectileData, at: Vector3) -> bool:
	if not health.blocks(at - projectile.velocity.normalized() * 5.0):
		return false
	if health.authority and health.guard.returns_blocked and projectile.kind != ProjectileData.Kind.BOLA:
		projectile.position = at
		health.guard.deflect(projectile)
	return true


static func _new_hit(projectile: ProjectileData, position: Vector3, normal: Vector3) -> ProjectileHit:
	var hit := ProjectileHit.new()
	hit.kind = projectile.kind
	hit.position = position
	hit.normal = normal
	hit.direction = projectile.velocity.normalized()
	return hit


static func _space(holder: WeaponHolder) -> PhysicsDirectSpaceState3D:
	return holder.body.get_world_3d().direct_space_state
