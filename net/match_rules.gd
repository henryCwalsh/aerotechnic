class_name MatchRules
extends RefCounted
## The game modes: scores, the clock, hills and flags. CoreRun has the core, and
## Bedlam the bludgers and the snitch. The modes after that are in net/modes. The host decides all of
## it. Everybody else gets pack() whenever something changed and only shows it.

## Something worth telling everyone, such as a flag that was taken.
signal news(text: String)
## The result has been shown long enough.
signal finished

enum Mode { FREE_FOR_ALL, TEAM_FIGHT, HILL, FLAGS, CORE, BEDLAM, BOMB, ZONES, TAGS, CROWN, ARSENAL, OUTBREAK }
enum FlagState { HOME, CARRIED, DROPPED }

## The number in this list is sent to the others, and is the same as in Mode. New ones go to the
## end. Maps says by the key where each can be played.
const MODES: Array[Dictionary] = [
	{"key": &"free", "name": "Free for all", "teams": false, "about": "Everyone against everyone"},
	{"key": &"teams", "name": "Team fight", "teams": true, "about": "Red against blue, every kill counts"},
	{"key": &"hill", "name": "King of the hill", "teams": false, "about": "Stand on the hill alone to score. It moves"},
	{"key": &"flags", "name": "Capture the flag", "teams": true, "about": "Bring their flag home while yours is there"},
	{"key": &"core", "name": "Core Run", "teams": true, "about": "Throw the core through their ring for 1, carry it through for 2"},
	{"key": &"bedlam", "name": "Bedlam", "teams": true, "about": "No weapons, only bludgers. Score, hit people, or catch the snitch to win"},
	{"key": &"bomb", "name": "Bomb defusal", "teams": true, "about": "Slow and careful, one life a round. Blow up A or B, or stop them"},
	{"key": &"zones", "name": "Zones", "teams": true, "about": "Take three zones and hold them. Each is a point a second"},
	{"key": &"tags", "name": "Dog tags", "teams": true, "about": "A kill only counts once you pick up the tag"},
	{"key": &"crown", "name": "Crown", "teams": false, "about": "Wear the crown to score. Everyone sees you"},
	{"key": &"arsenal", "name": "Arsenal", "teams": false, "about": "Every few kills the next weapon. The pen wins"},
	{"key": &"outbreak", "name": "Outbreak", "teams": true, "about": "One is infected, and whoever they cut joins them",
		"sides": ["", "Survivors", "Infected"]},
]
const TEAM_NAMES: Array[String] = ["", "Red", "Blue"]
const TEAM_COLORS: Array[Color] = [Color(0.62, 0.64, 0.68), Color(0.84, 0.30, 0.24), Color(0.26, 0.50, 0.86)]
const CONTESTED: int = -1
## A flag that lands below this is out of reach.
const LOST_BELOW: float = -3.0

var mode: Mode = Mode.FREE_FOR_ALL
var tuning: MatchTuning = preload("res://tuning/match.tres")
var points: MatchPoints
var core: CoreRun = CoreRun.new()
var bedlam: Bedlam = Bedlam.new()
var bomb: BombRun = BombRun.new()
## The rules of the modes in net/modes, or nothing.
var extra: ModeRules

# Everything below is sent to the others.
var over: bool = false
var seconds_left: int = 0
var winner: String = ""
var winner_team: int = 0
## By team number. The first is not used.
var team_scores: Array[int] = [0, 0, 0]
var hill: int = 0
var hill_seconds: int = 0
## Peer id of whoever holds the hill, 0 for nobody, or CONTESTED.
var hill_owner: int = 0
## By team number: [FlagState, peer id of the carrier, where it lies].
var flags: Array[Array] = [[], [0, 0, Vector3.ZERO], [0, 0, Vector3.ZERO]]

# Host only.
var _ticks_left: int = 0
var _hill_ticks: int = 0
var _held: Dictionary[int, int] = {}
var _flag_ticks: Array[int] = [0, 0, 0]


func _init() -> void:
	core.news.connect(func(text: String) -> void: news.emit(text))
	core.scored.connect(_on_core_goal)
	bedlam.news.connect(func(text: String) -> void: news.emit(text))
	bedlam.scored.connect(_on_core_goal)
	bedlam.snitch_caught.connect(_on_snitch_caught)
	bomb.news.connect(func(text: String) -> void: news.emit(text))
	bomb.round_won.connect(func(team: int) -> void: add_team_score(team))
	bomb.credit.connect(add_score)
	bomb.restarted.connect(func() -> void: team_scores = [0, 0, 0])


