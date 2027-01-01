class_name Breach
extends RefCounted
## The rounds of Breach: one team attacks two points near the other team's home,
## then they change over. Standing on a point arms the charge there, and the
## defenders stand on it to defuse it. Somebody of the other team on the point
## stops either. The host decides. The others follow().

## The next round: everyone goes home and waits.
signal kickoff
signal news(text: String)
## The round is over. by is who defused it, or 0.
signal won(team: int)
signal armed(by: int)
signal defused(by: int)

enum Stage { WAITING, ATTACK, ARMED, DONE }
## How the round ended.
enum How { HELD, BLOWN, DEFUSED }

const SITE_NAMES: Array[String] = ["A", "B"]
## Progress is sent in this many steps, so not every tick is a message.
const STEPS: int = 20
## What was done comes undone this much faster than it was done.
const UNDO: int = 2

var tuning: MatchTuning
var points: MatchPoints

# Everything below is sent to the others.
var stage: int = Stage.WAITING
## Counts up from 1, so everyone notices a new one.
var number: int = 1
var attackers: int = 1
## Where the charge is, or -1 while there is none.
var site: int = -1
## Left of the countdown, the attack, the charge or the pause.
var seconds: int = 0
## For each point: how far arming it, or defusing it once it is armed, has come.
var progress: Array[int] = [0, 0]
## For each point: both teams are on it.
var contested: Array[bool] = [false, false]
var how: int = How.HELD
## The latest who armed it, and who defused it.
var armed_by: int = 0
var defused_by: int = 0

# Host only.
var _ticks_left: int = 0
var _work: Array[int] = [0, 0]


func start(new_points: MatchPoints, new_tuning: MatchTuning) -> void:
	points = new_points
	tuning = new_tuning
	number = 1
	attackers = 1
	_begin()


func pack() -> Array:
	return [stage, number, attackers, site, seconds, progress, contested, how, armed_by, defused_by]


func follow(sent: Array) -> void:
	stage = sent[0]
	number = sent[1]
	attackers = sent[2]
	site = sent[3]
	seconds = sent[4]
	progress.assign(sent[5])
	contested.assign(sent[6])
	how = sent[7]
	armed_by = sent[8]
	defused_by = sent[9]


func defenders() -> int:
	return 3 - attackers


## The floor in the middle of one of this round's points.
func place(index: int) -> Vector3:
	return points.sites(defenders())[index]


## How far along the work at a point is, from 0 to 1.
func share(index: int) -> float:
	return float(progress[index]) / STEPS


## Whether there is something to do at this point for a team.
func has_work(index: int, team: int) -> bool:
	if stage == Stage.ATTACK:
		return team == attackers
	return stage == Stage.ARMED and index == site and team == defenders()


func winner() -> int:
	return attackers if how == How.BLOWN else defenders()


## Nobody gets hurt between two rounds.
func is_peaceful() -> bool:
	return stage == Stage.DONE


## How long a player who appears now has to stand still.
func ticks_to_wait() -> int:
	return _ticks_left if stage == Stage.WAITING else 0


func is_on(index: int, at: Vector3) -> bool:
	var away := at - place(index)
	return Vector2(away.x, away.z).length() <= tuning.breach_radius and away.y > -0.5 and away.y < tuning.breach_height


# --- Host ---

## The attack only runs out while there is somebody to play against.
func host_tick(players: Dictionary[int, Player], clock_runs: bool) -> void:
	match stage:
		Stage.WAITING:
			_ticks_left -= 1
			if _ticks_left <= 0:
				_go_to(Stage.ATTACK, tuning.breach_attack_time)
		Stage.ATTACK:
			_attack(players, clock_runs)
		Stage.ARMED:
			_defend(players)
		Stage.DONE:
			_ticks_left -= 1
			if _ticks_left <= 0:
				number += 1
				attackers = defenders()
				_begin()
				kickoff.emit()
	seconds = maxi(0, ceili(_ticks_left * Ticks.DELTA))


func _begin() -> void:
	site = -1
	armed_by = 0
	defused_by = 0
	_forget_work()
	_go_to(Stage.WAITING, tuning.breach_countdown)


func _go_to(next: int, time: float) -> void:
	stage = next
	_ticks_left = Ticks.from_seconds(time)
	seconds = ceili(time)


func _forget_work() -> void:
	_work = [0, 0]
	progress = [0, 0]
	contested = [false, false]


func _attack(players: Dictionary[int, Player], clock_runs: bool) -> void:
	if clock_runs:
		_ticks_left = maxi(0, _ticks_left - 1)
	var busy := false
	for index: int in 2:
		var worker := _work_at(index, players, attackers, tuning.arm_time)
		busy = busy or _work[index] > 0
		if worker:
			site = index
			armed_by = worker
			_forget_work()
			_go_to(Stage.ARMED, tuning.fuse_time)
			armed.emit(worker)
			news.emit("%s armed the charge at %s" % [Net.name_of(worker), SITE_NAMES[index]])
			return
	# Whoever is at it when the time is up may still finish.
	if _ticks_left == 0 and not busy:
		_finish(How.HELD)


func _defend(players: Dictionary[int, Player]) -> void:
	var worker := _work_at(site, players, defenders(), tuning.defuse_time)
	_ticks_left -= 1
	if worker:
		defused_by = worker
		defused.emit(worker)
		news.emit("%s defused the charge" % Net.name_of(worker))
		_finish(How.DEFUSED)
	elif _ticks_left <= 0:
		_finish(How.BLOWN)


## One tick at a point. Returns who finished the work there, or 0.
func _work_at(index: int, players: Dictionary[int, Player], team: int, time: float) -> int:
	var worker := 0
	var blocked := false
	for id: int in players:
		if not players[id].health.is_alive() or not players[id].collision_layer or not is_on(index, players[id].motor.data.position):
			continue
		if Net.team_of(id) != team:
			blocked = true
		elif worker == 0:
			worker = id
	var all := Ticks.from_seconds(time)
	contested[index] = blocked and worker > 0
	if worker and not blocked:
		_work[index] += 1
	elif worker == 0:
		_work[index] = maxi(0, _work[index] - UNDO)
	progress[index] = mini(STEPS, _work[index] * STEPS / all)
	return worker if _work[index] >= all else 0


func _finish(new_how: int) -> void:
	how = new_how
	_forget_work()
	_go_to(Stage.DONE, tuning.breach_pause)
	won.emit(winner())
