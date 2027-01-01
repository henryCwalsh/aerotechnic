class_name OutbreakRules
extends ModeRules
## One player is infected and only has a katana. Whoever they kill joins them.
## The survivors win if one of them is left when the time is up.

const SURVIVORS: int = 1
const INFECTED: int = 2

## Seconds until the first one is infected, and 0 from then on.
var seconds_to_first: int = 0

var _ticks: int = 0
var _begun: bool = false
var _sick: Dictionary[int, bool] = {}
var _seen: Dictionary[int, bool] = {}


func _begin() -> void:
	_ticks = Ticks.from_seconds(rules.tuning.outbreak_wait)
	seconds_to_first = ceili(rules.tuning.outbreak_wait)
	Net.forget_teams()


func match_time() -> float:
	return rules.tuning.outbreak_time + rules.tuning.outbreak_wait


func goal() -> int:
	return maxi(1, Net.roster.size())


func aim() -> String:
	return "Survive until the time is up, or infect everyone"


func pack() -> Array:
	return [seconds_to_first]


func follow(sent: Array) -> void:
	seconds_to_first = sent[0]


func host_tick(players: Dictionary[int, Player]) -> void:
	for id: int in Net.roster:
		if not _seen.has(id):
			_seen[id] = true
			if _begun:
				_sick[id] = true  # Who comes late would have it too easy.
	if not _begun and Net.roster.size() > 1:
		_ticks -= 1
		seconds_to_first = maxi(0, ceili(_ticks * Ticks.DELTA))
		if _ticks <= 0:
			_begun = true
	_put_on_teams(players)
	if not _begun:
		return
	if _count(INFECTED) == 0:
		if Net.roster.size() < 2:
			return
		var first: int = Net.roster.keys().pick_random()
		_sick[first] = true
		rules.news.emit("%s is infected" % Net.name_of(first))
		_put_on_teams(players)
	if _count(SURVIVORS) == 0:
		rules.end_with(INFECTED)


## Teams are only what someone has, so nobody can pick one.
func _put_on_teams(players: Dictionary[int, Player]) -> void:
	for id: int in Net.roster:
		var team := INFECTED if _sick.has(id) else SURVIVORS
		if Net.roster[id].team != team:
			Net.roster[id].team = team
			Net.share_roster_soon()
		if players.has(id):
			players[id].weapons.force_kit(WeaponHolder.Kit.SWORD if team == INFECTED else -1)
	rules.team_scores = [0, _count(SURVIVORS), _count(INFECTED)]


func _count(team: int) -> int:
	return Net.roster.values().filter(func(entry: Dictionary) -> bool: return entry.team == team).size()


func on_kill(killer: int, victim: int, _killed_with: String) -> void:
	if not _begun:
		return
	rules.add_score(killer, 1)
	if Net.team_of(killer) == INFECTED and Net.team_of(victim) == SURVIVORS:
		_sick[victim] = true
		Net.roster[killer].earned += rules.tuning.zone_earned
		rules.news.emit("%s is infected" % Net.name_of(victim))


func on_time_up() -> bool:
	rules.end_with(SURVIVORS if _count(SURVIVORS) else INFECTED)
	return true
