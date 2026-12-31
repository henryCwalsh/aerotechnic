class_name HealthBar
extends Control
## Your health at the bottom of the screen: a slanted white bar on black, with
## no words. Drains smoothly, and what was just lost lingers for a moment. Only
## reads the simulation.

const BAR: Vector2 = Vector2(440, 15)
## From the bottom of the screen to the bottom of the bar. The ability icons
## leave room for it, see AbilityBar.LIFT.
const MARGIN: float = 26.0
## Sideways from bottom to top.
const SLANT: float = 9.0
const FRAME: float = 3.5
const LOW_FROM: float = 25.0
const FULL: Color = Color(1, 1, 1)
const LOW: Color = Color(0.96, 0.64, 0.61)
const BACK: Color = Color(0.015, 0.015, 0.02, 0.88)
## How quickly the bar follows, and how long the lost part stays before it goes.
const FOLLOW: float = 13.0
const LINGER: float = 0.3
const FADE: float = 5.0

@export var player: Player

## Shares of full health that are drawn now.
var _shown: float = 1.0
var _lost: float = 1.0
var _wait: float = 0.0
var _hit: float = 0.0
var _redness: float = 0.0


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready
	player.health.damaged.connect(func(_amount: float) -> void:
		_wait = LINGER
		_hit = 1.0)


func _process(delta: float) -> void:
	var health := player.health
	var share := clampf(health.current / maxf(health.maximum, 1.0), 0.0, 1.0)
	_shown = lerpf(_shown, share, 1.0 - exp(-FOLLOW * delta))
	if absf(_shown - share) < 0.001:
		_shown = share
	_wait -= delta
	if _wait <= 0.0:
		_lost = lerpf(_lost, _shown, 1.0 - exp(-FADE * delta))
	_lost = maxf(_lost, _shown)
	_hit = maxf(0.0, _hit - delta / 0.25)
	_redness = lerpf(_redness, 1.0 if health.current < LOW_FROM else 0.0, 1.0 - exp(-6.0 * delta))
	queue_redraw()


func _draw() -> void:
	# The same size on screen at every resolution.
	draw_set_transform(Vector2(size.x * 0.5, size.y), 0.0, Vector2.ONE * size.y / 900.0)
	draw_colored_polygon(_part(0.0, 1.0, FRAME), BACK)
	var color := FULL.lerp(LOW, _redness)
	if _lost > _shown + 0.002:
		draw_colored_polygon(_part(_shown, _lost, 0.0), Color(color, 0.34))
	if _shown > 0.002:
		draw_colored_polygon(_part(0.0, _shown, 0.0), color)
	# Fine cuts at every quarter.
	for i: int in [1, 2, 3]:
		var cut := _part(i * 0.25, i * 0.25, 0.0)
		draw_line(cut[0], cut[3], Color(BACK, 0.75), 1.5, true)
	var edge := _part(0.0, 1.0, FRAME)
	edge.append(edge[0])
	draw_polyline(edge, Color(color, 0.22 + 0.6 * _hit), 1.2, true)


## A slanted piece of the bar between two shares, or a little around it.
func _part(from: float, to: float, more: float) -> PackedVector2Array:
	var left := -BAR.x * 0.5 + BAR.x * from
	var right := -BAR.x * 0.5 + BAR.x * to
	var bottom := -MARGIN + more
	var top := -MARGIN - BAR.y - more
	var lean := SLANT * 0.5
	var over := lean * (BAR.y + more * 2.0) / BAR.y
	return PackedVector2Array([Vector2(left - more * 1.6 - over, bottom), Vector2(right + more * 1.6 - over, bottom),
			Vector2(right + more * 1.6 + over, top), Vector2(left - more * 1.6 + over, top)])