## The name that Maps knows a mode by.
static func key_of(of_mode: int) -> StringName:
	return MODES[of_mode].key


## Every ball that can be carried or caught in this mode.
func balls() -> Array[CoreRun]:
	if mode == Mode.BEDLAM:
		return bedlam.balls
	return [core] if mode == Mode.CORE else []


func pack_balls() -> Array:
	return core.pack() if mode == Mode.CORE else bedlam.pack() if mode == Mode.BEDLAM else []


## Between two snapshots.
func follow_balls(a: Array, b: Array, share: float, own_id: int) -> void:
	if mode == Mode.CORE:
		core.follow(a, b, share)
	elif mode == Mode.BEDLAM:
		bedlam.follow(a, b, share)
	for ball: CoreRun in balls():
		ball.tick_guess(own_id)


## How long a player who appears now has to stand still.
func ticks_to_wait() -> int:
	if mode == Mode.BOMB:
		return bomb.ticks_to_wait()
	return balls()[0].ticks_to_wait() if balls() else 0


## Where the grapple could take each ball, or INF.
func places_to_grapple() -> PackedVector3Array:
	var places: PackedVector3Array = []
	for ball: CoreRun in balls():
		places.append(ball.place_to_grapple())
	return places


## Everyone who can throw says so here, and whoever has a ball lets go of it.
func on_thrown(from: Vector3, velocity: Vector3, id: int) -> void:
	for ball: CoreRun in balls():
		ball.on_thrown(from, velocity, id)


func on_hooked(id: int, hook: Vector3) -> void:
	var ball := _nearest_loose(hook)
	if ball:
		ball.on_hooked(id)


## The same on the computer of whoever did it, before the host says so.
func guess_throw(from: Vector3, velocity: Vector3, id: int) -> void:
	if mode == Mode.CORE:
		core.guess_throw(from, velocity)
		return
	for ball: CoreRun in balls():
		if ball.stage == CoreRun.Stage.CARRIED and ball.holder == id and not ball.is_loose():
			ball.guess_throw(from, velocity)


func guess_haul(player: Player) -> void:
	var ball := _nearest_loose(player.abilities.data.harpoon_position)
	if ball:
		ball.guess_haul(player)


func _nearest_loose(to: Vector3) -> CoreRun:
	var best: CoreRun = null
	for ball: CoreRun in balls():
		var place := ball.place_to_grapple()
		if place.is_finite() and (best == null or place.distance_to(to) < best.position.distance_to(to)):
			best = ball
	return best


## Nobody gets hurt after the match, or while a goal is celebrated.
func is_peaceful() -> bool:
	return over or (mode == Mode.CORE and core.is_peaceful())


func has_teams() -> bool:
	return MODES[mode].teams


func team_name(team: int) -> String:
	return MODES[mode].get("sides", TEAM_NAMES)[team]


func goal() -> int:
	match mode:
		Mode.TEAM_FIGHT: return tuning.team_kills
		Mode.HILL: return tuning.hill_seconds
		Mode.FLAGS: return tuning.flag_captures
		Mode.CORE: return tuning.core_points
		Mode.BEDLAM: return tuning.bedlam_points
		Mode.BOMB: return tuning.bomb_rounds
	if extra:
		return extra.goal()
	return tuning.free_for_all_kills


## False while whoever dies has to wait for the next round.
func comes_back() -> bool:
	return mode != Mode.BOMB or over or bomb.comes_back()


func hill_place() -> Vector3:
	return points.hills[hill % points.hills.size()]


func start(new_mode: Mode, new_points: MatchPoints) -> void:
	mode = new_mode
	points = new_points
	over = false
	winner = ""
	winner_team = 0
	team_scores = [0, 0, 0]
	extra = ModeRules.of(mode)
	if extra:
		extra.start(self)
	var time := extra.match_time() if extra else tuning.match_time
	_ticks_left = Ticks.from_seconds(time)
	seconds_left = ceili(time)
	hill = 0
	hill_owner = 0
	_hill_ticks = Ticks.from_seconds(tuning.hill_time)
	hill_seconds = ceili(tuning.hill_time)
	_held.clear()
	for team: int in [1, 2]:
		flags[team] = [FlagState.HOME, 0, points.flag(team)]
	if mode == Mode.CORE:
		core.start(points)
	elif mode == Mode.BEDLAM:
		bedlam.start(points)
	elif mode == Mode.BOMB:
		bomb.start(points, tuning)
		seconds_left = bomb.seconds_left()


