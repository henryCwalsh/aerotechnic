class_name CoreRun
extends RefCounted
## The core of Core Run: who has it, where it flies, and when it is a goal. The
## host decides. The others follow() what comes with every snapshot.

## Everyone goes back to their spawns, and the core comes down in the middle.
signal kickoff
signal scored(by: int, team: int, points: int, own_goal: bool)
signal news(text: String)

## WAITING: comes down in the middle. SCORED: everyone celebrates.
enum Stage { WAITING, LOOSE, CARRIED, SCORED }

const LOST_BELOW: float = -3.0
## How much of a carrier's body may stick out of the hoop.
const BODY_SPARE: float = 0.3
## Where the core is held, above the feet.
const CHEST: float = 1.1
## A thrower's own picture goes over to the host's this fast.
const BLEND: float = 9.0

var tuning: CoreTuning = preload("res://tuning/core.tres")
var points: MatchPoints
## By the team that defends it.
var hoops: Dictionary[int, CoreHoop] = {}

# Everything below is sent to the others.
var stage: int = Stage.WAITING
## Peer id of the carrier, or 0.
var holder: int = 0
var position: Vector3 = Vector3.ZERO
## Until the core is down, or until the next kickoff.
var ticks_left: int = 0
## True if everybody waits for this one.
var is_kickoff: bool = false
## The latest goal: who, for which team, and how much it was worth.
var scorer: int = 0
var scoring_team: int = 0
var goal_points: int = 0

## Where it was a tick ago, for a smooth picture.
var previous_position: Vector3 = Vector3.ZERO

# Host only.
var _ball: CoreBall = CoreBall.new()
var _touched_by: int = 0
var _waits: Dictionary[int, int] = {}  # Peer id to ticks until they may catch it.
var _alone_ticks: int = 0
var _carrier_was: Vector3
var _health_was: float = 0.0
var _hurt: Array[Vector2] = []  # Damage taken lately, as (ticks left, amount).

# On the computer of whoever threw it.
var _guess: CoreBall = null
var _guess_was: Vector3
var _guess_ticks: int = 0
var _error: Vector3 = Vector3.ZERO


func start(new_points: MatchPoints) -> void:
	points = new_points
	hoops.clear()
	for hoop: Node in points.get_tree().get_nodes_in_group(&"core_hoops"):
		hoops[(hoop as CoreHoop).team] = hoop as CoreHoop
	holder = 0
	scorer = 0
	scoring_team = 0
	goal_points = 0
	_touched_by = 0
	_guess = null
	_error = Vector3.ZERO
	_waits.clear()
	_send_down(tuning.kickoff_time, true)


func pack() -> Array:
	return [stage, holder, position, ticks_left, is_kickoff, scorer, scoring_team, goal_points]


## Between two snapshots.
func follow(a: Array, b: Array, share: float) -> void:
	previous_position = position
	stage = a[0]
	holder = a[1]
	var from: Vector3 = a[2]
	var to: Vector3 = b[2]
	position = from.lerp(to, share) if b[0] == stage and from.distance_to(to) < 6.0 else from
	if previous_position.distance_to(position) > 6.0:
		previous_position = position
	ticks_left = a[3]
	is_kickoff = a[4]
	scorer = a[5]
	scoring_team = a[6]
	goal_points = a[7]


## Nobody gets hurt while a goal is celebrated.
func is_peaceful() -> bool:
	return stage == Stage.SCORED


## How long a player who appears now has to stand still.
func ticks_to_wait() -> int:
	return ticks_left if stage == Stage.WAITING and is_kickoff else 0


## Red's own hoop is where blue scores.
func hoop_to_score_in(team: int) -> CoreHoop:
	return hoops.get(3 - team)


# --- What this screen shows ---

## True while the core is on its own, not in someone's hands.
func is_loose() -> bool:
	return _guess != null or stage != Stage.CARRIED


## Where a core on its own is right now, between two ticks.
func shown_place() -> Vector3:
	var share := Engine.get_physics_interpolation_fraction()
	if _guess:
		return _guess_was.lerp(_guess.position, share)
	return previous_position.lerp(position, share) + _error


## The local player just threw it. Shown at once, without asking the host.
func guess_throw(from: Vector3, velocity: Vector3) -> void:
	_guess = CoreBall.new()
	_guess.throw(from, velocity, tuning.straight_time)
	_guess_was = from
	_guess_ticks = Ticks.from_seconds(1.0)


## Runs every tick on the other computers, after follow().
func tick_guess(own_id: int) -> void:
	_error *= exp(-BLEND * Ticks.DELTA)
	if _guess == null:
		return
	_guess_was = _guess.position
	_guess.tick(points.get_world_3d().direct_space_state, tuning)
	_guess_ticks -= 1
	if stage != Stage.CARRIED or holder != own_id:
		_error = _guess.position - position if stage == Stage.LOOSE else Vector3.ZERO
		_guess = null
	elif _guess_ticks <= 0:
		_guess = null  # The host did not see it that way.


# --- Host ---

func host_tick(players: Dictionary[int, Player]) -> void:
	previous_position = position
	for id: int in _waits.keys():
		_waits[id] -= 1
		if _waits[id] <= 0:
			_waits.erase(id)
	match stage:
		Stage.WAITING:
			_come_down()
		Stage.LOOSE:
			_fly(players)
		Stage.CARRIED:
			_follow_carrier(players)
		Stage.SCORED:
			position += _ball.velocity * Ticks.DELTA
			ticks_left -= 1
			if ticks_left <= 0:
				_send_down(tuning.kickoff_time, true)
				kickoff.emit()


## The carrier pressed fire.
func on_thrown(from: Vector3, velocity: Vector3, id: int) -> void:
	if stage != Stage.CARRIED or holder != id:
		return
	_let_loose(from, velocity, tuning.straight_time, tuning.thrower_wait)


