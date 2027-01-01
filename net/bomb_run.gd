class_name BombRun
extends RefCounted
## The rounds of Bomb defusal. One side attacks: it has the bomb and wins by
## blowing up one of two sites, or by killing everyone. The defenders win by
## doing that first, by the clock, or by defusing the bomb. Whoever dies waits for
## the next round. The host decides. The others follow() and count the seconds
## and the progress between two messages by themselves.

signal news(text: String)
## Everyone goes back to their spawns, and stands still until the round begins.
signal new_round
signal round_won(team: int)
## A point for the list of players.
signal credit(id: int, amount: int)
## Both sides have players now, so it counts from the start.
signal restarted
## Host only: whoever is near gets hurt.
signal blast(at: Vector3)

enum Stage { FREEZE, LIVE, PLANTED, OVER }
enum Bomb { WAITING, CARRIED, DROPPED, PLANTED, EXPLODED, DEFUSED }
enum Use { NONE, PLANT, DEFUSE }
enum Why { TIME, KILLS, BLAST, DEFUSED }

const SITE_NAMES: Array[String] = ["A", "B"]
## More time before the first round, because some computers load longer.
const FIRST_EXTRA: float = 4.0
## Whoever dropped the bomb on purpose does not pick it up again at once.
const DROPPER_WAIT: float = 1.5
## New weapons are taken until this long before a round, and the host still takes
## them this long after it began, since they are under way for a moment.
const CHANGE_SPARE: float = 0.5

# Everything below is sent to the others.
var stage: int = Stage.FREEZE
var round_number: int = 1
## The team that has the bomb in this round.
var attackers: int = 1
var bomb: int = Bomb.WAITING
## Peer id of whoever has it, or 0.
var carrier: int = 0
## Where it lies.
var place: Vector3 = Vector3.ZERO
## The site it was planted at, in the order of MatchPoints.bomb_sites.
var site: int = 0
## Who plants or defuses right now, or 0.
var acting: int = 0
var winner: int = 0
var why: int = Why.TIME
## One side is empty: try everything out, nothing counts.
var practice: bool = true

## Ticks until this stage ends.
var ticks_left: int = 0
## How long acting has been at it.
var act_ticks: int = 0
var tuning: MatchTuning
var points: MatchPoints

# Host only.
var _waits: int = 0  # Ticks until _dropper may have the bomb again.
var _dropper: int = 0
var _buttons: Dictionary[int, int] = {}


func start(new_points: MatchPoints, new_tuning: MatchTuning) -> void:
	points = new_points
	tuning = new_tuning
	round_number = 1
	winner = 0
	practice = _is_one_sided()
	_buttons.clear()
	_begin_round()
	ticks_left += Ticks.from_seconds(FIRST_EXTRA)


func pack() -> Array:
	return [stage, round_number, attackers, bomb, carrier, place, site, acting, winner, why, practice, seconds_left()]


func follow(sent: Array, new_tuning: MatchTuning) -> void:
	tuning = new_tuning
	var new_stage: bool = stage != sent[0] or round_number != sent[1]
	stage = sent[0]
	round_number = sent[1]
	attackers = sent[2]
	bomb = sent[3]
	carrier = sent[4]
	place = sent[5]
	site = sent[6]
	if acting != sent[7]:
		act_ticks = 0
	acting = sent[7]
	winner = sent[8]
	why = sent[9]
	practice = sent[10]
	if new_stage or absi(ticks_left - sent[11] * Ticks.RATE) > Ticks.RATE / 2:
		ticks_left = sent[11] * Ticks.RATE


## Runs every tick on the other computers.
func client_tick() -> void:
	ticks_left = maxi(0, ticks_left - 1)
	act_ticks = act_ticks + 1 if acting else 0


func seconds_left() -> int:
	return ceili(ticks_left * Ticks.DELTA)


func comes_back() -> bool:
	return practice or stage == Stage.FREEZE


## How long a player who appears now has to stand still.
func ticks_to_wait() -> int:
	return ticks_left if stage == Stage.FREEZE else 0


