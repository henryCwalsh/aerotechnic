class_name HealthBar
extends Control
## Your health at the bottom of the screen: one slanted white piece on black for
## each tick, with no words. What a hit took slides away and leaves a faint piece
## for a moment. Only reads the simulation.

const BAR: Vector2 = Vector2(440, 15)
## Between two ticks.
const GAP: float = 6.0
## From the bottom of the screen to the bottom of the bar. The ability icons
## leave room for it, see AbilityBar.LIFT.
const MARGIN: float = 26.0
## Sideways from bottom to top.
const SLANT: float = 9.0
const FRAME: float = 3.5
## Ticks left when it turns red.
const LOW_FROM: float = 1.0
const FULL: Color = Color(1, 1, 1)
const LOW: Color = Color(0.96, 0.64, 0.61)
const BACK: Color = Color(0.015, 0.015, 0.02, 0.88)
## An empty tick.
const EMPTY: Color = Color(1, 1, 1, 0.09)
## Seconds to get to the new health: slow, then fast, then slow again.
const SLIDE: float = 0.24
## How long the lost part stays before it goes.
const LINGER: float = 0.35
const FADE: float = 5.0

@export var player: Player

## Ticks that are drawn now.
var _shown: float = 5.0
var _lost: float = 5.0
## Where the slide started, where it goes and for how long it has been going.
var _from: float = 5.0
var _to: float = 5.0
var _slide: float = SLIDE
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
	var now := maxf(player.health.current, 0.0)
	if now != _to:
		_from = _shown
		_to = now
		_slide = 0.0
	_slide = minf(_slide + delta, SLIDE)
	_shown = lerpf(_from, _to, smoothstep(0.0, SLIDE, _slide))
	_wait -= delta
	if _wait <= 0.0:
		_lost = lerpf(_lost, _shown, 1.0 - exp(-FADE * delta))
	_lost = maxf(_lost, _shown)
	_hit = maxf(0.0, _hit - delta / 0.25)
	_redness = lerpf(_redness, 1.0 if now <= LOW_FROM else 0.0, 1.0 - exp(-6.0 * delta))
	queue_redraw()


func _draw() -> void:
	# The same size on screen at every resolution.
	draw_set_transform(Vector2(size.x * 0.5, size.y), 0.0, Vector2.ONE * size.y / 900.0)
	draw_colored_polygon(_part(0.0, 1.0, FRAME), BACK)
	var color := FULL.lerp(LOW, _redness)
	var ticks := maxi(1, ceili(player.health.maximum))
	for i: int in ticks:
		_draw_piece(i, ticks, 0.0, 1.0, EMPTY)
		_draw_piece(i, ticks, _shown - i, _lost - i, Color(color, 0.34))
		_draw_piece(i, ticks, 0.0, _shown - i, color)
	var edge := _part(0.0, 1.0, FRAME)
	edge.append(edge[0])
	draw_polyline(edge, Color(color, 0.22 + 0.6 * _hit), 1.2, true)


## Part of one tick, from 0 to 1.
func _draw_piece(tick: int, ticks: int, from: float, to: float, color: Color) -> void:
	from = clampf(from, 0.0, 1.0)
	to = clampf(to, 0.0, 1.0)
	if to - from < 0.01:
		return
	var width := (BAR.x + GAP) / ticks
	var start := tick * width
	draw_colored_polygon(_part((start + from * (width - GAP)) / BAR.x, (start + to * (width - GAP)) / BAR.x, 0.0), color)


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
