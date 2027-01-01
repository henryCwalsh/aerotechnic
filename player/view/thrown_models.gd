class_name ThrownModels
extends Node3D
## Shurikens and bolas out in the world: spinning in flight, stuck in a wall or
## dropped to the floor. The models are used again and again, never built for a
## throw. Only for show.

const SCENES: Dictionary[int, PackedScene] = {
	ProjectileData.Kind.SHURIKEN: preload("res://models/shuriken.tscn"),
	ProjectileData.Kind.BOLA: preload("res://models/bola_flight.tscn")}
## Turns per second. A star looks the same every quarter turn and a bola every
## third, so at 60 pictures a second they must not go faster than this.
const SPINS: Dictionary[int, float] = {ProjectileData.Kind.SHURIKEN: 6.0, ProjectileData.Kind.BOLA: 4.5}
## A star leans to one side, a bola flies nearly flat.
const LEANS: Dictionary[int, float] = {ProjectileData.Kind.SHURIKEN: deg_to_rad(-24.0), ProjectileData.Kind.BOLA: deg_to_rad(-10.0)}
## From the middle of a star to a tip, and how much of that goes into the wall.
const TIP: float = 0.0597
const DEEP: float = 0.021
const STAY_TIME: float = 5.0
const SHRINK_TIME: float = 0.25
const BOLA_THICK: float = 0.030
const GRAVITY: float = 14.0
## More than this many lying around, and the oldest one goes.
const MOST_RESTING: int = 12

## What can be used again, by kind, and how far each one has turned.
var _free: Dictionary[int, Array] = {}
var _kinds: Dictionary[Node3D, int] = {}
var _turned: Dictionary[Node3D, float] = {}
var _resting: Array[Resting] = []


class Resting:
	extends RefCounted
	var model: Node3D
	var age: float = 0.0
	## Falls from here to there, and turns a little less all the time.
	var from: Transform3D
	var to: Transform3D
	var fall: float = 0.0
	var lands: bool = false


func _process(delta: float) -> void:
	for one: Resting in _resting:
		one.age += delta
		if one.fall > 0.0:
			var share := minf(one.age / one.fall, 1.0)
			one.model.global_transform = Transform3D(one.from.basis.slerp(one.to.basis, share).rotated(Vector3.UP, (1.0 - share) * one.fall * 9.0),
					one.from.origin.lerp(one.to.origin, share * share))
			if share == 1.0 and one.lands:
				one.lands = false
				WorldSounds.at(Sounds.of(&"bola_free"), one.to.origin, -9.0)
		var left := STAY_TIME + one.fall - one.age
		if left < SHRINK_TIME:
			one.model.scale = Vector3.ONE * maxf(left / SHRINK_TIME, 0.01)
		if left <= 0.0:
			take_back(one.model)
	_resting = _resting.filter(func(one: Resting) -> bool: return one.model.visible)


func take(kind: int) -> Node3D:
	var spare: Array = _free.get_or_add(kind, [])
	var model: Node3D
	if spare:
		model = spare.pop_back()
	else:
		model = SCENES[kind].instantiate() as Node3D
		WorldLook.apply(model)
		model.top_level = true
		add_child(model)
		_kinds[model] = kind
	model.scale = Vector3.ONE
	model.show()
	_turned[model] = 0.0
	return model


## False if it is not one of these.
func take_back(model: Node3D) -> bool:
	if not _kinds.has(model):
		return false
	if model.visible:
		model.hide()
		(_free[_kinds[model]] as Array).append(model)
	return true


func fly(model: Node3D, kind: int, at: Vector3, velocity: Vector3, delta: float) -> void:
	_turned[model] = fmod(_turned[model] + SPINS[kind] * TAU * delta, TAU)
	model.global_transform = Transform3D(_ahead(velocity) * Basis(Vector3.BACK, LEANS[kind]) * Basis(Vector3.UP, _turned[model]), at)


## It hit something: a star stays in a wall, a bola that caught nobody drops.
func land(hit: ProjectileHit) -> void:
	if hit.kind == ProjectileData.Kind.SHURIKEN:
		if hit.hit_world:
			_stick(hit)
		else:
			WorldSounds.at(Sounds.of(&"star_hit"), hit.position, -3.0, 7.0, randf_range(0.95, 1.05))
	elif hit.hit_world:
		_drop(hit)


func _stick(hit: ProjectileHit) -> void:
	WorldSounds.at(Sounds.of(&"star_stick"), hit.position, -5.0, 7.0, randf_range(0.95, 1.05))
	# Never so flat that it would lie on the wall instead of in it.
	var way := (hit.direction.normalized() - hit.normal * 0.55).normalized()
	var basis := _ahead(way) * Basis(Vector3.BACK, LEANS[ProjectileData.Kind.SHURIKEN] + randf_range(-0.4, 0.4))
	_rest(ProjectileData.Kind.SHURIKEN, Transform3D(basis, hit.position - way * (TIP - DEEP)))


func _drop(hit: ProjectileHit) -> void:
	WorldSounds.at(Sounds.of(&"star_hit"), hit.position, -6.0, 6.0, 0.8)
	var from := hit.position + hit.normal * 0.22
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, Projectiles.WORLD_MASK)
	var floor := get_world_3d().direct_space_state.intersect_ray(ray)
	var resting := _rest(ProjectileData.Kind.BOLA, Transform3D(_ahead(hit.direction), from))
	resting.from = resting.model.global_transform
	var high: float = from.y - floor.position.y if floor else 40.0
	var flat := Basis(Vector3.UP, randf() * TAU)
	var up: Vector3 = floor.normal if floor else Vector3.UP
	flat = Basis(Quaternion(Vector3.UP, up)) * flat
	resting.to = Transform3D(flat, from + Vector3.DOWN * high + up * BOLA_THICK)
	resting.fall = maxf(sqrt(2.0 * high / GRAVITY), 0.02)
	resting.lands = not floor.is_empty()


func _rest(kind: int, place: Transform3D) -> Resting:
	if _resting.size() >= MOST_RESTING:
		take_back((_resting.pop_front() as Resting).model)
	var resting := Resting.new()
	resting.model = take(kind)
	resting.model.global_transform = place
	_resting.append(resting)
	return resting


static func _ahead(way: Vector3) -> Basis:
	if way.length_squared() < 0.0001:
		return Basis.IDENTITY
	return Basis.looking_at(way, Vector3.RIGHT if absf(way.normalized().y) > 0.99 else Vector3.UP)
