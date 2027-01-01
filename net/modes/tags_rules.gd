class_name TagsRules
extends ModeRules
## Everyone who is killed drops a tag. Only tags that the other team picks up
## count. Your own team can pick it up first.

const MOST: int = 16

## Each is [number, team of whoever lost it, where it lies].
var tags: Array[Array] = []

var _ticks: Dictionary[int, int] = {}
var _next: int = 1
var _fell_at: Dictionary[int, Vector3] = {}


func goal() -> int:
	return rules.tuning.tags


func aim() -> String:
	return "Pick up their tags   %d to win" % goal()


func pack() -> Array:
	return [tags]


func follow(sent: Array) -> void:
	tags.assign(sent[0])


func on_gone(id: int, at: Vector3) -> void:
	_fell_at[id] = at


func on_kill(killer: int, victim: int, _killed_with: String) -> void:
	if not _fell_at.has(victim) or Net.team_of(killer) == Net.team_of(victim):
		return
	var floor_here := rules.floor_below(_fell_at[victim])
	if not floor_here.is_finite():
		return
	tags.append([_next, Net.team_of(victim), floor_here])
	_ticks[_next] = Ticks.from_seconds(rules.tuning.tag_time)
	_next += 1
	if tags.size() > MOST:
		_ticks.erase(tags.pop_front()[0])


func host_tick(players: Dictionary[int, Player]) -> void:
	for tag: Array in tags.duplicate():
		_ticks[tag[0]] -= 1
		var taker := 0
		for id: int in players:
			if players[id].health.is_alive() and is_near(players[id].motor.data.position, tag[2], rules.tuning.tag_reach):
				taker = id
				break
		if taker == 0 and _ticks[tag[0]] > 0:
			continue
		tags.erase(tag)
		_ticks.erase(tag[0])
		if taker == 0 or not Net.roster.has(taker):
			continue
		if Net.team_of(taker) == tag[1]:
			rules.news.emit("%s saved a tag" % Net.name_of(taker))
		else:
			rules.add_score(taker, 1)
			rules.add_team_score(Net.team_of(taker))
			if rules.over:
				return
