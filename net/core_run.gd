class_name CoreRun
extends RefCounted
## The core of Core Run: who has it, where it flies, and when it is a goal. The
## host decides. The others follow() what comes with every snapshot.

## Everyone goes back to their spawns, and the core comes down in the middle.
signal kickoff
## helper is the teammate who passed to whoever scored, or 0.
signal scored(by: int, team: int, points: int, own_goal: bool, helper: int)
## Someone caught the other team's throw.
signal stolen(by: int)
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
## Further than this between two snapshots is not a flight.
const JUMP: float = 6.0
## Looking over someone's head counts this much less against the lock-on than
## looking past them, because far throws have to go up.
const ARC_SHARE: float = 0.35
## How fast a core on a harpoon catches up with it, and what it keeps of that
## speed when it comes off.
const HAUL_CATCH_UP: float = 80.0
const HAUL_LEFT: float = 8.0
## Seconds the picture waits for the host to say that a hauled core arrived.
const HAUL_WAIT: float = 0.4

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

## Help with passing. The host's settings count for everyone, see read_help().
## How far from the core a teammate still catches a pass, or 0 for no help.
var catch_reach: float = 0.0
## Degrees off a teammate that still lock on, or 0 for no lock-on.
var lock_angle: float = 0.0
## Share of the most curve.
var curve: float = 0.0
var can_grapple: bool = false

## The places it flies to by itself, and the route after that one. Empty while it
## does not. The others get these with the rules.
var route: PackedVector3Array = []
var next_route: PackedVector3Array = []

## Where it was a tick ago, for a smooth picture.
var previous_position: Vector3 = Vector3.ZERO

# Host only.
var _ball: CoreBall = CoreBall.new()
var _flight: BallFlight = null
var _idle_ticks: int = 0
var _touched_by: int = 0
var _thrown_by: int = 0  # Who threw it since it was last caught, or 0 if it was dropped.
var _passed_by: int = 0  # The teammate _touched_by has it from, or 0.
var _hook_stole: bool = false
var _waits: Dictionary[int, int] = {}  # Peer id to ticks until they may catch it.
var _alone_ticks: int = 0
var _carrier_was: Vector3
var _health_was: float = 0.0
var _pass_ticks: int = 0  # Left of a throw that teammates catch from further away.
var _receiver: int = 0  # Who the throw bends to, or 0.
var _hooked_by: int = 0  # Whose harpoon has it, or 0.
var _hurt: Array[Vector2] = []  # Damage taken lately, as (ticks left, amount).

# On the computer of whoever threw it.
var _guess: CoreBall = null
var _guess_was: Vector3
var _guess_ticks: int = 0
var _guess_receiver: int = 0
# The same for whoever has it on their harpoon.
var _hauler: Player = null
var _haul_was: Vector3
var _haul_now: Vector3
var _haul_wait: int = 0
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
	_hauler = null
	_error = Vector3.ZERO
	_waits.clear()
	_flight = null
	if Net.is_host():
		read_help()
		_flight = _new_flight()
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
	position = from.lerp(to, share) if b[0] == stage and from.distance_to(to) < JUMP else from
	if previous_position.distance_to(position) > JUMP:
		previous_position = position
	ticks_left = a[3]
	is_kickoff = a[4]
	scorer = a[5]
	scoring_team = a[6]
	goal_points = a[7]


## Every tick, so the host can change it in the middle of a match.
func read_help() -> void:
	catch_reach = GameSettings.value(GameSettings.CATCH_REACH) if GameSettings.is_on(GameSettings.AUTO_CATCH) else 0.0
	lock_angle = GameSettings.value(GameSettings.LOCK_ANGLE) if GameSettings.is_on(GameSettings.PASS_LOCK) else 0.0
	curve = GameSettings.value(GameSettings.PASS_CURVE) / 100.0
	can_grapple = GameSettings.is_on(GameSettings.GRAPPLE_SNITCH)


func pack_help() -> Array:
	return [catch_reach, lock_angle, curve, can_grapple]


func follow_help(sent: Array) -> void:
	catch_reach = sent[0]
	lock_angle = sent[1]
	curve = sent[2]
	can_grapple = sent[3]


func pack_route() -> Array:
	return [route.duplicate(), next_route.duplicate()]


func follow_route(sent: Array) -> void:
	route = sent[0]
	next_route = sent[1]


## True while it flies around by itself.
func is_flying() -> bool:
	return stage == Stage.LOOSE and not route.is_empty()


## INF if the grapple can't take it now.
func place_to_grapple() -> Vector3:
	return position if can_grapple and stage == Stage.LOOSE else Vector3.INF