func pack() -> Array:
	return [over, seconds_left, winner, winner_team, team_scores, hill, hill_seconds, hill_owner, flags, balls()[0].pack_help() if balls() else [], core.pack_route() if mode == Mode.CORE else [], extra.pack() if extra else bomb.pack() if mode == Mode.BOMB else []]


func follow(sent: Array) -> void:
	over = sent[0]
	seconds_left = sent[1]
	winner = sent[2]
	winner_team = sent[3]
	team_scores.assign(sent[4])
	hill = sent[5]
	hill_seconds = sent[6]
	hill_owner = sent[7]
	flags.assign(sent[8])
	if sent[9]:
		for ball: CoreRun in balls():
			ball.follow_help(sent[9])
	if sent[10]:
		core.follow_route(sent[10])
	if extra and sent[11]:
		extra.follow(sent[11])
	elif sent[11]:
		bomb.follow(sent[11], tuning)


# --- Host ---

func host_tick(players: Dictionary[int, Player]) -> void:
	if mode == Mode.BOMB and not over:
		bomb.host_tick(players)  # It has a clock for every round.
		if not over:
			seconds_left = bomb.seconds_left()
		return
	if over or Net.roster.size() > 1:
		_ticks_left -= 1
	seconds_left = maxi(0, ceili(_ticks_left * Ticks.DELTA))
	if over:
		if _ticks_left == 0:
			finished.emit()
		return
	if mode == Mode.HILL:
		_run_hill(players)
	elif mode == Mode.FLAGS:
		_run_flags(players)
	elif mode == Mode.CORE:
		core.host_tick(players)
	elif mode == Mode.BEDLAM:
		bedlam.host_tick(players)
	elif extra:
		extra.host_tick(players)
	if _ticks_left <= 0 and not over and not (extra and extra.on_time_up()):
		_end()


func on_kill(killer: int, victim: int, killed_with: String = "") -> void:
	if over or killer == victim or not Net.roster.has(killer):
		return
	if mode == Mode.FREE_FOR_ALL:
		add_score(killer, 1)
	elif mode == Mode.TEAM_FIGHT:
		add_score(killer, 1)
		add_team_score(Net.team_of(killer))
	elif extra:
		extra.on_kill(killer, victim, killed_with)
	elif mode == Mode.BOMB and not bomb.practice:
		add_score(killer, 1)


## Before the player is anywhere else.
func on_gone(id: int, at: Vector3) -> void:
	for ball: CoreRun in balls():
		ball.on_gone(id, at)
	if extra:
		extra.on_gone(id, at)
	if mode == Mode.BOMB:
		bomb.on_gone(id, at)
	if mode != Mode.FLAGS:
		return
	for team: int in [1, 2]:
		if flags[team][0] == FlagState.CARRIED and flags[team][1] == id:
			_drop(team, at)


func add_score(id: int, amount: int) -> void:
	Net.roster[id].score += amount
	Net.share_roster_soon()
	if not has_teams() and Net.roster[id].score >= goal():
		_end()


func _on_core_goal(by: int, team: int, worth: int, own_goal: bool) -> void:
	if Net.roster.has(by) and not own_goal:
		Net.roster[by].earned += AbilityShop.GOAL
		add_score(by, worth)
	add_team_score(team, worth)


## Whatever the score is.
func _on_snitch_caught(by: int) -> void:
	if over:
		return
	var team := Net.team_of(by)
	news.emit("%s caught the snitch" % Net.name_of(by))
	Net.roster[by].earned += AbilityShop.GOAL
	Net.share_roster_soon()
	end_with(team)


## This team has won, whatever the score is.
func end_with(team: int) -> void:
	_end()
	winner_team = team
	winner = team_name(team)


func add_team_score(team: int, amount: int = 1) -> void:
	team_scores[team] += amount
	if team_scores[team] >= goal():
		_end()


