class_name TiedSign
extends Control
## Tells you that a bola holds your legs and for how long, below the crosshair:
## a bola, two words, and a bar that runs out. Only reads the simulation.

const WORDS: String = "Legs tied"
## From the middle of a screen that is 900 high.
const BELOW: float = 150.0
const BAR: Vector2 = Vector2(190.0, 7.0)
const COME_TIME: float = 0.10
const GO_TIME: float = 0.18
const LEATHER: Color = Color(0.86, 0.42, 0.34)

@export var player: Player

## 0 is away, 1 is all there.
var _share: float = 0.0
var _left: float = 0.0
var _caught: bool = false


func _ready() -> void:
	visible = false


func _process(delta: float) -> void:
	var caught := player.abilities.data != null and player.abilities.is_wrapped() and player.health.is_alive()
	if not caught and not visible:
		_caught = false
		return
	if caught != _caught:
		_caught = caught
		if caught:
			WorldSounds.tell(&"bola_wrap", -5.0)
		elif player.health.is_alive():
			WorldSounds.tell(&"bola_free", -9.0)
	_left = player.abilities.data.bola_ticks * Ticks.DELTA if caught else 0.0
	_share = move_toward(_share, 1.0 if caught else 0.0, delta / (COME_TIME if caught else GO_TIME))
	if not player.health.is_alive():
		_share = 0.0
	visible = _share > 0.0
	queue_redraw()


func _draw() -> void:
	var zoom := size.y / 900.0
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.5 + BELOW * zoom), 0.0, Vector2.ONE * zoom * lerpf(1.25, 1.0, smoothstep(0.0, 1.0, _share)))
	var see := smoothstep(0.0, 1.0, _share)
	var plate := Rect2(-120.0, -27.0, 240.0, 52.0)
	draw_colored_polygon(AbilityBar.slanted(plate, 0.0, 1.0), Color(HealthBar.BACK, HealthBar.BACK.a * see))
	draw_bola(self, Vector2(-82.0, -9.0), 11.0, Color(1, 1, 1, see), Color(LEATHER, see))
	var font := MenuStyle.BOLD
	draw_string(font, Vector2(-56.0, -2.0), WORDS, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, see))
	var time := "%.1f" % _left
	var wide := font.get_string_size(time, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, Vector2(95.0 - wide, -2.0), time, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, see))
	var bar := Rect2(-BAR.x * 0.5, 9.0, BAR.x, BAR.y)
	draw_colored_polygon(AbilityBar.slanted(bar, 0.0, 1.0), Color(1, 1, 1, 0.16 * see))
	var full := _left / player.abilities.bola_tuning.wrap_time
	if full > 0.01:
		draw_colored_polygon(AbilityBar.slanted(bar, 0.0, minf(full, 1.0)), Color(1, 1, 1, see))


## A small bola: three balls on cords around a knot.
static func draw_bola(on: CanvasItem, middle: Vector2, radius: float, cord: Color, ball: Color) -> void:
	for i: int in 3:
		var out := Vector2.UP.rotated(TAU * (i + 0.15) / 3.0) * radius
		on.draw_line(middle, middle + out, cord, 1.8, true)
		on.draw_circle(middle + out, radius * 0.42, ball, true, -1.0, true)
	on.draw_circle(middle, radius * 0.20, cord, true, -1.0, true)