## The teammate a throw this way would bend to, or 0. The host asks while
## everyone stands where the thrower saw them.
func find_receiver(id: int, from: Vector3, direction: Vector3) -> int:
	var team := Net.team_of(id)
	direction = direction.normalized()
	if lock_angle <= 0.0 or team == 0 or absf(direction.y) > 0.99:
		return 0
	var look := Basis.looking_at(direction)
	var best := 0
	var closest := deg_to_rad(lock_angle)
	for other: int in Net.match_.players:
		var player := Net.match_.players[other]
		if other == id or Net.team_of(other) != team or not player.health.is_alive() or not player.collision_layer:
			continue
		var chest := _chest(player)
		var way := (chest - from) * look  # As seen by the thrower.
		if way.z > -0.5 or way.length() > tuning.lock_range:
			continue
		var above := atan2(way.y, -way.z)
		var off := Vector2(atan2(way.x, -way.z), above * ARC_SHARE if above < 0.0 else above).length()
		if off < closest and _sees(from, chest):
			closest = off
			best = other
	return best


func _chest(player: Player) -> Vector3:
	return player.global_position + Vector3.UP * minf(CHEST, player.motor.data.body_height * 0.65)


func _bend(ball: CoreBall, receiver: int) -> void:
	var player: Player = Net.match_.players.get(receiver)
	if player and player.health.is_alive():
		ball.steer(_chest(player), deg_to_rad(tuning.most_curve) * curve * Ticks.DELTA)


## Nobody gets hurt while a goal is celebrated.
func is_peaceful() -> bool:
	return stage == Stage.SCORED


## The floor under it at a kickoff.
func start_place() -> Vector3:
	return points.core_start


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
	if _hauler:
		return _haul_was.lerp(_haul_now, share)
	return previous_position.lerp(position, share) + _error


## The local player just threw it. Shown at once, without asking the host.
func guess_throw(from: Vector3, velocity: Vector3) -> void:
	_guess = CoreBall.new()
	_guess.throw(from, velocity, tuning.straight_time)
	_guess_was = from
	_guess_receiver = find_receiver(Net.match_.local_id, from, velocity)
	_hauler = null
	_guess_ticks = Ticks.from_seconds(1.0)


## The local player's harpoon just caught it. The host's word comes later, so
## until then the core is shown on the hook.
func guess_haul(player: Player) -> void:
	_hauler = player
	_haul_now = player.abilities.data.harpoon_position
	_haul_was = _haul_now
	_haul_wait = Ticks.from_seconds(HAUL_WAIT)
	_guess = null


func _tick_haul() -> void:
	_haul_was = _haul_now
	var on_hook := _hauler.abilities.data.harpoon == AbilityData.Harpoon.HAULING
	if not on_hook:
		_haul_wait -= 1
	if stage != Stage.LOOSE or _haul_wait <= 0:
		_error = _haul_now - position if stage == Stage.LOOSE else Vector3.ZERO
		_hauler = null
		return
	# Not closer than where it is caught, or it would fill the screen.
	var eye := _hauler.motor.eye_position()
	var way := (_hauler.abilities.data.harpoon_position if on_hook else _haul_now) - eye
	var left := way.length() if on_hook else 0.0
	_haul_now = eye + way.normalized() * maxf(left, tuning.reach)


## Runs every tick on the other computers, after follow().
func tick_guess(own_id: int) -> void:
	_error *= exp(-BLEND * Ticks.DELTA)
	if _hauler:
		_tick_haul()
	if _guess == null:
		return
	_guess_was = _guess.position
	_bend(_guess, _guess_receiver)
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
	read_help()
	_build_map()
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
	_thrown_by = id
	_pass_ticks = Ticks.from_seconds(tuning.pass_time)
	_receiver = find_receiver(id, from, velocity)


## A harpoon caught it, so it comes along. Others can still take it on the way.
func on_hooked(id: int) -> void:
	if stage != Stage.LOOSE or not can_grapple:
		return
	var steals := _is_steal(id)
	_forget_throw()
	_hook_stole = steals
	_hooked_by = id
	_touch(id)
	_waits.erase(id)


func _new_flight() -> BallFlight:
	return BallFlight.new(FlightMap.new(points.core_start), tuning.radius, tuning.fly_slowest, tuning.fly_fastest, tuning.fly_turn, randi())


func _build_map() -> void:
	if not _flight.map.ready:
		_flight.map.build(points.get_world_3d().direct_space_state)


## Whoever dies, leaves or changes sides leaves the core behind.
func on_gone(id: int, at: Vector3) -> void:
	if stage == Stage.CARRIED and holder == id:
		_let_loose(at + Vector3.UP * CHEST, Vector3.UP * tuning.drop_pop, 0.0, 0.0)


func _forget_throw() -> void:
	_idle_ticks = 0
	if _flight:
		_flight.stop()
	route = PackedVector3Array()
	next_route = PackedVector3Array()
	_pass_ticks = 0
	_receiver = 0
	_hooked_by = 0
	_hook_stole = false


## Remembers whose pass it was.
func _touch(id: int) -> void:
	if id != _touched_by:
		_passed_by = _thrown_by if _thrown_by and Net.team_of(_thrown_by) == Net.team_of(id) else 0
	_touched_by = id
	_thrown_by = 0


func _is_steal(id: int) -> bool:
	return _touched_by and Net.team_of(_touched_by) != Net.team_of(id) and _ball.velocity.length() > 4.0


