class_name Scoreboard
extends Control
## Everyone's points, kills and what else counts in this mode, for as long as its
## key is held. It never takes the mouse, and the game goes on behind it. Alone it
## shows how practice goes. Drawn only when something on it changed.
## Which columns a mode has is in MatchRules.MODES. Everything is measured on a
## screen 900 high and grows with it.

const HEAD: float = 74.0
const TITLES: float = 30.0
const TEAM: float = 40.0
const ROW: float = 36.0
const GAP: float = 4.0
const RANK: float = 58.0
const NAME: float = 300.0
const CELL: float = 100.0
## Free at the right end of a row.
const END: float = 16.0
const SIDE: float = 40.0
## What everyone has in every mode, as in MatchRules.MODES.
const COLUMNS: Array[Array] = [["Points", "points"], ["Kills", "kills"], ["Assists", "assists"], ["Deaths", "deaths"]]
const PRACTICE: Array[Array] = [["Targets", "kills"], ["Deaths", "deaths"]]

@export var player: Player
@export var feed: KillFeed
## Makes room, because all of it is on here too.
@export var match_hud: MatchHud
@export var menu: MultiplayerMenu
@export var abilities: BuyScreen
@export var loadout_screen: LoadoutScreen

## Alone, since this map was loaded.
var _practice: Dictionary = {"kills": 0, "deaths": 0}
## The clock and the team scores that are drawn now.
var _drawn: Array = []
var _zoom: float = 1.0


func _ready() -> void:
	hide()
	set_process(false)
	visibility_changed.connect(func() -> void:
		set_process(visible)
		match_hud.visible = not visible)
	Net.roster_changed.connect(queue_redraw)
	feed.target_fell.connect(func(_target: HealthComponent) -> void:
		_practice.kills += 1
		queue_redraw())
	if not player.is_node_ready():
		await player.ready
	player.health.died.connect(func() -> void:
		_practice.deaths += 1
		queue_redraw())


func _notification(what: int) -> void:
	# The key can come up while another window has the keyboard.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		hide()


## Letting go counts whatever else hears it.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_released(&"open_scores"):
		hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"open_scores") and _is_free():
		show()
		get_viewport().set_input_as_handled()


## The game is running and no other screen is open.
func _is_free() -> bool:
	return Net.started and not Net.rejoining and not menu.is_open() and not abilities.visible and not loadout_screen.visible


## Only while it is up.
func _process(_delta: float) -> void:
	if not _is_free():
		hide()
		return
	var rules := Net.match_.rules
	var now := [rules.seconds_left, rules.over, rules.team_scores]
	if now != _drawn:
		_drawn = now.duplicate(true)
		queue_redraw()


# --- What is on it ---

static func columns() -> Array[Array]:
	if not Net.is_online():
		return PRACTICE
	var all := COLUMNS.duplicate()
	all.append_array(MatchRules.MODES[Net.game_mode].columns)
	return all


## What wins the mode first, then points.
static func ranked(ids: Array) -> Array:
	ids.sort_custom(func(a: int, b: int) -> bool:
		var one := Net.roster[a]
		var other := Net.roster[b]
		for what: String in ["score", "points", "kills"]:
			if one[what] != other[what]:
				return one[what] > other[what]
		return one.deaths < other.deaths if one.deaths != other.deaths else a < b)
	return ids


## Peer ids, best first, as [team, ids]. Without teams it is all team 0.
static func groups() -> Array[Array]:
	if not MatchRules.MODES[Net.game_mode].teams:
		return [[0, ranked(Net.roster.keys())]]
	var found: Array[Array] = []
	for team: int in [1, 2]:
		found.append([team, ranked(Net.roster.keys().filter(func(id: int) -> bool: return Net.team_of(id) == team))])
	return found


static func cell(entry: Dictionary, column: Array) -> String:
	var value: int = entry[column[1]]
	var shown: Variant = column[2] if column.size() > 2 else false
	if shown is StringName:
		var rules := Net.match_.rules
		if shown == &"weapon":
			return Loadouts.info_of(rules.weapon_at(value)).name
		return "Won" if value >= rules.goal() else "%d/%d" % [rules.step_at(value), rules.goal()]
	return "%d:%02d" % [value / 60, value % 60] if shown else str(value)


## The big words at the right end of the head, and the small ones below.
static func state() -> Array[String]:
	var rules := Net.match_.rules
	if rules.over:
		var won := "Draw"
		if rules.winner:
			won = "You win" if not rules.winner_team and rules.winner == Net.name_of(Net.match_.local_id) else "%s wins" % rules.winner
		return [won, "Next match in %d" % rules.seconds_left]
	var goal: String = MatchRules.MODES[Net.game_mode].to_win
	if "%d" in goal:
		goal = goal % rules.goal()
	return ["Waiting for players" if Net.roster.size() < 2 else "%d:%02d" % [rules.seconds_left / 60, rules.seconds_left % 60], goal]


# --- Drawing ---

