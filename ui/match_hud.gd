class_name MatchHud
extends Control
## The match on screen: score, clock, markers for the hill, the flags and the core, who
## killed whom, and the result. The full table is on ClassScreen.
## Draws nothing when playing alone.

const KILL_TIME: float = 5.0
const BEATEN_TIME: float = 2.0
const NEWS_TIME: float = 3.0
const SHADOW: Color = Color(0, 0, 0, 0.7)
const PANEL: Color = Color(0.07, 0.08, 0.1, 0.62)
const TOP: float = 40.0
const CORE_COLOR: Color = Color(1.0, 0.86, 0.5)
## Markers stay this far from the edge of the screen.
const EDGE: float = 60.0

## Newest last, as [text, seconds left].
var _kills: Array[Array] = []
## Respawning is immediate, so this says what happened.
var _beaten_by: String = ""
var _beaten_left: float = 0.0
var _news: String = ""
var _news_left: float = 0.0


func _ready() -> void:
	Net.kill.connect(func(killer: String, victim: String) -> void:
		_kills.append(["%s  >  %s" % [killer, victim] if killer else "%s died" % victim, KILL_TIME])
		if _kills.size() > 5:
			_kills.pop_front()
		if victim == Net.name_of(Net.match_.local_id):
			_beaten_by = "%s got you" % killer if killer else "You died"
			_beaten_left = BEATEN_TIME)
	Net.news.connect(func(text: String) -> void:
		_news = text
		_news_left = NEWS_TIME)


