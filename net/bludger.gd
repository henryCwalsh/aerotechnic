class_name Bludger
extends CoreRun
## One bludger of Bedlam. In the hands and when thrown it is like the core of
## Core Run. Left alone it takes off much sooner.

var bedlam: BedlamTuning
## Where it comes down, from the middle of the map.
var offset: Vector3 = Vector3.ZERO
## Every ball flies through the same one. Bedlam builds it.
var air: FlightMap

## Sent to the others.
var _in_air: bool = false
var _rest_ticks: int = 0


func start_place() -> Vector3:
	return points.core_start + offset


## The match goes on while one of them is a goal.
func is_peaceful() -> bool:
	return false


func is_flying() -> bool:
	return stage == Stage.LOOSE and _in_air


func pack() -> Array:
	return super() + [_in_air]


func follow(a: Array, b: Array, share: float) -> void:
	super(a, b, share)
	_in_air = a[-1]


func host_tick(players: Dictionary[int, Player]) -> void:
	if stage == Stage.SCORED and ticks_left <= 1:
		# Only this one goes back to the middle.
		previous_position = position
		_send_down(tuning.kickoff_time * 0.5, false)
	else:
		super(players)
	_in_air = _flight.flying


func _new_flight() -> BallFlight:
	return BallFlight.new(air, tuning.radius, bedlam.bludger_slowest, bedlam.bludger_fastest, bedlam.bludger_turn, randi())


func _build_map() -> void:
	pass


func _send_down(seconds: float, for_everyone: bool) -> void:
	_rest_ticks = 0
	_touched_by = 0
	super(seconds, for_everyone)


func _let_loose(from: Vector3, velocity: Vector3, straight: float, wait: float) -> void:
	_rest_ticks = Ticks.from_seconds(bedlam.bludger_rest)
	super(from, velocity, straight, wait)


func _take_off_if_idle() -> void:
	_rest_ticks -= 1
	if _flight.flying or _rest_ticks > 0 or not air.ready:
		return
	_forget_throw()
	_touched_by = 0  # From here on it is nobody's.
	_flight.start(_ball.position, _ball.velocity)


## Nobody has two of them.
func _nearest(players: Dictionary[int, Player], from: Vector3, to: Vector3) -> int:
	var free: Dictionary[int, Player] = {}
	for id: int in players:
		if not players[id].weapons.has_core():
			free[id] = players[id]
	return super(free, from, to)
