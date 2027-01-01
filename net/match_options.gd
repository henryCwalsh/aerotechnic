class_name MatchOptions
extends RefCounted
## What the host can change about a match before it starts. Every line of LIST is
## a slider on the "Settings" tab of the match menu. They change the tuning
## resources for as long as that match lasts, on every computer, so nothing else
## has to know about them. To add one, add a line; what it starts with comes from the tuning.
##   MatchOptions.apply(&"core", {&"core_fly": 200.0})
##   MatchOptions.apply(&"alone", {})  # Everything as it was made.
## Knows nothing about Net, because Player uses the same resources.

const MATCH: String = "match"
const CORE: String = "core"
const BEDLAM: String = "bedlam"
const PLAYER: String = "player"
static var FILES: Dictionary[String, Resource] = {
	MATCH: preload("res://tuning/match.tres"), CORE: preload("res://tuning/core.tres"),
	BEDLAM: preload("res://tuning/bedlam.tres"), PLAYER: preload("res://tuning/player.tres"),
}
## Playing without anyone else, which is no mode in MatchRules.
const ALONE: StringName = &"alone"

## "sets" says which values a line changes, as [file, property, extra]. With the unit
## "%" they are multiplied, and extra is how often (speed twice as high needs turns four
## times as hard for the same curves). Otherwise they get the number itself, plus extra.
## "modes" are the keys of MatchRules.MODES it is for, or "not" those it is not for.
## "zero" is what the lowest number is called if that is 0.
const LIST: Array[Dictionary] = [
	{"key": &"free_points", "modes": [&"free"], "group": "Match", "name": "Kills to win", "low": 5, "high": 100, "step": 1, "sets": [[MATCH, &"free_for_all_kills"]]},
	{"key": &"team_points", "modes": [&"teams"], "group": "Match", "name": "Kills to win", "low": 5, "high": 150, "step": 1, "sets": [[MATCH, &"team_kills"]]},
	{"key": &"hill_points", "modes": [&"hill"], "group": "Match", "name": "Time on the hill to win", "low": 15, "high": 300, "step": 5, "unit": "clock", "sets": [[MATCH, &"hill_seconds"]]},
	{"key": &"flag_points", "modes": [&"flags"], "group": "Match", "name": "Flags to win", "low": 1, "high": 10, "step": 1, "sets": [[MATCH, &"flag_captures"]]},
	{"key": &"core_points", "modes": [&"core"], "group": "Match", "name": "Points to win", "low": 1, "high": 30, "step": 1, "sets": [[MATCH, &"core_points"]]},
	{"key": &"bedlam_points", "modes": [&"bedlam"], "group": "Match", "name": "Points to win", "low": 1, "high": 50, "step": 1, "sets": [[MATCH, &"bedlam_points"]]},
	{"key": &"zone_points", "modes": [&"zones"], "group": "Match", "name": "Points to win", "low": 50, "high": 600, "step": 10, "sets": [[MATCH, &"zone_points"]]},
	{"key": &"tags", "modes": [&"tags"], "group": "Match", "name": "Tags to win", "low": 5, "high": 100, "step": 1, "sets": [[MATCH, &"tags"]]},
	{"key": &"crown_points", "modes": [&"crown"], "group": "Match", "name": "Time with the crown to win", "low": 15, "high": 300, "step": 5, "unit": "clock", "sets": [[MATCH, &"crown_seconds"]]},
	{"key": &"arsenal_kills", "modes": [&"arsenal"], "group": "Match", "name": "Kills for the next weapon", "low": 1, "high": 5, "step": 1, "sets": [[MATCH, &"arsenal_kills"]]},
	{"key": &"bomb_rounds", "modes": [&"bomb"], "group": "Match", "name": "Rounds to win", "low": 2, "high": 16, "step": 1,
		"about": "The teams change sides one round before this many", "sets": [[MATCH, &"bomb_rounds"], [MATCH, &"bomb_swap_after", -1]]},
	{"key": &"breach_rounds", "modes": [&"breach"], "group": "Match", "name": "Rounds to win", "low": 1, "high": 16, "step": 1, "sets": [[MATCH, &"breach_rounds"]]},
	{"key": &"match_time", "not": [&"bomb", &"breach", &"outbreak", ALONE], "group": "Match", "name": "Time limit", "low": 120, "high": 1800, "step": 60, "unit": "clock", "sets": [[MATCH, &"match_time"]]},
	{"key": &"outbreak_time", "modes": [&"outbreak"], "group": "Match", "name": "Time to survive", "low": 60, "high": 600, "step": 15, "unit": "clock", "sets": [[MATCH, &"outbreak_time"]]},
	{"key": &"outbreak_wait", "modes": [&"outbreak"], "group": "Match", "name": "Until the first is infected", "low": 3, "high": 30, "step": 1, "unit": "s", "sets": [[MATCH, &"outbreak_wait"]]},
	{"key": &"replay_time", "not": [&"bomb", ALONE], "group": "Match", "name": "Back after a death", "low": 0, "high": 8, "step": 1, "unit": "s", "zero": "At once",
		"about": "You see the replay of your death until then", "sets": [[MATCH, &"replay_time"]]},

	{"key": &"bomb_freeze", "modes": [&"bomb"], "group": "Round", "name": "To choose weapons", "low": 3, "high": 30, "step": 1, "unit": "s", "sets": [[MATCH, &"bomb_freeze_time"]]},
	{"key": &"bomb_round", "modes": [&"bomb"], "group": "Round", "name": "Time to plant", "low": 30, "high": 300, "step": 5, "unit": "clock", "sets": [[MATCH, &"bomb_round_time"]]},
	{"key": &"bomb_time", "modes": [&"bomb"], "group": "Round", "name": "Until the bomb goes off", "low": 10, "high": 90, "step": 5, "unit": "s", "sets": [[MATCH, &"bomb_time"]]},
	{"key": &"bomb_plant", "modes": [&"bomb"], "group": "Round", "name": "Planting takes", "low": 0.5, "high": 10, "step": 0.1, "unit": "s", "sets": [[MATCH, &"bomb_plant_time"]]},
	{"key": &"bomb_defuse", "modes": [&"bomb"], "group": "Round", "name": "Defusing takes", "low": 1, "high": 20, "step": 0.5, "unit": "s", "sets": [[MATCH, &"bomb_defuse_time"]]},
	{"key": &"breach_attack", "modes": [&"breach"], "group": "Round", "name": "Time to arm the charge", "low": 20, "high": 300, "step": 5, "unit": "clock", "sets": [[MATCH, &"breach_attack_time"]]},
	{"key": &"breach_fuse", "modes": [&"breach"], "group": "Round", "name": "Until the charge goes off", "low": 10, "high": 90, "step": 5, "unit": "s", "sets": [[MATCH, &"fuse_time"]]},
	{"key": &"breach_arm", "modes": [&"breach"], "group": "Round", "name": "Arming takes", "low": 0.5, "high": 15, "step": 0.5, "unit": "s", "sets": [[MATCH, &"arm_time"]]},
	{"key": &"breach_defuse", "modes": [&"breach"], "group": "Round", "name": "Defusing takes", "low": 1, "high": 20, "step": 0.5, "unit": "s", "sets": [[MATCH, &"defuse_time"]]},

	{"key": &"hill_time", "modes": [&"hill"], "group": "Hill", "name": "Moves after", "low": 10, "high": 180, "step": 5, "unit": "s", "sets": [[MATCH, &"hill_time"]]},
	{"key": &"hill_size", "modes": [&"hill"], "group": "Hill", "name": "Size", "low": 2, "high": 8, "step": 0.5, "unit": "m", "sets": [[MATCH, &"hill_radius"]]},
	{"key": &"flag_return", "modes": [&"flags"], "group": "Flags", "name": "A dropped flag goes home after", "low": 3, "high": 60, "step": 1, "unit": "s", "sets": [[MATCH, &"flag_return_time"]]},
	{"key": &"zone_time", "modes": [&"zones"], "group": "Zones", "name": "Taking one takes", "low": 1, "high": 15, "step": 0.5, "unit": "s", "sets": [[MATCH, &"zone_time"]]},
	{"key": &"zone_size", "modes": [&"zones"], "group": "Zones", "name": "Size", "low": 2, "high": 7, "step": 0.2, "unit": "m", "sets": [[MATCH, &"zone_radius"]]},
	{"key": &"tag_time", "modes": [&"tags"], "group": "Tags", "name": "A tag is gone after", "low": 5, "high": 90, "step": 1, "unit": "s", "sets": [[MATCH, &"tag_time"]]},
	{"key": &"crown_return", "modes": [&"crown"], "group": "Crown", "name": "Back in the middle after", "low": 3, "high": 60, "step": 1, "unit": "s", "sets": [[MATCH, &"crown_return_time"]]},

	{"key": &"core_fly", "modes": [&"core"], "group": "Snitch", "name": "Flying speed", "low": 25, "high": 300, "step": 5, "unit": "%",
		"about": "How fast it goes when it flies around by itself", "sets": [[CORE, &"fly_slowest"], [CORE, &"fly_fastest"], [CORE, &"fly_turn", 2]]},
	{"key": &"core_idle", "modes": [&"core"], "group": "Snitch", "name": "Lies still before it flies", "low": 0, "high": 30, "step": 0.5, "unit": "s", "zero": "Not at all", "sets": [[CORE, &"idle_time"]]},

	{"key": &"bludgers", "modes": [&"bedlam"], "group": "Bludgers", "name": "How many", "low": 1, "high": 8, "step": 1, "sets": [[BEDLAM, &"bludgers"]]},
	{"key": &"bludger_fly", "modes": [&"bedlam"], "group": "Bludgers", "name": "Flying speed", "low": 25, "high": 300, "step": 5, "unit": "%",
		"about": "How fast they go when they fly around by themselves", "sets": [[BEDLAM, &"bludger_slowest"], [BEDLAM, &"bludger_fastest"], [BEDLAM, &"bludger_turn", 2]]},
	{"key": &"bludger_rest", "modes": [&"bedlam"], "group": "Bludgers", "name": "Rest after a throw", "low": 0, "high": 10, "step": 0.5, "unit": "s", "zero": "Not at all", "sets": [[BEDLAM, &"bludger_rest"]]},
	{"key": &"bludger_reach", "modes": [&"bedlam"], "group": "Bludgers", "name": "Catching distance", "low": 0.5, "high": 4, "step": 0.05, "unit": "m", "sets": [[BEDLAM, &"bludger_reach"]]},
	{"key": &"bludger_grapple", "modes": [&"bedlam"], "group": "Bludgers", "name": "Grapple distance", "low": 3, "high": 40, "step": 1, "unit": "m",
		"about": "How close a bludger has to be for your grapple to pull it in", "sets": [[BEDLAM, &"ball_range"]]},
	{"key": &"bludger_damage", "modes": [&"bedlam"], "group": "Bludgers", "name": "Damage of a throw", "low": 0.5, "high": 15, "step": 0.5, "unit": "health", "sets": [[BEDLAM, &"hit_damage"]]},

	{"key": &"throw_speed", "modes": [&"core", &"bedlam"], "group": "Throwing", "name": "Throwing speed", "low": 50, "high": 200, "step": 5, "unit": "%", "sets": [[CORE, &"throw_speed"]]},
	{"key": &"catch_reach", "modes": [&"core"], "group": "Throwing", "name": "Catching distance", "low": 0.5, "high": 4, "step": 0.05, "unit": "m", "sets": [[CORE, &"reach"]]},
	{"key": &"bounce", "modes": [&"core", &"bedlam"], "group": "Throwing", "name": "Bounce off the floor", "low": 0, "high": 0.95, "step": 0.05, "unit": "share", "sets": [[CORE, &"bounciness"]]},
	{"key": &"wall_bounce", "modes": [&"core", &"bedlam"], "group": "Throwing", "name": "Bounce off walls", "low": 0, "high": 0.95, "step": 0.05, "unit": "share", "sets": [[CORE, &"wall_bounciness"]]},
	{"key": &"drop_damage", "modes": [&"core", &"bedlam"], "group": "Throwing", "name": "Damage to drop it", "low": 0.5, "high": 5, "step": 0.5, "unit": "health", "sets": [[CORE, &"drop_damage"]]},
	{"key": &"throw_points", "modes": [&"core", &"bedlam"], "group": "Throwing", "name": "Points for a throw", "low": 1, "high": 5, "step": 1, "sets": [[CORE, &"throw_points"]]},
	{"key": &"carry_points", "modes": [&"core", &"bedlam"], "group": "Throwing", "name": "Points for running it in", "low": 1, "high": 5, "step": 1, "sets": [[CORE, &"carry_points"]]},

	{"key": &"snitch_fly", "modes": [&"bedlam"], "group": "Snitch", "name": "Flying speed", "low": 25, "high": 200, "step": 5, "unit": "%",
		"sets": [[BEDLAM, &"snitch_slowest"], [BEDLAM, &"snitch_fastest"], [BEDLAM, &"dart_speed"], [BEDLAM, &"snitch_turn", 2]]},
	{"key": &"snitch_reach", "modes": [&"bedlam"], "group": "Snitch", "name": "Catching distance", "low": 0.3, "high": 2, "step": 0.1, "unit": "m", "sets": [[BEDLAM, &"snitch_reach"]]},
	{"key": &"snitch_scare", "modes": [&"bedlam"], "group": "Snitch", "name": "Dodges you from", "low": 0, "high": 30, "step": 1, "unit": "m", "zero": "Never", "sets": [[BEDLAM, &"scare_range"]]},

	{"key": &"health", "group": "Players", "name": "Health", "low": 1, "high": 15, "step": 1, "unit": "health", "sets": [[PLAYER, &"max_health"]]},
	{"key": &"siphon", "not": [&"bomb"], "group": "Players", "name": "A kill heals you up to", "low": 0, "high": 1, "step": 0.1, "unit": "share", "zero": "Nothing", "sets": [[PLAYER, &"siphon_share"]]},
	{"key": &"run_speed", "group": "Players", "name": "Running speed", "low": 50, "high": 200, "step": 5, "unit": "%", "sets": [[MATCH, &"run_share"]]},
	{"key": &"jump_height", "group": "Players", "name": "Jump height", "low": 50, "high": 400, "step": 10, "unit": "%", "sets": [[MATCH, &"jump_share"]]},
	{"key": &"gravity", "group": "Players", "name": "Gravity", "low": 20, "high": 200, "step": 5, "unit": "%",
		"about": "Less is floatier. Jumps go as high as before", "sets": [[MATCH, &"gravity_share"]]},
	{"key": &"recharge", "not": [&"bomb"], "group": "Players", "name": "Ability recharge time", "low": 10, "high": 300, "step": 10, "unit": "%", "sets": [[MATCH, &"recharge_share"]]},
]
## Health is counted in ticks, but players see it out of 100.
const TICK_SHOWN: float = 20.0