func _end() -> void:
	over = true
	_ticks_left = Ticks.from_seconds(tuning.result_time)
	seconds_left = ceili(tuning.result_time)
	if has_teams():
		if team_scores[1] != team_scores[2]:
			winner_team = 1 if team_scores[1] > team_scores[2] else 2
			winner = team_name(winner_team)
		return
	var best := 0
	for entry: Dictionary in Net.roster.values():
		best = maxi(best, entry.score)
	var leaders := Net.roster.values().filter(func(entry: Dictionary) -> bool: return entry.score == best)
	if best > 0 and leaders.size() == 1:
		winner = leaders[0].name


func _run_hill(players: Dictionary[int, Player]) -> void:
	_hill_ticks -= 1
	if _hill_ticks <= 0:
		_hill_ticks = Ticks.from_seconds(tuning.hill_time)
		hill = (hill + 1) % points.hills.size()
		news.emit("The hill has moved")
	hill_seconds = ceili(_hill_ticks * Ticks.DELTA)
	var inside: Array[int] = []
	for id: int in players:
		if players[id].health.is_alive() and is_on_hill(players[id].motor.data.position):
			inside.append(id)
	hill_owner = 0 if inside.is_empty() else inside[0] if inside.size() == 1 else CONTESTED
	if hill_owner > 0:
		_held[hill_owner] = _held.get(hill_owner, 0) + 1
		if _held[hill_owner] % Ticks.RATE == 0 and Net.roster.has(hill_owner):
			add_score(hill_owner, 1)


func is_on_hill(at: Vector3) -> bool:
	var away := at - hill_place()
	return Vector2(away.x, away.z).length() <= tuning.hill_radius and away.y > -0.5 and away.y < tuning.hill_height


func _run_flags(players: Dictionary[int, Player]) -> void:
	for team: int in [1, 2]:
		var flag: Array = flags[team]
		if flag[0] == FlagState.CARRIED:
			_carry(team, players.get(flag[1]))
			continue
		if flag[0] == FlagState.DROPPED:
			_flag_ticks[team] -= 1
			if _flag_ticks[team] <= 0:
				_send_home(team, "The %s flag is back" % TEAM_NAMES[team].to_lower())
				continue
		for id: int in players:
			if not players[id].health.is_alive() or not _near(players[id].motor.data.position, flag[2]):
				continue
			if Net.team_of(id) != team:
				flags[team] = [FlagState.CARRIED, id, flag[2]]
				news.emit("%s took the %s flag" % [Net.name_of(id), TEAM_NAMES[team].to_lower()])
				break
			if flag[0] == FlagState.DROPPED:
				_send_home(team, "%s returned the %s flag" % [Net.name_of(id), TEAM_NAMES[team].to_lower()])
				break


func _carry(team: int, carrier: Player) -> void:
	var id: int = flags[team][1]
	if carrier == null:
		_send_home(team, "")
		return
	var at := carrier.motor.data.position
	if not carrier.health.is_alive():
		_drop(team, at)
		return
	var own := Net.team_of(id)
	if own == team:  # Changed sides with the flag in hand.
		_send_home(team, "")
	elif flags[own][0] == FlagState.HOME and _near(at, flags[own][2]):
		_send_home(team, "%s captured the %s flag" % [Net.name_of(id), TEAM_NAMES[team].to_lower()])
		Net.roster[id].earned += AbilityShop.GOAL
		add_score(id, 1)
		add_team_score(own)


func _near(at: Vector3, flag: Vector3) -> bool:
	var away := at - flag
	return Vector2(away.x, away.z).length() <= tuning.flag_reach and absf(away.y) < 2.0


## Where something that is let go here ends up, or INF if that is out of reach.
func floor_below(at: Vector3) -> Vector3:
	var space := points.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 60.0, MovementMotor.WORLD_MASK)
	var hit := space.intersect_ray(ray)
	return Vector3.INF if hit.is_empty() or hit.position.y < LOST_BELOW else hit.position


## Falls to the floor below.
func _drop(team: int, at: Vector3) -> void:
	var place := floor_below(at)
	if not place.is_finite():
		_send_home(team, "The %s flag is back" % TEAM_NAMES[team].to_lower())
		return
	flags[team] = [FlagState.DROPPED, 0, place]
	_flag_ticks[team] = Ticks.from_seconds(tuning.flag_return_time)
	news.emit("The %s flag was dropped" % TEAM_NAMES[team].to_lower())


func _send_home(team: int, text: String) -> void:
	flags[team] = [FlagState.HOME, 0, points.flag(team)]
	if text:
		news.emit(text)