## spare is in seconds: less than 0 stops early, more goes on into the round.
func may_change_weapons(spare: float = -CHANGE_SPARE) -> bool:
	if practice:
		return true
	var ticks := Ticks.from_seconds(absf(spare))
	if stage == Stage.FREEZE:
		return spare >= 0.0 or ticks_left > ticks
	return stage == Stage.LIVE and spare > 0.0 and ticks_left > Ticks.from_seconds(tuning.bomb_round_time) - ticks


func is_attacker(id: int) -> bool:
	return Net.team_of(id) == attackers


## The site under these feet, or -1.
func site_at(at: Vector3) -> int:
	for i: int in points.bomb_sites.size():
		if points.bomb_sites[i].grow(0.2).has_point(at + Vector3.UP * 0.1):
			return i
	return -1


func site_place(index: int) -> Vector3:
	var box := points.bomb_sites[index]
	return box.position + Vector3(box.size.x * 0.5, 0.0, box.size.z * 0.5)


## What holding the use key does for this player right now. Every computer works
## this out for its own player too, so nobody waits for the host to stand still.
func use_of(id: int, player: Player) -> Use:
	if not player.motor.data.grounded:
		return Use.NONE
	var at := player.motor.data.position
	if stage == Stage.LIVE and bomb == Bomb.CARRIED and carrier == id and site_at(at) >= 0:
		return Use.PLANT
	if stage == Stage.PLANTED and (practice or not is_attacker(id)) and _is_near(at):
		return Use.DEFUSE
	return Use.NONE


func use_time() -> float:
	return tuning.bomb_plant_time if stage == Stage.LIVE else tuning.bomb_defuse_time


func _is_near(at: Vector3) -> bool:
	var away := at - place
	return Vector2(away.x, away.z).length() <= tuning.bomb_reach and absf(away.y) < 1.2


static func is_using(player: Player) -> bool:
	return player.health.is_alive() and player.weapons.data.previous_buttons & InputCommand.Action.USE != 0


# --- Host ---

func host_tick(players: Dictionary[int, Player]) -> void:
	if practice != _is_one_sided():
		practice = not practice
		if not practice:
			news.emit("Both sides are here. The first round begins")
			round_number = 1
			restarted.emit()
			_begin_round()
			new_round.emit()
			return
	ticks_left = maxi(0, ticks_left - 1) if stage != Stage.LIVE or not practice else ticks_left
	_waits = maxi(0, _waits - 1)
	match stage:
		Stage.FREEZE:
			_give_bomb(players)
			if ticks_left == 0:
				stage = Stage.LIVE
				ticks_left = Ticks.from_seconds(tuning.bomb_round_time)
		Stage.LIVE:
			_move_bomb(players)
			_use(players)
			if stage == Stage.LIVE:
				_check_round(players)
		Stage.PLANTED:
			_use(players)
			if stage == Stage.PLANTED and ticks_left == 0:
				bomb = Bomb.EXPLODED
				acting = 0
				_win(attackers, Why.BLAST)
				blast.emit(place)
			elif stage == Stage.PLANTED:
				_check_round(players)
		Stage.OVER:
			if ticks_left == 0:
				if not practice:
					round_number += 1
				_begin_round()
				if round_number == tuning.bomb_swap_after + 1:
					news.emit("The teams change sides")
				new_round.emit()
	for id: int in players:
		_buttons[id] = players[id].weapons.data.previous_buttons


## Whoever dies, leaves or changes sides leaves the bomb behind.
func on_gone(id: int, at: Vector3) -> void:
	if acting == id:
		acting = 0
		act_ticks = 0
	if bomb == Bomb.CARRIED and carrier == id:
		_drop(at)


func _is_one_sided() -> bool:
	var sides := [0, 0, 0]
	for entry: Dictionary in Net.roster.values():
		sides[entry.team] += 1
	return sides[1] == 0 or sides[2] == 0


func _begin_round() -> void:
	stage = Stage.FREEZE
	ticks_left = Ticks.from_seconds(tuning.bomb_freeze_time)
	attackers = 1 if round_number <= tuning.bomb_swap_after else 2
	if practice:
		# Whoever is alone tries out both sides: first with the bomb, and then without.
		attackers = Net.team_of(Net.roster.keys()[0]) if not Net.roster.is_empty() else 1
	bomb = Bomb.WAITING
	carrier = 0
	acting = 0
	act_ticks = 0
	_dropper = 0


