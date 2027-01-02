class_name MapIcons
## The signs on the minimap, drawn on any CanvasItem. They are much smaller than the
## ones of MatchHud and have no thin lines. half is half their size in pixels.

const INK: Color = Color(0.015, 0.015, 0.02, 0.85)
## In a square from -1 to 1. Down is positive.
const ARROW: Array[Vector2] = [Vector2(0, -1.25), Vector2(0.9, 0.95), Vector2(0, 0.45), Vector2(-0.9, 0.95)]
const DIAMOND: Array[Vector2] = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
const FLAG: Array[Vector2] = [Vector2(-0.75, -1), Vector2(0.95, -0.45), Vector2(-0.4, 0.15), Vector2(-0.4, 1), Vector2(-0.75, 1)]
const TAG: Array[Vector2] = [Vector2(-0.35, -0.95), Vector2(0.35, -0.95), Vector2(0.65, -0.5), Vector2(0.65, 0.95), Vector2(-0.65, 0.95), Vector2(-0.65, -0.5)]
const CROWN: Array[Vector2] = [Vector2(-1, -0.7), Vector2(-0.4, 0.0), Vector2(0, -0.95), Vector2(0.4, 0.0), Vector2(1, -0.7), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)]
const UP: Array[Vector2] = [Vector2(0, -1), Vector2(1, 0.7), Vector2(-1, 0.7)]


## turn is clockwise.
static func shape(on: CanvasItem, points: Array[Vector2], at: Vector2, half: float, color: Color, turn: float = 0.0) -> void:
	var made := PackedVector2Array()
	for point: Vector2 in points:
		made.append(at + (point * half).rotated(turn))
	var edge := made.duplicate()
	edge.append(edge[0])
	edge.append(edge[1])
	on.draw_polyline(edge, Color(INK, INK.a * color.a), half * 0.5 + 1.0, true)
	on.draw_colored_polygon(made, color)
	on.draw_polyline(edge, color, 1.0, true)  # Smooth edges.


static func dot(on: CanvasItem, at: Vector2, half: float, color: Color) -> void:
	on.draw_circle(at, half + maxf(1.0, half * 0.25), Color(INK, INK.a * color.a), true, -1.0, true)
	on.draw_circle(at, half, color, true, -1.0, true)


static func ring(on: CanvasItem, at: Vector2, half: float, color: Color) -> void:
	on.draw_arc(at, half, 0.0, TAU, 32, Color(INK, INK.a * color.a), half * 0.75, true)
	on.draw_arc(at, half, 0.0, TAU, 32, color, half * 0.38, true)


## A letter on a tile, for a place with a name.
static func letter(on: CanvasItem, at: Vector2, half: float, text: String, color: Color) -> void:
	var tile := Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2.0)
	on.draw_colored_polygon(AbilityBar.slanted(tile, 0.0, 1.0, maxf(1.0, half * 0.2)), Color(INK, INK.a * color.a))
	on.draw_colored_polygon(AbilityBar.slanted(tile, 0.0, 1.0), color)
	write(on, at + Vector2(0.0, half * 0.68), text, roundi(half * 1.9), INK if color.get_luminance() > 0.45 else Color.WHITE, 0.0)


## Centered on at.x, with at.y on the baseline.
static func write(on: CanvasItem, at: Vector2, text: String, letters: int, color: Color, outline: float = 0.6) -> void:
	letters = maxi(letters, 1)
	var start := at - Vector2(width(text, letters) * 0.5, 0.0)
	if outline > 0.0:
		on.draw_string_outline(MenuStyle.BOLD, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, maxi(3, letters / 4), Color(0, 0, 0, outline * color.a))
	on.draw_string(MenuStyle.BOLD, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)


static func width(text: String, letters: int) -> float:
	return MenuStyle.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
