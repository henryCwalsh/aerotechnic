class_name FpsCounter
extends Control
## How many frames a second the game draws, small in the top left corner. Off
## until the settings turn it on. The debug menu stands in the same corner and
## has a line of its own for this, so then this one makes way.

## The number is the average over this long, so that it can be read.
const PERIOD: float = 0.5
const PLACE: Vector2 = Vector2(16, 28)
const FONT_SIZE: int = 18
const COLOR: Color = Color(1, 1, 1, 0.9)
const OUTLINE: Color = Color(0, 0, 0, 0.7)

var shown: int = 0

var _frames: int = 0
var _time: float = 0.0


func _process(delta: float) -> void:
	visible = GameSettings.is_on(GameSettings.SHOW_FPS) and not GameSettings.is_on(GameSettings.DEBUG_MENU)
	# In real time: the final kill plays in slow motion.
	_time += delta / maxf(Engine.time_scale, 0.001)
	_frames += 1
	if _time < PERIOD:
		return
	shown = roundi(_frames / _time)
	_frames = 0
	_time = 0.0
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var text := "%d FPS" % shown
	draw_string_outline(font, PLACE, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 5, OUTLINE)
	draw_string(font, PLACE, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COLOR)
