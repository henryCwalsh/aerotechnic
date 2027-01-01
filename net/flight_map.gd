class_name FlightMap
extends RefCounted
## The air of a map that a ball can fly through, found by spreading out from one
## place. Nothing has to be marked in the map. Every ball can share one. Knows
## nothing about any game mode, see BallFlight for the flying.

const CELL: float = 2.0
## Free room around every place of a route. No ball should be bigger.
const ROOM: float = 0.7
## Players have to get there, so it is never higher above a floor than this.
const ABOVE_FLOOR: float = 9.0
## Nor higher above the start than this.
const ABOVE_START: float = 18.0
const BELOW_START: float = 12.0
## Cells looked at in one tick while it is built.
const PER_TICK: int = 60
## If a map had no walls around it, it would spread forever.
const MOST: int = 40000
const MASK: int = 1 | SkyWalls.SKY_LAYER

var ready: bool = false
var graph: AStar3D = AStar3D.new()

var _start: Vector3
var _ids: Dictionary[Vector3i, int] = {}
var _blocked: Dictionary[Vector3i, bool] = {}
var _queue: Array[Vector3i] = []
var _done: int = 0
var _ball: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


## Starts just above this place on a floor.
func _init(floor_at: Vector3) -> void:
	_start = floor_at + Vector3.UP * (ROOM + 0.3)
	var sphere := SphereShape3D.new()
	sphere.radius = ROOM
	_ball.shape = sphere
	_ball.collision_mask = MASK
	_ids[Vector3i.ZERO] = 0
	graph.add_point(0, _start)
	_queue.append(Vector3i.ZERO)


## Call it every tick until it is ready.
func build(space: PhysicsDirectSpaceState3D, most: int = PER_TICK) -> void:
	while most > 0 and not ready:
		most -= 1
		_spread(space, _queue[_done])
		_done += 1
		if _done >= _queue.size() or _ids.size() >= MOST:
			ready = true
			_queue.clear()
			_blocked.clear()


func size() -> int:
	return _ids.size()


func random_place(random: RandomNumberGenerator) -> Vector3:
	return graph.get_point_position(random.randi_range(0, _ids.size() - 1))


## The places to fly through, without the start, or nothing if there is no way.
func route(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> PackedVector3Array:
	var first := _near(space, from)
	var cells := graph.get_point_path(first, graph.get_closest_point(to))
	var short: PackedVector3Array = []
	var at := from
	var i := 0
	while i < cells.size():
		# As far ahead as it can go in one straight line.
		var next := i
		while next + 1 < cells.size() and is_clear(space, at, cells[next + 1]):
			next += 1
		at = cells[next]
		short.append(at)
		i = next + 1
	return short


## True if a ball fits through all the way.
func is_clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	_ball.transform.origin = from
	_ball.motion = to - from
	return space.cast_motion(_ball)[0] >= 1.0


## The closest cell that is not behind a wall.
func _near(space: PhysicsDirectSpaceState3D, place: Vector3) -> int:
	var middle := Vector3i(((place - _start) / CELL).round())
	var best := -1
	var closest := INF
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			for z: int in range(-1, 2):
				var id: int = _ids.get(middle + Vector3i(x, y, z), -1)
				if id < 0:
					continue
				var distance := graph.get_point_position(id).distance_to(place)
				if distance < closest and _sees(space, place, graph.get_point_position(id)):
					closest = distance
					best = id
	return best if best >= 0 else graph.get_closest_point(place)


func _sees(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, MASK)).is_empty()


## To the 18 cells around it that share a side or an edge.
func _spread(space: PhysicsDirectSpaceState3D, cell: Vector3i) -> void:
	var id := _ids[cell]
	var at := graph.get_point_position(id)
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			for z: int in range(-1, 2):
				var apart := absi(x) + absi(y) + absi(z)
				if apart == 0 or apart == 3:
					continue
				var next := cell + Vector3i(x, y, z)
				if _blocked.has(next):
					continue
				var other: int = _ids.get(next, -1)
				if other >= 0 and graph.are_points_connected(id, other):
					continue
				var place := _start + Vector3(next) * CELL
				if other < 0 and not _is_good(space, place):
					_blocked[next] = true
					continue
				if not is_clear(space, at, place):
					continue
				if other < 0:
					other = _ids.size()
					_ids[next] = other
					graph.add_point(other, place)
					_queue.append(next)
				graph.connect_points(id, other)


func _is_good(space: PhysicsDirectSpaceState3D, place: Vector3) -> bool:
	if place.y > _start.y + ABOVE_START or place.y < _start.y - BELOW_START:
		return false
	_ball.transform.origin = place
	_ball.motion = Vector3.ZERO
	if not space.intersect_shape(_ball, 1).is_empty():
		return false
	return not _sees(space, place, place + Vector3.DOWN * ABOVE_FLOOR)
