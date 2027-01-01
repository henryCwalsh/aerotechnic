class_name Snitch
extends CoreRun
## The snitch of Bedlam: tiny and fast, and whoever catches it wins the match.
## It never lies still, no grapple takes it, and it darts away from people.

signal caught(by: int)

var bedlam: BedlamTuning
## Every ball flies through the same one. Bedlam builds it.
var air: FlightMap

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _dart_ticks: int = 0
var _dart_wait: int = 0
var _hover_ticks: int = 0
var _until_hover: int = 0


func start(new_points: MatchPoints) -> void:
	_dart_ticks = 0
	_dart_wait = 0
	_hover_ticks = 0
	_until_hover = _ticks_to_hover()
	super(new_points)
	hoops.clear()


func start_place() -> Vector3:
	return points.core_start + Vector3.UP * (bedlam.start_height + 1.5)


func is_peaceful() -> bool:
	return false


func place_to_grapple() -> Vector3:
	return Vector3.INF


func on_hooked(_id: int) -> void:
	pass


func is_flying() -> bool:
	return stage == Stage.LOOSE


func _new_flight() -> BallFlight:
	return BallFlight.new(air, tuning.radius, bedlam.snitch_slowest, bedlam.snitch_fastest, bedlam.snitch_turn, randi())


func _build_map() -> void:
	pass


func _fly(players: Dictionary[int, Player]) -> void:
	if not _flight.flying:
		_flight.start(position)
	_choose_speed(players)
	_flight.tick(points.get_world_3d().direct_space_state)
	var before := position
	position = _flight.position
	if _flight.is_lost or position.y < LOST_BELOW:
		_send_down(tuning.kickoff_time * 0.5, false)
		return
	var catcher := _nearest(players, before, position)
	if catcher:
		stage = Stage.CARRIED
		holder = catcher
		caught.emit(catcher)


func _choose_speed(players: Dictionary[int, Player]) -> void:
	_dart_ticks -= 1
	_dart_wait -= 1
	_hover_ticks -= 1
	_until_hover -= 1
	if _until_hover <= 0 and not _closest_threat(players, bedlam.hover_room).is_finite():
		_hover_ticks = Ticks.from_seconds(bedlam.hover_time)
		_until_hover = _ticks_to_hover()
	if _dart_wait <= 0:
		var threat := _closest_threat(players, bedlam.scare_range)
		if threat.is_finite():
			_dart(threat)
	if _dart_ticks > 0:
		_flight.slowest = bedlam.dart_speed
		_flight.fastest = bedlam.dart_speed
	elif _hover_ticks > 0:
		_flight.slowest = bedlam.hover_speed
		_flight.fastest = bedlam.hover_speed
	else:
		_flight.slowest = bedlam.snitch_slowest
		_flight.fastest = bedlam.snitch_fastest
	# The flight keeps its pace for a while. These should show at once.
	if _dart_ticks > 0 or _hover_ticks > 0 or _dart_ticks == 0 or _hover_ticks == 0:
		_flight.change_pace()


## Away from them, up or down and to a side.
func _dart(from: Vector3) -> void:
	_dart_ticks = Ticks.from_seconds(bedlam.dart_time)
	_dart_wait = _dart_ticks + Ticks.from_seconds(bedlam.dart_wait)
	_hover_ticks = 0
	var away := (position - from).normalized()
	var side := away.cross(Vector3.UP).normalized() * _random.randf_range(-1.2, 1.2)
	var way := (away + side + Vector3.UP * _random.randf_range(-0.2, 0.7)).normalized()
	_flight.start(position, way * bedlam.dart_speed)


func _closest_threat(players: Dictionary[int, Player], closest: float) -> Vector3:
	var best := Vector3.INF
	for id: int in players:
		var player := players[id]
		if not player.health.is_alive() or not player.collision_layer:
			continue
		var at := _middle(player)
		if at.distance_to(position) < closest and _sees(at, position):
			closest = at.distance_to(position)
			best = at
	return best


func _ticks_to_hover() -> int:
	return Ticks.from_seconds(_random.randf_range(bedlam.hover_every.x, bedlam.hover_every.y))
