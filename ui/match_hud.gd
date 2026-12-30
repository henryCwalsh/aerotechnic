class_name MatchHud
extends Control
## Who killed whom, and who just killed you. The scores are on ClassScreen.
## Draws nothing when playing alone.

const KILL_TIME: float = 5.0
const BEATEN_TIME: float = 2.0
const SHADOW: Color = Color(0, 0, 0, 0.7)

## Newest last, as [text, seconds left].
var _kills: Array[Array] = []
## Respawning is immediate, so this says what happened.
var _beaten_by: String = ""
var _beaten_left: float = 0.0


func _ready() -> void:
	Net.kill.connect(func(killer: String, victim: String) -> void:
		_kills.append(["%s  >  %s" % [killer, victim] if killer else "%s died" % victim, KILL_TIME])
		if _kills.size() > 5:
			_kills.pop_front()
		if victim == Net.name_of(Net.match_.local_id):
			_beaten_by = "%s got you" % killer if killer else "You died"
			_beaten_left = BEATEN_TIME)


func _process(delta: float) -> void:
	_beaten_left -= delta
	for kill: Array in _kills:
		kill[1] -= delta
	_kills = _kills.filter(func(kill: Array) -> bool: return kill[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	if Net.rejoining or Net.match_.silence() > 1.0:
		_write(Vector2(0, size.y * 0.3), Net.last_notice if Net.rejoining else "Connection problem…",
				24, 1.0, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if not Net.is_online():
		return
	var y := 34.0
	for kill: Array in _kills:
		_write(Vector2(size.x - 420.0, y), kill[0], 18, minf(1.0, kill[1]), 396.0, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 26.0
	if _beaten_left > 0.0:
		_write(Vector2(0, size.y * 0.36), _beaten_by, 28, minf(1.0, _beaten_left), size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _write(at: Vector2, text: String, font_size: int, alpha: float, width: float = -1.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := get_theme_default_font()
	draw_string_outline(font, at, text, align, width, font_size, 5, Color(SHADOW, SHADOW.a * alpha))
	draw_string(font, at, text, align, width, font_size, Color(1, 1, 1, alpha))
