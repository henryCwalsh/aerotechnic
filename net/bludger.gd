class_name Bludger
extends CoreRun
## One bludger of Bedlam. In the hands and when thrown it is like the core of
## Core Run. Left alone it takes off much sooner. Thrown, it hurts the other side
## instead of being caught by them, as long as it is fast.

const CAUSE: StringName = &"bludger"

var bedlam: BedlamTuning
## Where it comes down, from the middle of the map.
var offset: Vector3 = Vector3.ZERO
## Every ball flies through the same one. Bedlam builds it.
var air: FlightMap

## Sent to the others.
var _in_air: bool = false
## Not seen by the others: whoever it hit, until it is slow or caught.
var _thrown: bool = false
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
	_thrown = false
	super(seconds, for_everyone)


func _let_loose(from: Vector3, velocity: Vector3, straight: float, wait: float) -> void:
	_rest_ticks = Ticks.from_seconds(bedlam.bludger_rest)
	super(from, velocity, straight, wait)
	_thrown = false


func on_thrown(from: Vector3, velocity: Vector3, id: int) -> void:
	var was_held := stage == Stage.CARRIED and holder == id
	super(from, velocity, id)
	_thrown = was_held


## The grapple is for everyone here, whatever the setting for Core Run says.
func place_to_grapple() -> Vector3:
	return position if stage == Stage.LOOSE else Vector3.INF


func on_hooked(id: int) -> void:
	can_grapple = true
	_thrown = false
	super(id)


func _fly(players: Dictionary[int, Player]) -> void:
	_thrown = _thrown and not _flight.flying and _ball.velocity.length() >= bedlam.hit_speed
	var before := _ball.position
	super(players)
	if stage == Stage.LOOSE and _thrown:
		_hit_someone(players, before)


## Whoever of the other side is closest to the way it took.
func _hit_someone(players: Dictionary[int, Player], from: Vector3) -> void:
	var hit: Player = null
	var closest := bedlam.hit_reach
	for id: int in players:
		if not _is_target(id, players[id]):
			continue
		var pair := _between(players[id], from, position)
		var distance := pair[0].distance_to(pair[1])
		if distance < closest and _sees(pair[1], pair[0]):
			closest = distance
			hit = players[id]
	if hit == null:
		return
	_thrown = false
	var back := MovementMotor.flatten(_ball.velocity) * -bedlam.hit_bounce
	_ball.throw(_ball.position, back + Vector3.UP * tuning.drop_pop)
	_receiver = 0
	_pass_ticks = 0
	var acting := HealthComponent.acting
	HealthComponent.acting = players[_touched_by].health if players.has(_touched_by) else null
	HealthComponent.cause = CAUSE
	Net.match_.hit_by(_touched_by, hit.health, bedlam.hit_damage)
	HealthComponent.cause = &""
	HealthComponent.acting = acting


func _is_target(id: int, player: Player) -> bool:
	return player.health.is_alive() and player.collision_layer and Net.team_of(id) != Net.team_of(_touched_by)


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
		if not players[id].weapons.has_core() and not (_thrown and _is_target(id, players[id])):
			free[id] = players[id]
	return super(free, from, to)