func _give_bomb(players: Dictionary[int, Player]) -> void:
	if bomb == Bomb.CARRIED:
		return
	# Late, so that whoever loads slowly can get it too.
	if ticks_left > Ticks.from_seconds(tuning.bomb_freeze_time * 0.6):
		return
	var able := players.keys().filter(func(id: int) -> bool: return is_attacker(id) and players[id].health.is_alive())
	if able.is_empty():
		return
	bomb = Bomb.CARRIED
	carrier = able.pick_random()


func _move_bomb(players: Dictionary[int, Player]) -> void:
	if bomb == Bomb.WAITING:
		bomb = Bomb.DROPPED  # Nobody was there to take it.
		place = points.home_spawns(1)[0]
	if bomb == Bomb.CARRIED:
		var player: Player = players.get(carrier)
		if player == null:
			_drop(place)
			return
		place = player.motor.data.position
		if not player.health.is_alive():
			_drop(place)
		elif player.weapons.data.previous_buttons & ~_buttons.get(carrier, 0) & InputCommand.Action.HEAL:
			_dropper = carrier
			_waits = Ticks.from_seconds(DROPPER_WAIT)
			_drop(place)
		return
	for id: int in players:
		if is_attacker(id) and players[id].health.is_alive() and (id != _dropper or _waits == 0) and _is_near(players[id].motor.data.position):
			bomb = Bomb.CARRIED
			carrier = id
			return


## Falls to the floor below.
func _drop(at: Vector3) -> void:
	var hit := points.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 0.5, at + Vector3.DOWN * 30.0, MovementMotor.WORLD_MASK))
	bomb = Bomb.DROPPED
	place = hit.position if hit else points.home_spawns(1)[0]
	carrier = 0


## Only one at a time, and letting go starts it from the beginning.
func _use(players: Dictionary[int, Player]) -> void:
	if acting and not _still_uses(acting, players):
		acting = 0
		act_ticks = 0
	if acting == 0:
		for id: int in players:
			if _still_uses(id, players):
				acting = id
				act_ticks = 0
				break
	if acting == 0:
		return
	act_ticks += 1
	if act_ticks < Ticks.from_seconds(use_time()):
		return
	var id := acting
	acting = 0
	act_ticks = 0
	if stage == Stage.LIVE:
		stage = Stage.PLANTED
		bomb = Bomb.PLANTED
		carrier = 0
		place = players[id].motor.data.position
		site = maxi(0, site_at(place))
		ticks_left = Ticks.from_seconds(tuning.bomb_time)
		news.emit("The bomb is down at %s" % SITE_NAMES[site])
		if not practice:
			credit.emit(id, 1)
		return
	bomb = Bomb.DEFUSED
	if not practice:
		credit.emit(id, 2)
	_win(3 - attackers, Why.DEFUSED)


func _still_uses(id: int, players: Dictionary[int, Player]) -> bool:
	var player: Player = players.get(id)
	return player != null and is_using(player) and use_of(id, player) != Use.NONE


func _check_round(players: Dictionary[int, Player]) -> void:
	if practice:
		return
	var here := [0, 0, 0]
	var alive := [0, 0, 0]
	for id: int in players:
		here[Net.team_of(id)] += 1
		if players[id].health.is_alive():
			alive[Net.team_of(id)] += 1
	var defenders := 3 - attackers
	if here[defenders] and alive[defenders] == 0:
		_win(attackers, Why.KILLS)
	elif stage == Stage.LIVE and here[attackers] and alive[attackers] == 0:
		_win(defenders, Why.KILLS)
	elif stage == Stage.LIVE and ticks_left == 0:
		_win(defenders, Why.TIME)


func _win(team: int, reason: int) -> void:
	stage = Stage.OVER
	winner = team
	why = reason
	acting = 0
	act_ticks = 0
	ticks_left = Ticks.from_seconds(tuning.bomb_after_time)
	if not practice:
		round_won.emit(team)
