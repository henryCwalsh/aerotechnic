class_name HitMarker
extends RefCounted
## Draws the marks for a hit to pick from, for the HUD and for the preview in
## the settings. To add one, add its name to STYLES and draw it in draw().

enum Style { CROSS, SLIM, BURST, RING, DIAMOND, BRACKETS, NONE }

const STYLES: Array[String] = ["Cross", "Slim", "Burst", "Ring", "Diamond", "Brackets", "None"]
const TIME: float = 0.18
const KILL_TIME: float = TIME * 1.8
const BODY: Color = Color.WHITE
const HEAD: Color = Color(1.0, 0.82, 0.25)
const KILL: Color = Color(1.0, 0.3, 0.25)
const DIAGONALS: Array[Vector2] = [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]


static func color_of(killed: bool, headshot: bool) -> Color:
	return KILL if killed else HEAD if headshot else BODY


## left goes from 1 to 0 while it is on the screen.
static func draw(on: CanvasItem, center: Vector2, color: Color, headshot: bool, left: float) -> void:
	var zoom := GameSettings.value(GameSettings.HIT_SIZE)
	var more := 1.3 if headshot else 1.0
	var gone := 1.0 - left
	var faded := Color(color, color.a * minf(1.0, left * 2.0))
	match GameSettings.choice(GameSettings.HIT_STYLE):
		Style.CROSS:
			for way: Vector2 in DIAGONALS:
				Crosshair.line(on, center + way * 9.0 * zoom, center + way * (22.0 if headshot else 17.0) * zoom, color, 2.0 * zoom)
		Style.SLIM:
			# Closes in quickly, then fades.
			var from := (7.0 + 5.0 * maxf(0.0, 1.0 - gone * 4.0)) * zoom
			for way: Vector2 in DIAGONALS:
				var start := center + way * from
				var end := center + way * (from + 5.0 * more * zoom)
				on.draw_line(start, end, Color(0, 0, 0, 0.45 * faded.a), 2.6, true)
				on.draw_line(start, end, faded, 1.3, true)
		Style.BURST:
			for i: int in 8:
				var way := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
				var from := (10.0 + 14.0 * more * (1.0 - left * left)) * zoom
				Crosshair.line(on, center + way * from, center + way * (from + 7.0 * more * left * zoom), faded, 2.0 * zoom)
		Style.RING:
			var radius := (11.0 + 9.0 * more * (1.0 - left * left)) * zoom
			on.draw_arc(center, radius, 0.0, TAU, 48, Color(0, 0, 0, 0.45 * faded.a), 3.0 * zoom + 2.0, true)
			on.draw_arc(center, radius, 0.0, TAU, 48, faded, 3.0 * zoom, true)
		Style.DIAMOND:
			var size := 14.0 * more * zoom
			for way: Vector2 in DIAGONALS:
				var middle := center + way * size * 0.5
				var along := Vector2(way.x, -way.y) * size * 0.27
				Crosshair.line(on, middle - along, middle + along, faded, 2.0 * zoom)
		Style.BRACKETS:
			var out := (15.0 - 4.0 * minf(1.0, gone * 4.0)) * more * zoom
			for side: float in [-1.0, 1.0]:
				var points := PackedVector2Array([center + Vector2((out - 4.0 * zoom) * side, -out), center + Vector2(out * side, -out),
						center + Vector2(out * side, out), center + Vector2((out - 4.0 * zoom) * side, out)])
				on.draw_polyline(points, Color(0, 0, 0, 0.5 * faded.a), 2.0 * zoom + 2.0, true)
				on.draw_polyline(points, faded, 2.0 * zoom, true)
