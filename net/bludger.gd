class_name Bludger
extends CoreRun
## One bludger of Bedlam. In the hands and when thrown it is like the core of
## Core Run. Left alone it takes off and flies around the map by itself.

var bedlam: BedlamTuning
## Where it comes down, from the middle of the map.
var offset: Vector3 = Vector3.ZERO
## Host only. Flies while nobody has it, see BallFlight.
var air: BallFlight

var _rest_ticks: int = 0


func start_place() -> Vector3:
	return points.core_start + offset


## The match goes on while one of them is a goal.
func is_peaceful() -> bool:
	return false


func host_tick(players: Dictionary[int, Player]) -> void:
	if stage == Stage.SCORED and ticks_left <= 1:
		# Only this one goes back to the middle.
		previous_position = position
		read_help()
		_send_down(tuning.kickoff_time * 0.5, false)
		return
	super(players)


func on_hooked(id: int) -> void:
	super(id)
	if _hooked_by == id:
		air.stop()


func _send_down(seconds: float, for_everyone: bool) -> void:
	_rest_ticks = 0
	_touched_by = 0
	if air:
		air.stop()
	super(seconds, for_everyone)


func _let_loose(from: Vector3, velocity: Vector3, straight: float, wait: float) -> void:
	_rest_ticks = Ticks.from_seconds(bedlam.bludger_rest)
	air.stop()
	super(from, velocity, straight, wait)


func _fly(players: Dictionary[int, Player]) -> void:
	if not air.flying:
		super(players)
		_rest_ticks -= 1
		if stage == Stage.LOOSE and _hooked_by == 0 and _rest_ticks <= 0:
			_take_off()
		return
	air.tick(points.get_world_3d().direct_space_state)
	var before := position
	position = air.position
	# A throw or a hook goes on from here.
	_ball.position = air.position
	_ball.velocity = air.velocity
	if air.is_lost or position.y < LOST_BELOW:
		_send_down(tuning.kickoff_time * 0.5, false)
		return
	var catcher := _nearest(players, before, position)
	if catcher:
		_catch(catcher, players[catcher])


## From here on it is nobody's, so flying through a ring is no goal.
func _take_off() -> void:
	_forget_throw()
	_touched_by = 0
	_alone_ticks = 0
	air.start(_ball.position, _ball.velocity)


func _catch(id: int, player: Player) -> void:
	air.stop()
	super(id, player)


## Nobody has two of them.
func _nearest(players: Dictionary[int, Player], from: Vector3, to: Vector3) -> int:
	var free: Dictionary[int, Player] = {}
	for id: int in players:
		if not players[id].weapons.has_core():
			free[id] = players[id]
	return super(free, from, to)


func _goal(team: int, worth: int) -> void:
	if _touched_by:
		super(team, worth)