func _process(delta: float) -> void:
	_beaten_left -= delta
	_news_left -= delta
	for kill: Array in _kills:
		kill[1] -= delta
	_kills = _kills.filter(func(kill: Array) -> bool: return kill[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	if Net.rejoining or Net.match_.silence() > 1.0:
		_write(Vector2(0, size.y * 0.3), Net.last_notice if Net.rejoining else "Connection problem…",
				24, 1.0, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if not Net.is_online() or not Net.match_.running:
		return
	var rules := Net.match_.rules
	_draw_markers(rules)
	_draw_score(rules)
	if rules.mode == MatchRules.Mode.CORE and not rules.over:
		_draw_core(rules.core)
	var y := 34.0
	for kill: Array in _kills:
		_write(Vector2(size.x - 420.0, y), kill[0], 18, minf(1.0, kill[1]), 396.0, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 26.0
	if rules.over:
		_draw_result(rules)
		return
	if _beaten_left > 0.0:
		_write(Vector2(0, size.y * 0.36), _beaten_by, 28, minf(1.0, _beaten_left), size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if _news_left > 0.0:
		_write(Vector2(0, TOP + 92.0), _news, 22, minf(1.0, _news_left), size.x, HORIZONTAL_ALIGNMENT_CENTER)


# --- Score and clock ---

func _draw_score(rules: MatchRules) -> void:
	var middle := size.x * 0.5
	var clock := "%d:%02d" % [rules.seconds_left / 60, rules.seconds_left % 60]
	if Net.roster.size() < 2 and not rules.over:
		clock = "waiting"
	draw_rect(Rect2(middle - 46.0, TOP, 92.0, 34.0), PANEL)
	_center(Vector2(middle, TOP + 24.0), clock, 20, Color.WHITE)
	var left: Array
	var right: Array
	if rules.has_teams():
		left = [rules.team_scores[1], MatchRules.TEAM_COLORS[1]]
		right = [rules.team_scores[2], MatchRules.TEAM_COLORS[2]]
	else:
		# You against the best of the others.
		var best := 0
		var best_id := 0
		for id: int in Net.roster:
			if id != Net.match_.local_id and (best_id == 0 or Net.roster[id].score > best):
				best = Net.roster[id].score
				best_id = id
		left = [Net.roster[Net.match_.local_id].score if Net.roster.has(Net.match_.local_id) else 0, Net.color_of(Net.match_.local_id)]
		right = [best, Net.color_of(best_id)]
	for side: Array in [[left, -1.0], [right, 1.0]]:
		var box := Rect2(middle + side[1] * 80.0 - 32.0, TOP, 64.0, 34.0)
		draw_rect(box, PANEL)
		draw_rect(Rect2(box.position + Vector2(0, 31.0), Vector2(64.0, 3.0)), side[0][1])
		_center(box.position + Vector2(32.0, 25.0), str(side[0][0]), 24, Color.WHITE)
	var own := Net.team_of(Net.match_.local_id)
	if own:
		# Which side is yours.
		var x := middle + (-134.0 if own == 1 else 134.0)
		_center(Vector2(x, TOP + 23.0), "you", 15, MatchRules.TEAM_COLORS[own].lightened(0.35))
	_center(Vector2(middle, TOP + 54.0), "%s, first to %d" % [MatchRules.MODES[rules.mode].name, rules.goal()], 15, Color(1, 1, 1, 0.7))


func _draw_result(rules: MatchRules) -> void:
	var text := "Draw"
	var color := Color.WHITE
	if rules.winner_team:
		text = "%s wins" % rules.winner
		color = MatchRules.TEAM_COLORS[rules.winner_team].lightened(0.25)
	elif rules.winner:
		text = "You win" if rules.winner == Net.name_of(Net.match_.local_id) else "%s wins" % rules.winner
	draw_rect(Rect2(0, size.y * 0.28, size.x, 104.0), Color(PANEL, 0.75))
	_center(Vector2(size.x * 0.5, size.y * 0.28 + 56.0), text, 48, color)
	_center(Vector2(size.x * 0.5, size.y * 0.28 + 88.0), "Next match in %d" % rules.seconds_left, 18, Color(1, 1, 1, 0.8))


# --- Markers ---

func _draw_markers(rules: MatchRules) -> void:
	if rules.mode == MatchRules.Mode.HILL:
		var text := "Hill  %d" % rules.hill_seconds
		if rules.hill_owner == MatchRules.CONTESTED:
			text = "Contested"
		elif rules.hill_owner == Net.match_.local_id:
			text = "Yours"
		_mark(rules.hill_place() + Vector3.UP * 2.2, text, Objectives.hill_color(rules))
	elif rules.mode == MatchRules.Mode.FLAGS:
		var own := Net.team_of(Net.match_.local_id)
		for team: int in [1, 2]:
			var flag: Array = rules.flags[team]
			var color := MatchRules.TEAM_COLORS[team].lightened(0.2)
			if flag[0] == MatchRules.FlagState.CARRIED and flag[1] == Net.match_.local_id:
				_center(Vector2(size.x * 0.5, size.y * 0.78), "You have the flag. Bring it home", 22, color)
				continue
			var text := "Defend" if team == own else "Take"
			if flag[0] == MatchRules.FlagState.CARRIED:
				text = "Get it back" if team == own else "Protect"
			elif flag[0] == MatchRules.FlagState.DROPPED:
				text = "Return" if team == own else "Pick up"
			_mark(Objectives.flag_place(rules, team) + Vector3.UP * 2.9, text, color)
	elif rules.mode == MatchRules.Mode.CORE and not rules.over:
		_mark_core(rules.core)


## Who has the core, and which ring is whose.
func _mark_core(core: CoreRun) -> void:
	var own := Net.team_of(Net.match_.local_id)
	var has_it := core.stage == CoreRun.Stage.CARRIED and core.holder == Net.match_.local_id
	for team: int in core.hoops:
		if core.stage != CoreRun.Stage.SCORED:
			_mark(core.hoops[team].global_position, "Defend" if team == own else "Score", MatchRules.TEAM_COLORS[team].lightened(0.2))
	if core.is_loose():
		if core.stage == CoreRun.Stage.LOOSE:
			_mark(core.shown_place() + Vector3.UP * 0.8, "Core", CORE_COLOR)
	elif not has_it and Net.match_.players.has(core.holder):
		var carrier := Net.match_.players[core.holder]
		var at := carrier.previous_position.lerp(carrier.global_position, Engine.get_physics_interpolation_fraction())
		var side := Net.team_of(core.holder)
		_mark(at + Vector3.UP * 2.6, "Protect" if side == own else "Stop", MatchRules.TEAM_COLORS[side].lightened(0.35))


## The countdown, the goal, and what to do with the core.
func _draw_core(core: CoreRun) -> void:
	var middle := size.x * 0.5
	match core.stage:
		CoreRun.Stage.WAITING:
			if core.is_kickoff and core.ticks_left > 0:
				_center(Vector2(middle, size.y * 0.34), str(ceili(core.ticks_left * Ticks.DELTA)), 72, Color.WHITE)
		CoreRun.Stage.CARRIED:
			if core.holder == Net.match_.local_id:
				_center(Vector2(middle, TOP + 122.0), "You have the core. Carry it through their ring for 2, throw it for 1", 20, CORE_COLOR)
		CoreRun.Stage.SCORED:
			var color := MatchRules.TEAM_COLORS[core.scoring_team].lightened(0.25)
			_center(Vector2(middle, size.y * 0.3), "%s scores  +%d" % [MatchRules.TEAM_NAMES[core.scoring_team], core.goal_points], 52, color)
			var how := "carried in by %s" if core.goal_points > core.tuning.throw_points else "thrown in by %s"
			if Net.team_of(core.scorer) == 3 - core.scoring_team:
				how = "own goal by %s"
			_center(Vector2(middle, size.y * 0.3 + 34.0), how % Net.name_of(core.scorer), 20, Color(1, 1, 1, 0.85))


## A small diamond over a place, kept on the screen when it is outside.
func _mark(place: Vector3, text: String, color: Color) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or minf(size.x, size.y) < EDGE * 3.0:
		return
	var middle := size * 0.5
	var at := camera.unproject_position(place)
	var behind := camera.is_position_behind(place)
	var inside := Rect2(Vector2.ONE * EDGE, size - Vector2.ONE * EDGE * 2.0)
	if behind or not inside.has_point(at):
		var way := at - middle
		if behind:
			way = -way
			way.y = absf(way.y)  # Behind you is at the bottom.
		way = way.normalized() if way.length() > 1.0 else Vector2.DOWN
		var half := inside.size * 0.5
		at = middle + way * minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
	# Out of the way of the crosshair.
	var alpha := lerpf(0.35, 0.95, clampf(at.distance_to(middle) / 140.0, 0.0, 1.0))
	color = Color(color, alpha)
	var shape := PackedVector2Array([at + Vector2(0, -9), at + Vector2(9, 0), at + Vector2(0, 9), at + Vector2(-9, 0)])
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -12), at + Vector2(12, 0), at + Vector2(0, 12), at + Vector2(-12, 0)]), Color(0, 0, 0, 0.55 * alpha))
	draw_colored_polygon(shape, color)
	_center(at + Vector2(0, -17), text, 15, color)
	_center(at + Vector2(0, 27), "%d m" % roundi(camera.global_position.distance_to(place)), 13, Color(1, 1, 1, 0.8 * alpha))


func _center(at: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	var start := at - Vector2(500.0, 0.0)
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_CENTER, 1000.0, font_size, 4, Color(SHADOW, SHADOW.a * color.a))
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_CENTER, 1000.0, font_size, color)


func _write(at: Vector2, text: String, font_size: int, alpha: float, width: float = -1.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := get_theme_default_font()
	draw_string_outline(font, at, text, align, width, font_size, 5, Color(SHADOW, SHADOW.a * alpha))
	draw_string(font, at, text, align, width, font_size, Color(1, 1, 1, alpha))