## What was there before apply(), by "file/property".
static var _plain: Dictionary[String, Variant] = {}


static func for_mode(mode: StringName) -> Array[Dictionary]:
	return LIST.filter(func(line: Dictionary) -> bool:
		return mode in line.modes if line.has("modes") else mode not in line.get("not", []))


static func is_share(line: Dictionary) -> bool:
	return line.get("unit", "") == "%"


## The number without any change.
static func usual(line: Dictionary) -> float:
	return 100.0 if is_share(line) else float(_plain_value(line.sets[0][0], line.sets[0][1]))


static func text_of(line: Dictionary, value: float) -> String:
	if value == 0.0 and line.has("zero"):
		return line.zero
	match line.get("unit", ""):
		"%": return "%d%%" % roundi(value)
		"share": return "%d%%" % roundi(value * 100.0)
		"health": return str(roundi(value * TICK_SHOWN))
		"clock": return "%d:%02d" % [roundi(value) / 60, roundi(value) % 60]
		"m": return ("%.2f m" if line.step < 0.1 else "%.1f m" if line.step < 1 else "%d m") % value
		"s": return ("%.1f s" if line.step < 1 else "%d s") % value
	return str(roundi(value))


## Only the lines of this mode that are different from usual, within their limits.
static func clean(mode: StringName, values: Dictionary) -> Dictionary:
	var kept := {}
	for line: Dictionary in for_mode(mode):
		var value: Variant = values.get(line.key)
		if (value is float or value is int) and is_finite(value):
			var number := clampf(value, line.low, line.high)
			if not is_equal_approx(number, usual(line)):
				kept[line.key] = number
	return kept


## Until the next call. Everything that is not in values goes back to usual.
static func apply(mode: StringName, values: Dictionary) -> void:
	for place: String in _plain:
		FILES[place.get_slice("/", 0)].set(place.get_slice("/", 1), _plain[place])
	_plain.clear()
	var wanted := clean(mode, values)
	for line: Dictionary in for_mode(mode):
		if not wanted.has(line.key):
			continue
		for part: Array in line.sets:
			var extra: int = part[2] if part.size() > 2 else 0
			var old: Variant = FILES[part[0]].get(part[1])
			var number: float = old * pow(wanted[line.key] / 100.0, maxi(extra, 1)) if is_share(line) else wanted[line.key] + extra
			_plain["%s/%s" % [part[0], part[1]]] = old
			FILES[part[0]].set(part[1], roundi(number) if old is int else number)


static func _plain_value(file: String, property: StringName) -> Variant:
	return _plain.get("%s/%s" % [file, property], FILES[file].get(property))
