class_name CrownRules
extends ModeRules
## One crown, and a point for every second on your head. Everyone sees who has it.

enum Stage { HOME, WORN, DROPPED }

var stage: Stage = Stage.HOME
## Peer id of whoever wears it, or 0.
var wearer: int = 0
var place: Vector3 = Vector3.ZERO

var _worn: int = 0
var _ticks: int = 0


func _begin() -> void:
	place = home()


func home() -> Vector3:
	return rules.points.hills[0]


func goal() -> int:
	return rules.tuning.crown_seconds


func aim() -> String:
	return "Wear the crown for %d seconds" % goal()


func pack() -> Array:
	return [stage, wearer, place]


func follow(sent: Array) -> void:
	stage = sent[0]
	wearer = sent[1]
	place = sent[2]


func on_gone(id: int, at: Vector3) -> void:
	if wearer != id:
		return
	wearer = 0
	var floor_here := rules.floor_below(at)
	if not floor_here.is_finite():
		_go_home()
		return
	stage = Stage.DROPPED
	place = floor_here
	_ticks = Ticks.from_seconds(rules.tuning.crown_return_time)
	rules.news.emit("%s lost the crown" % Net.name_of(id))


func host_tick(players: Dictionary[int, Player]) -> void:
	if stage == Stage.WORN:
		_worn += 1
		if _worn % Ticks.RATE == 0 and Net.roster.has(wearer):
			rules.add_score(wearer, 1)
		return
	if stage == Stage.DROPPED:
		_ticks -= 1
		if _ticks <= 0:
			_go_home()
	var best := rules.tuning.crown_reach
	for id: int in players:
		var at := players[id].motor.data.position
		if players[id].health.is_alive() and Net.roster.has(id) and is_near(at, place, best):
			best = Vector2(at.x - place.x, at.z - place.z).length()
			wearer = id
	if wearer:
		stage = Stage.WORN
		_worn = 0
		rules.news.emit("%s has the crown" % Net.name_of(wearer))


func _go_home() -> void:
	stage = Stage.HOME
	place = home()
	rules.news.emit("The crown is back")
