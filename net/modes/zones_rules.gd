class_name ZonesRules
extends ModeRules
## Three zones. A team that stands in one alone takes it, and every zone a team
## has is worth a point each second.

const NAMES: Array[String] = ["A", "B", "C"]
## Steps that taking a zone is sent in, so the others are not told every tick.
const STEPS: int = 12

## Team that has each zone, or 0.
var owners: Array[int] = [0, 0, 0]
## Team that is taking it, or 0, and how far it is in STEPS.
var takers: Array[int] = [0, 0, 0]
var steps: Array[int] = [0, 0, 0]
## Both teams are inside.
var contested: Array[bool] = [false, false, false]

var _ticks: Array[int] = [0, 0, 0]
var _until_points: int = Ticks.RATE


func places() -> Array[Vector3]:
	return rules.points.zones if rules.points.zones.size() == 3 else rules.points.hills.slice(0, 3)


func goal() -> int:
	return rules.tuning.zone_points


func aim() -> String:
	return "Hold the zones   %d to win" % goal()


func pack() -> Array:
	return [owners, takers, steps, contested]


func follow(sent: Array) -> void:
	owners.assign(sent[0])
	takers.assign(sent[1])
	steps.assign(sent[2])
	contested.assign(sent[3])


func is_inside(at: Vector3, zone: int) -> bool:
	return is_near(at, places()[zone], rules.tuning.zone_radius, rules.tuning.hill_height)


func host_tick(players: Dictionary[int, Player]) -> void:
	for zone: int in places().size():
		_run_zone(zone, players)
	_until_points -= 1
	if _until_points > 0:
		return
	_until_points = Ticks.RATE
	for team: int in [1, 2]:
		if owners.count(team) and not rules.over:
			rules.add_team_score(team, owners.count(team))


func _run_zone(zone: int, players: Dictionary[int, Player]) -> void:
	var inside: Array[Array] = [[], [], []]
	for id: int in players:
		if players[id].health.is_alive() and is_inside(players[id].motor.data.position, zone):
			inside[Net.team_of(id)].append(id)
	contested[zone] = not inside[1].is_empty() and not inside[2].is_empty()
	if contested[zone]:
		return
	var team := 1 if inside[1] else 2 if inside[2] else 0
	var time := Ticks.from_seconds(rules.tuning.zone_time)
	if team == 0 or team == owners[zone] or (takers[zone] and team != takers[zone]):
		# Nobody goes on with it, so it goes back down.
		_ticks[zone] = maxi(0, _ticks[zone] - 1)
		if _ticks[zone] == 0:
			takers[zone] = 0
	else:
		takers[zone] = team
		_ticks[zone] += mini(inside[team].size(), 2)  # Two are faster than one.
	if _ticks[zone] >= time:
		owners[zone] = team
		takers[zone] = 0
		_ticks[zone] = 0
		rules.news.emit("%s took %s" % [Net.name_of(inside[team][0]), NAMES[zone]])
		for id: int in inside[team]:
			if Net.roster.has(id):
				Net.roster[id].earned += rules.tuning.zone_earned
				rules.add_score(id, 1)
	steps[zone] = ceili(float(_ticks[zone]) / time * STEPS)