## Whoever dies, leaves or changes sides leaves the core behind.
func on_gone(id: int, at: Vector3) -> void:
	if stage == Stage.CARRIED and holder == id:
		_let_loose(at + Vector3.UP * CHEST, Vector3.UP * tuning.drop_pop, 0.0, 0.0)


func _send_down(seconds: float, for_everyone: bool) -> void:
	stage = Stage.WAITING
	holder = 0
	is_kickoff = for_everyone
	ticks_left = Ticks.from_seconds(seconds)
	_waits.clear()
	_come_down()
	previous_position = position


## Falls faster and faster, and is down exactly when the time is up.
func _come_down() -> void:
	var total := tuning.kickoff_time if is_kickoff else tuning.kickoff_time * 0.5
	var share := 1.0 - ticks_left * Ticks.DELTA / total
	position = points.core_start + Vector3.UP * (tuning.radius + tuning.kickoff_height * (1.0 - share * share))
	ticks_left -= 1
	if ticks_left < 0:
		ticks_left = 0
		stage = Stage.LOOSE
		_alone_ticks = 0
		_ball.throw(points.core_start + Vector3.UP * (tuning.radius + 0.01), Vector3.ZERO)
		position = _ball.position


func _let_loose(from: Vector3, velocity: Vector3, straight: float, wait: float) -> void:
	_touched_by = holder
	if wait > 0.0:
		_waits[holder] = Ticks.from_seconds(wait)
	holder = 0
	stage = Stage.LOOSE
	_alone_ticks = 0
	_ball.throw(from, velocity, straight)
	position = from
	previous_position = from


func _fly(players: Dictionary[int, Player]) -> void:
	var before := _ball.position
	_ball.tick(points.get_world_3d().direct_space_state, tuning)
	position = _ball.position
	for team: int in hoops:
		if hoops[team].is_passed(before, position):
			_goal(3 - team, tuning.throw_points)
			return
	_alone_ticks += 1
	if position.y < LOST_BELOW or _alone_ticks > Ticks.from_seconds(tuning.lost_time):
		news.emit("The core is back in the middle")
		_send_down(tuning.kickoff_time * 0.5, false)
		return
	var catcher := _nearest(players, before, position)
	if catcher:
		_catch(catcher, players[catcher])


## Whoever is closest to the way of the core, or 0 if nobody reaches it.
func _nearest(players: Dictionary[int, Player], from: Vector3, to: Vector3) -> int:
	var best := 0
	var closest := tuning.reach
	for id: int in players:
		var player := players[id]
		if _waits.has(id) or not player.health.is_alive() or not player.collision_layer:
			continue
		var feet := player.motor.data.position
		var pair := Geometry3D.get_closest_points_between_segments(from, to + Vector3.UP * 0.001,
				feet + Vector3.UP * 0.3, feet + Vector3.UP * maxf(0.5, player.motor.data.body_height - 0.2))
		var distance := pair[0].distance_to(pair[1])
		if distance < closest and _sees(pair[1], pair[0]):
			closest = distance
			best = id
	return best


## Nobody picks it up through a wall.
func _sees(from: Vector3, to: Vector3) -> bool:
	return points.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, CoreBall.WORLD_MASK)).is_empty()


func _catch(id: int, player: Player) -> void:
	var stolen := _touched_by and Net.team_of(_touched_by) != Net.team_of(id) and _ball.velocity.length() > 4.0
	stage = Stage.CARRIED
	holder = id
	_touched_by = id
	_hurt.clear()
	_health_was = player.health.current
	_carrier_was = _middle(player)
	player.weapons.take_core()
	news.emit("%s %s the core" % [Net.name_of(id), "intercepted" if stolen else "has"])


func _middle(player: Player) -> Vector3:
	return player.motor.data.position + Vector3.UP * player.motor.data.body_height * 0.5


func _follow_carrier(players: Dictionary[int, Player]) -> void:
	var player: Player = players.get(holder)
	if player == null:
		_let_loose(position, Vector3.ZERO, 0.0, 0.0)
		return
	var now := _middle(player)
	position = now
	if not player.health.is_alive():
		on_gone(holder, player.motor.data.position)
		return
	var team := Net.team_of(holder)
	var hoop := hoop_to_score_in(team)
	if hoop and hoop.is_passed(_carrier_was, now, BODY_SPARE):
		player.weapons.lose_core()
		_goal(team, tuning.carry_points)
		return
	_carrier_was = now
	if _is_knocked_loose(player.health.current):
		var id := holder
		var move := player.motor.data.velocity
		player.weapons.lose_core()
		_let_loose(now, move * 0.3 + Vector3.UP * tuning.drop_pop, 0.0, tuning.loser_wait)
		news.emit("%s lost the core" % Net.name_of(id))


## Adds up the damage of the last moments.
func _is_knocked_loose(health: float) -> bool:
	if health < _health_was:
		_hurt.append(Vector2(Ticks.from_seconds(tuning.drop_window), _health_was - health))
	_health_was = health
	var sum := 0.0
	for i: int in range(_hurt.size() - 1, -1, -1):
		_hurt[i].x -= 1.0
		if _hurt[i].x <= 0.0:
			_hurt.remove_at(i)
		else:
			sum += _hurt[i].y
	return sum >= tuning.drop_damage


func _goal(team: int, worth: int) -> void:
	stage = Stage.SCORED
	holder = 0
	scorer = _touched_by
	scoring_team = team
	goal_points = worth
	ticks_left = Ticks.from_seconds(tuning.goal_time)
	_ball.velocity = Vector3.ZERO
	scored.emit(scorer, team, worth, Net.team_of(scorer) == 3 - team)
