class_name Hitscan
## Instant bullets, shared by the rifle and the shooting dummy.

const HIT_MASK: int = 3  # World and players.
## Two blockers could otherwise pass one bullet back and forth for long.
const MOST_RETURNS: int = 4


## Fires one bullet and applies its damage. damage_at takes a distance in meters.
static func fire(shooter: CollisionObject3D, from: Vector3, direction: Vector3,
		max_range: float, damage_at: Callable, returns: int = 0,
		block_cost_share: float = 1.0) -> ShotResult:
	var shot := ShotResult.new()
	shot.from = from
	shot.to = from + direction * max_range
	var query := PhysicsRayQueryParameters3D.create(from, shot.to, HIT_MASK, [shooter.get_rid()])
	var hit := shooter.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return shot
	shot.hit_something = true
	shot.to = hit.position
	shot.normal = hit.normal
	var health := HealthComponent.of(hit.collider as Object)
	if health == null or not health.is_alive():
		return shot
	if health.blocks(from, block_cost_share):
		shot.blocked = true
		if health.authority and returns < MOST_RETURNS:
			# It keeps losing power on the way back.
			var flown := from.distance_to(shot.to)
			health.guard.return_bullet(shot, max_range - flown,
					func(distance: float) -> float: return damage_at.call(flown + distance), returns + 1, block_cost_share)
		return shot
	shot.damage = health.apply_damage(damage_at.call(from.distance_to(shot.to)))
	shot.killed = shot.damage > 0.0 and not health.is_alive()
	return shot


## A random direction inside a cone around the aim. Degrees is the half-angle.
static func spread_direction(aim: Basis, degrees: float, random: RandomNumberGenerator) -> Vector3:
	var angle := random.randf() * TAU
	var offset := tan(deg_to_rad(degrees)) * sqrt(random.randf())
	return aim * Vector3(cos(angle) * offset, sin(angle) * offset, -1.0).normalized()
