class_name BallFlight
extends RefCounted
## One ball that flies around a map by itself: to a random place, then at once
## to another one. Knows nothing about any game mode. Only the host runs it.
##   flight = BallFlight.new(map, 0.28, 11.0, 19.0, 42.0, seed)
##   flight.start(position, velocity)
##   flight.tick(space)  # Every tick, then read position and velocity.
## Before the map is ready it stays where it is.

## It looks for a new route if it gets no closer to its next place for this long.
const STUCK_TIME: float = 0.8
## After this many of those in a row it is lost.
const STUCK_MOST: int = 6
## Seconds between two changes of speed.
const PACE_TIME: Vector2 = Vector2(0.5, 1.8)
## Metres it weaves to the sides of its route, and how quickly.
const WEAVE: float = 1.3
const WEAVE_RATE: float = 0.9
## A new goal is at least this far away, if the map is that big.
const FAR: float = 22.0
## Goals to choose from. It takes the one it was furthest from lately.
const TRIES: int = 4
const REMEMBERED: int = 3

var map: FlightMap
var radius: float
var slowest: float
var fastest: float
## How fast it can change its velocity, in m/s².
var turn: float

var position: Vector3
var velocity: Vector3
var flying: bool = false
## The places still to fly through, and the route after that one.
var route: PackedVector3Array = []
var next_route: PackedVector3Array = []
## Goes up with every new route.
var route_number: int = 0
## It can't get anywhere from here. Put it somewhere else and start it again.
var is_lost: bool = false

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _been: PackedVector3Array = []
var _pace: float
var _pace_ticks: int = 0
var _ticks: int = 0
var _phase: float
var _closest: float = INF
var _stuck_ticks: int = 0
var _stuck: int = 0


func _init(new_map: FlightMap, new_radius: float, new_slowest: float, new_fastest: float, new_turn: float, random_seed: int) -> void:
	map = new_map
	radius = new_radius
	slowest = new_slowest
	fastest = new_fastest
	turn = new_turn
	_random.seed = random_seed
	_phase = _random.randf() * 100.0
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	_query.shape = sphere
	_query.collision_mask = FlightMap.MASK


func start(from: Vector3, with: Vector3 = Vector3.ZERO) -> void:
	position = from
	velocity = with
	flying = true
	is_lost = false
	_stuck = 0
	_pace_ticks = 0
	_forget_route()


func stop() -> void:
	flying = false
	_forget_route()


func tick(space: PhysicsDirectSpaceState3D) -> void:
	if not flying or not map.ready:
		return
	_ticks += 1
	_choose_pace()
	_follow_route(space)
	var wanted := Vector3.ZERO
	if not route.is_empty():
		wanted = (_aim() - position).normalized() * _pace
	velocity = velocity.move_toward(wanted, turn * Ticks.DELTA)
	_move(space)


## After slowest or fastest changed, or they would count only after a while.
func change_pace() -> void:
	_pace_ticks = 0


func _forget_route() -> void:
	route.clear()
	next_route.clear()
	route_number += 1
	_closest = INF
	_stuck_ticks = 0


func _choose_pace() -> void:
	_pace_ticks -= 1
	if _pace_ticks <= 0:
		_pace_ticks = Ticks.from_seconds(_random.randf_range(PACE_TIME.x, PACE_TIME.y))
		_pace = _random.randf_range(slowest, fastest)


func _follow_route(space: PhysicsDirectSpaceState3D) -> void:
	if route.is_empty():
		route = _plan(space, position)
		if not route.is_empty():
			next_route = _plan(space, route[-1])
		route_number += 1
	if route.is_empty():
		_count_stuck(INF)
		return
	var left := position.distance_to(route[0])
	_count_stuck(left)
	# It may cut a corner once it sees the place behind it.
	if left < 1.0 or left < 3.5 and route.size() > 1 and map.is_clear(space, position, route[1]) \
			or left < 2.0 and route.size() == 1:
		route.remove_at(0)
		_closest = INF
		_stuck = 0
	if route.is_empty():
		route = next_route
		next_route = _plan(space, route[-1]) if not route.is_empty() else PackedVector3Array()
		route_number += 1


func _count_stuck(left: float) -> void:
	_stuck_ticks += 1
	if left < _closest - 0.2:
		_closest = left
		_stuck_ticks = 0
	if _stuck_ticks >= Ticks.from_seconds(STUCK_TIME):
		_stuck += 1
		is_lost = _stuck >= STUCK_MOST
		_forget_route()


func _plan(space: PhysicsDirectSpaceState3D, from: Vector3) -> PackedVector3Array:
	var goal := Vector3.ZERO
	var best := -INF
	for i: int in TRIES:
		var place := map.random_place(_random)
		var worth := minf(place.distance_to(from), FAR) * 2.0
		for old: Vector3 in _been:
			worth += minf(place.distance_to(old), FAR) / REMEMBERED
		if worth > best:
			best = worth
			goal = place
	_been.append(goal)
	if _been.size() > REMEMBERED:
		_been.remove_at(0)
	return map.route(space, from, goal)


## Not quite straight at the next place, so that nobody can tell exactly where
## it will be.
func _aim() -> Vector3:
	var way := route[0] - position
	var time := _ticks * Ticks.DELTA * WEAVE_RATE * TAU
	var side := Vector3.UP.cross(way).normalized()
	var share := clampf((way.length() - 1.5) / 6.0, 0.0, 1.0) * WEAVE * 3.0
	return route[0] + (side * sin(time + _phase) + Vector3.UP * 0.5 * sin(time * 0.63 + _phase * 2.0)) * share


## Slides along whatever is in the way.
func _move(space: PhysicsDirectSpaceState3D) -> void:
	_query.motion = Vector3.ZERO
	_query.transform.origin = position
	_query.margin = 0.0
	var inside := space.get_rest_info(_query)
	if not inside.is_empty():
		var deep := radius - (position - (inside.point as Vector3)).dot(inside.normal)
		position += (inside.normal as Vector3) * (maxf(deep, 0.0) + 0.002)
	var left := 1.0
	for i: int in 3:
		var motion := velocity * Ticks.DELTA * left
		if motion.length() < 0.0001:
			return
		_query.transform.origin = position
		_query.motion = motion
		_query.margin = 0.0
		var shares := space.cast_motion(_query)
		position += motion * shares[0]
		if shares[0] >= 1.0:
			return
		left *= 1.0 - shares[0]
		_query.transform.origin = position + motion * (shares[1] - shares[0])
		_query.motion = Vector3.ZERO
		_query.margin = 0.02
		var normal: Vector3 = space.get_rest_info(_query).get("normal", -velocity.normalized())
		position += normal * 0.002
		velocity = velocity.slide(normal) if velocity.dot(normal) < 0.0 else velocity
