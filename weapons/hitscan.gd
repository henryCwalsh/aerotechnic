class_name Hitscan
## Instant bullets, shared by the rifle and the shooting dummy.

const HIT_MASK: int = 3  # World and players.
## Two blockers could otherwise pass one bullet back and forth for long.
const MOST_RETURNS: int = 4
## The head is a ball this far below the top of the body.
const HEAD_BELOW_TOP: float = 0.18
const HEAD_RADIUS: float = 0.19
const SHOULDER_BELOW_TOP: float = 0.48
const SHOULDER_RADIUS: float = 0.24


## Fires one bullet and applies its damage. damage_at takes a distance in meters.
static func fire(shooter: CollisionObject3D, from: Vector3, direction: Vector3,
		max_range: float, damage_at: Callable, returns: int = 0,
		block_cost_share: float = 1.0, head_multiplier: float = 1.0) -> ShotResult:
	var shot := ShotResult.new()
	shot.from = from
	shot.to = from + direction * max_range
	var query := PhysicsRayQueryParameters3D.create(from, shot.to, HIT_MASK, [shooter.get_rid()])
	var hit := shooter.get_world_3d().direct_space_state.intersect_ray(query)
	var leaning := _leaning_player(shooter, from, direction, from.distance_to(hit.position) if hit else max_range)
	if leaning:
		hit = leaning
	if hit.is_empty():
		return shot
	shot.hit_something = true
	shot.to = hit.position
	shot.normal = hit.normal
	var health := HealthComponent.of(hit.collider as Object)
	if health == null or not health.is_alive():
		return shot
	shot.victim = health.get_parent() as Node3D
	if health.blocks(from, block_cost_share):
		shot.blocked = true
		if health.authority and returns < MOST_RETURNS:
			# It keeps losing power on the way back.
			var flown := from.distance_to(shot.to)
			health.guard.return_bullet(shot, max_range - flown,
					func(distance: float) -> float: return damage_at.call(flown + distance), returns + 1, block_cost_share)
		return shot
	shot.headshot = head_multiplier > 1.0 and _hits_head(hit.collider as Node3D, from, direction)
	var damage: float = damage_at.call(from.distance_to(shot.to))
	HealthComponent.bullet = [from, shot.to]
	shot.damage = health.apply_damage(damage * head_multiplier if shot.headshot else damage, shot.headshot)
	HealthComponent.bullet = []
	shot.killed = shot.damage > 0.0 and not health.is_alive()
	return shot


## The nearest player whose head or shoulder sticks out of their capsule because
## they lean, and is hit before the bullet has gone this far. Empty if none.
static func _leaning_player(shooter: Node3D, from: Vector3, direction: Vector3, nearest: float) -> Dictionary:
	var found := {}
	for player: Player in shooter.get_tree().get_nodes_in_group(&"players"):
		if player == shooter or player.collision_layer == 0 or player.motor.hit_lean == Vector3.ZERO:
			continue
		var top := player.global_position + Vector3.UP * player.motor.body_height()
		for part: Array in [[HEAD_BELOW_TOP, 1.0, HEAD_RADIUS], [SHOULDER_BELOW_TOP, 0.65, SHOULDER_RADIUS]]:
			var center: Vector3 = top + Vector3.DOWN * float(part[0]) + player.motor.hit_lean * float(part[1])
			var radius: float = part[2]
			var along := direction.dot(center - from)
			var inside := radius * radius - (from + direction * along).distance_squared_to(center)
			if inside <= 0.0:
				continue
			var distance := along - sqrt(inside)
			if distance > 0.0 and distance < nearest:
				nearest = distance
				var at := from + direction * distance
				found = {"position": at, "normal": (at - center).normalized(), "collider": player}
	return found


## True if the bullet flies through the head and not just past the shoulders.
static func _hits_head(body: Node3D, from: Vector3, direction: Vector3) -> bool:
	var collider := body.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if collider == null or not collider.shape is CapsuleShape3D:
		return false
	var head := body.global_position + Vector3.UP * ((collider.shape as CapsuleShape3D).height - HEAD_BELOW_TOP)
	if body is Player:
		head += (body as Player).motor.hit_lean
	var nearest := from + direction * maxf(0.0, direction.dot(head - from))
	return nearest.distance_to(head) < HEAD_RADIUS


## A random direction inside a cone around the aim. Degrees is the half-angle.
static func spread_direction(aim: Basis, degrees: float, random: RandomNumberGenerator) -> Vector3:
	var angle := random.randf() * TAU
	var offset := tan(deg_to_rad(degrees)) * sqrt(random.randf())
	return aim * Vector3(cos(angle) * offset, sin(angle) * offset, -1.0).normalized()
