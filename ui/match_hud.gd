class_name MatchHud
extends Control
## Who hit whom, the wait after dying, and the scores while Tab is held.
## Draws nothing when playing alone.

const KILL_TIME: float = 5.0
const SHADOW: Color = Color(0, 0, 0, 0.7)

## Newest last, as [text, seconds left].
var _kills: Array[Array] = []


func _ready() -> void:
	Net.kill.connect(func(killer: String, victim: String) -> void:
		_kills.append(["%s  >  %s" % [killer, victim] if killer else "%s died" % victim, KILL_TIME])
		if _kills.size() > 5:
			_kills.pop_front())


func _process(delta: float) -> void:
	for kill: Array in _kills:
		kill[1] -= delta
	_kills = _kills.filter(func(kill: Array) -> bool: return kill[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	if not Net.is_online():
		return
	var y := 34.0
	for kill: Array in _kills:
		_write(Vector2(size.x - 420.0, y), kill[0], 18, minf(1.0, kill[1]), 396.0, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 26.0
	var wait := Net.match_.respawn_wait()
	if wait > 0.0:
		_write(Vector2(0, size.y * 0.42), "Back in %d" % ceili(wait), 34, 1.0, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if Input.is_physical_key_pressed(KEY_TAB):
		_draw_scores()


func _draw_scores() -> void:
	var entries: Array = Net.roster.values()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.kills > b.kills if a.kills != b.kills else a.deaths < b.deaths)
	var box := Rect2(size.x * 0.5 - 220.0, 90.0, 440.0, 56.0 + entries.size() * 30.0)
	draw_rect(box, Color(0.07, 0.08, 0.1, 0.88))
	var y := box.position.y + 32.0
	_row(box, y, "Player", "Kills", "Deaths", 0.6)
	for entry: Dictionary in entries:
		y += 30.0
		_row(box, y, entry.name, str(entry.kills), str(entry.deaths), 1.0)


func _row(box: Rect2, y: float, who: String, kills: String, deaths: String, alpha: float) -> void:
	_write(Vector2(box.position.x + 20.0, y), who, 18, alpha, 230.0)
	_write(Vector2(box.position.x + 250.0, y), kills, 18, alpha, 70.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_write(Vector2(box.position.x + 340.0, y), deaths, 18, alpha, 80.0, HORIZONTAL_ALIGNMENT_RIGHT)


func _write(at: Vector2, text: String, font_size: int, alpha: float, width: float = -1.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := get_theme_default_font()
	draw_string_outline(font, at, text, align, width, font_size, 5, Color(SHADOW, SHADOW.a * alpha))
	draw_string(font, at, text, align, width, font_size, Color(1, 1, 1, alpha))