func _draw() -> void:
	var titles := columns()
	var online := Net.is_online()
	var teams := groups() if online else ([] as Array[Array])
	var width := RANK + NAME + CELL * titles.size() + END
	var height := HEAD + TITLES
	for group: Array in teams:
		height += (TEAM + GAP if group[0] else 0.0) + (group[1] as Array).size() * (ROW + GAP)
	_zoom = minf(size.y / 900.0, size.x / (width + SIDE * 2.0))
	if _zoom <= 0.0:
		return
	var left := (size.x / _zoom - width) * 0.5
	# A little above the middle, clear of the health and the abilities.
	var y := maxf(40.0, (size.y / _zoom - 100.0 - height) * 0.45)
	_transform()

	_plate(Rect2(left, y, width, HEAD - 8.0), HealthBar.BACK, true)
	var words := state() if online else (["", ""] as Array[String])
	var middle := left + width * 0.55
	_write(Vector2(left + 26.0, y + 34.0), (MatchRules.MODES[Net.game_mode].name as String if online else "Practice").to_upper(), 26, Color.WHITE,
			0.0, middle - left - 40.0, MenuStyle.title_font())
	_write(Vector2(left + 20.0, y + 56.0), Maps.title_of(Net.map, Net.weather), 16, Color(1, 1, 1, 0.6))
	_write(Vector2(left + width - 20.0, y + 35.0), words[0], 27, Color.WHITE, 1.0, left + width - middle - 20.0, MenuStyle.BOLD)
	_write(Vector2(left + width - 26.0, y + 56.0), words[1], 16, Color(1, 1, 1, 0.6), 1.0)
	y += HEAD

	_plate(Rect2(left, y, width, TITLES - GAP), HealthBar.BACK)
	_write(Vector2(left + RANK, y + 18.5), "Player", 15, Color(1, 1, 1, 0.6))
	for i: int in titles.size():
		var wins := _wins(titles[i])
		_write(Vector2(_column(left, i), y + 18.5), titles[i][0], 15, Color(1, 1, 1, 1.0 if wins else 0.6), 0.5, CELL - 6.0, MenuStyle.BOLD if wins else MenuStyle.PLAIN)
	y += TITLES

	if not online:
		_draw_player(Rect2(left, y, width, ROW), "", Net.player_name, _practice, titles, Color.WHITE, true)
	for group: Array in teams:
		var team: int = group[0]
		if team:
			_draw_team(Rect2(left, y, width, TEAM), team)
			y += TEAM + GAP
		for i: int in (group[1] as Array).size():
			var id: int = group[1][i]
			_draw_player(Rect2(left, y, width, ROW), str(i + 1), Net.name_of(id), Net.roster[id], titles, Net.color_of(id), id == Net.match_.local_id)
			y += ROW + GAP


func _draw_team(box: Rect2, team: int) -> void:
	_plate(box, Color(MatchRules.TEAM_COLORS[team].darkened(0.25), 0.95))
	var line := box.position.y + 28.0
	_write(Vector2(box.position.x + 22.0, line), MatchRules.TEAM_NAMES[team].to_upper(), 22, Color.WHITE, 0.0, 0.0, MenuStyle.title_font())
	_write(Vector2(box.end.x - 22.0, line + 1.0), str(Net.match_.rules.team_scores[team]), 26, Color.WHITE, 1.0, 0.0, MenuStyle.BOLD)


func _draw_player(box: Rect2, rank: String, title: String, entry: Dictionary, titles: Array[Array], color: Color, yours: bool) -> void:
	_plate(box, MatchHud.WHITE if yours else HealthBar.BACK)
	var ink := HealthBar.BACK if yours else Color.WHITE
	var line := box.position.y + 24.5
	draw_colored_polygon(AbilityBar.slanted(Rect2(box.position + Vector2(9.0, 6.0), Vector2(5.0, ROW - 12.0)), 0.0, 1.0), color)
	_write(Vector2(box.position.x + 36.0, line), rank, 17, Color(ink, 0.6), 0.5)
	_write(Vector2(box.position.x + RANK, line), title, 19, ink, 0.0, NAME - 16.0, MenuStyle.BOLD if yours else MenuStyle.PLAIN)
	for i: int in titles.size():
		var wins := _wins(titles[i])
		_write(Vector2(_column(box.position.x, i), line), cell(entry, titles[i]), 19, ink if wins else Color(ink, 0.8), 0.5, CELL - 10.0,
				MenuStyle.BOLD if wins else MenuStyle.PLAIN)


## Whether it is what the players are sorted by.
static func _wins(column: Array) -> bool:
	return Net.is_online() and column[1] == MatchRules.MODES[Net.game_mode].wins


## The middle of a column.
static func _column(left: float, index: int) -> float:
	return left + RANK + NAME + CELL * (index + 0.5)


func _plate(box: Rect2, color: Color, edge: bool = false) -> void:
	var corners := AbilityBar.slanted(box, 0.0, 1.0)
	draw_colored_polygon(corners, color)
	if edge:
		corners.append(corners[0])
		draw_polyline(corners, Color(1, 1, 1, 0.22), 1.2, true)


func _transform() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _zoom)


## at is on the baseline, at the start of the text, its middle for 0.5 or its end
## for 1. Letters get smaller if they need more than room. They are made at their
## real size, so they stay sharp on every screen.
func _write(at: Vector2, text: String, letters: int, color: Color, share: float = 0.0, room: float = 0.0, font: Font = MenuStyle.PLAIN) -> void:
	var real := maxi(1, roundi(letters * _zoom))
	var wide := MatchHud._width(text, real, font)
	if room > 0.0 and wide > room * _zoom:
		real = maxi(1, floori(real * room * _zoom / wide))
		wide = MatchHud._width(text, real, font)
	draw_set_transform(Vector2.ZERO)
	draw_string(font, at * _zoom - Vector2(wide * share, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, real, color)
	_transform()