func _send_down(seconds: float, for_everyone: bool) -> void:
	_forget_throw()
	_thrown_by = 0
	_passed_by = 0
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
	position = start_place() + Vector3.UP * (tuning.radius + tuning.kickoff_height * (1.0 - share * share))
	ticks_left -= 1
	if ticks_left < 0:
		ticks_left = 0
		stage = Stage.LOOSE
		_alone_ticks = 0
		_ball.throw(start_place() + Vector3.UP * (tuning.radius + 0.01), Vector3.ZERO)
		position = _ball.position


func _let_loose(from: Vector3, velocity: Vector3, straight: float, wait: float) -> void:
	_forget_throw()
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
	_pass_ticks = maxi(0, _pass_ticks - 1)
	var space := points.get_world_3d().direct_space_state
	if not _haul(players.get(_hooked_by)):
		_take_off_if_idle()
		if _flight.flying:
			_fly_by_itself(space)
		else:
			_bend(_ball, _receiver)
			_ball.tick(space, tuning)
	position = _ball.position
	for team: int in hoops:
		# Nobody scores by leaving it alone.
		if not _flight.flying and hoops[team].is_passed(before, position):
			_goal(3 - team, tuning.throw_points)
			return
	_alone_ticks += 1
	var lost := _flight.is_lost if _flight.flying else position.y < LOST_BELOW or _alone_ticks > Ticks.from_seconds(tuning.lost_time)
	if lost:
		news.emit("The core is back in the middle")
		_send_down(tuning.kickoff_time * 0.5, false)
		return
	var catcher := _nearest(players, before, position)
	if catcher:
		_catch(catcher, players[catcher])


func _take_off_if_idle() -> void:
	if _flight.flying or not _flight.map.ready:
		return
	_idle_ticks = _idle_ticks + 1 if _ball.velocity.length() < tuning.idle_speed else 0
	if _idle_ticks <= Ticks.from_seconds(tuning.idle_time) and _alone_ticks <= Ticks.from_seconds(tuning.idle_time + tuning.restless_time):
		return
	_forget_throw()
	_touched_by = 0  # Whoever takes it now did not intercept a pass.
	_flight.start(_ball.position, _ball.velocity)


func _fly_by_itself(space: PhysicsDirectSpaceState3D) -> void:
	_flight.tick(space)
	_ball.position = _flight.position
	_ball.velocity = _flight.velocity
	route = _flight.route
	next_route = _flight.next_route


## Moves the core along with the harpoon. False if it is not on one.
func _haul(player: Player) -> bool:
	if _hooked_by == 0:
		return false
	if player and player.health.is_alive() and player.abilities.data.harpoon == AbilityData.Harpoon.HAULING:
		var motion := (player.abilities.data.harpoon_position - _ball.position).limit_length(HAUL_CATCH_UP * Ticks.DELTA)
		if _sees(_ball.position, _ball.position + motion):
			_ball.throw(_ball.position + motion, motion / Ticks.DELTA)
			return true
	_hooked_by = 0
	_ball.velocity = _ball.velocity.limit_length(HAUL_LEFT)
	return false


## Whoever is closest to the way of the core, or 0 if nobody reaches it.
func _nearest(players: Dictionary[int, Player], from: Vector3, to: Vector3) -> int:
	var best := 0
	var closest := INF
	for id: int in players:
		var player := players[id]
		if _waits.has(id) or not player.health.is_alive() or not player.collision_layer:
			continue
		var pair := _between(player, from, to)
		var distance := pair[0].distance_to(pair[1])
		if distance >= tuning.reach and not _is_passed_to(id, player, distance, pair[1] - pair[0]):
			continue
		if distance < closest and _sees(pair[1], pair[0]):
			closest = distance
			best = id
	return best


## Where the way of the core and a body are closest to each other.
func _between(player: Player, from: Vector3, to: Vector3) -> PackedVector3Array:
	var feet := player.motor.data.position
	return Geometry3D.get_closest_points_between_segments(from, to + Vector3.UP * 0.001,
			feet + Vector3.UP * 0.3, feet + Vector3.UP * maxf(0.5, player.motor.data.body_height - 0.2))


## True for a teammate the pass comes near. Only once it gets no closer, so it
## is seen to arrive.
func _is_passed_to(id: int, player: Player, distance: float, way: Vector3) -> bool:
	if _pass_ticks == 0 or id == _touched_by or distance >= catch_reach or Net.team_of(id) != Net.team_of(_touched_by):
		return false
	return way.normalized().dot(_ball.velocity - player.motor.data.velocity) < 1.0


## Nobody picks it up through a wall.
func _sees(from: Vector3, to: Vector3) -> bool:
	return points.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, CoreBall.WORLD_MASK)).is_empty()


func _catch(id: int, player: Player) -> void:
	var steals := _is_steal(id) or (_hook_stole and id == _touched_by)
	_forget_throw()
	stage = Stage.CARRIED
	holder = id
	_touch(id)
	_hurt.clear()
	_health_was = player.health.current
	_carrier_was = _middle(player)
	player.weapons.take_core()
	news.emit("%s %s the core" % [Net.name_of(id), "intercepted" if steals else "has"])
	if steals:
		stolen.emit(id)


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
	scored.emit(scorer, team, worth, Net.team_of(scorer) == 3 - team, _passed_by)
