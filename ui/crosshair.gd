class_name Crosshair
extends RefCounted
## Draws the crosshairs to pick from, for the HUD and for the preview in the
## settings. To add one, add its name to STYLES and draw it in draw().

enum Style { USUAL, CROSS, CROSS_DOT, T_SHAPE, DOT, CIRCLE, CIRCLE_DOT, BLADES, CHEVRON, CORNERS, NONE }

## The first is the one made for the weapon.
const STYLES: Array[String] = ["Default", "Cross", "Cross and dot", "T shape", "Dot", "Circle", "Circle and dot",
	"Blades", "Chevron", "Corners", "None"]
const COLOR_NAMES: Array[String] = ["White", "Green", "Cyan", "Yellow", "Pink", "Red"]
const COLORS: Array[Color] = [Color.WHITE, Color(0.35, 1.0, 0.4), Color(0.3, 0.95, 1.0), Color(1.0, 0.92, 0.25),
	Color(1.0, 0.45, 0.85), Color(1.0, 0.3, 0.27)]
const OUTLINE: Color = Color(0, 0, 0, 0.6)
const LENGTH: float = 7.0
const LEAST_GAP: float = 3.0
## Between the middle and the lines while the spread is not shown.
const STILL_GAP: float = 5.0
const LAUNCHER_GAP: float = 10.0
## Half of the opening between two of the shotgun's four arcs, in radians.
const ARC_GAP: float = 0.3
## One of the sword's marks from tip to tip, like a short blade. The other is
## the same turned around.
const BLADE: PackedVector2Array = [Vector2(12.5, 9.0), Vector2(17.2, 1.8), Vector2(20.5, -9.0), Vector2(15.0, -0.2)]


static func picked_color() -> Color:
	return COLORS[GameSettings.choice(GameSettings.CROSSHAIR_COLOR)]


## spread is how far from the middle a bullet can land, in pixels. close is 0 to
## 1, how much it shows that an enemy is in reach of the sword.
static func draw(on: CanvasItem, kit: WeaponHolder.Kit, center: Vector2, spread: float, color: Color, close: float = 0.0) -> void:
	var style := GameSettings.crosshair(kit) as Style
	var zoom := GameSettings.value(GameSettings.CROSSHAIR_SIZE)
	var pellets := kit == WeaponHolder.Kit.SHOTGUN or kit == WeaponHolder.Kit.SNIPER_SHOTGUN
	var bullets := kit == WeaponHolder.Kit.GUN or kit == WeaponHolder.Kit.SNIPER
	var usual := style == Style.USUAL
	if usual:
		style = (Style.CIRCLE_DOT if pellets else Style.CROSS if bullets or kit == WeaponHolder.Kit.LAUNCHER
				else Style.BLADES if kit == WeaponHolder.Kit.SWORD else Style.DOT)
	var gap := STILL_GAP * zoom
	if kit == WeaponHolder.Kit.LAUNCHER:
		gap = LAUNCHER_GAP
	elif bullets and GameSettings.is_on(GameSettings.CROSSHAIR_SPREADS):
		gap = maxf(LEAST_GAP, spread)
	match style:
		Style.CROSS, Style.CROSS_DOT, Style.T_SHAPE:
			var ways: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]
			if style != Style.T_SHAPE:
				ways.append(Vector2.UP)
			for way: Vector2 in ways:
				line(on, center + way * gap, center + way * (gap + LENGTH * zoom), color, 2.0 * zoom)
			if style == Style.CROSS_DOT:
				_dot(on, center, 1.5 * zoom, color)
		Style.DOT:
			_dot(on, center, 2.0 * zoom, color)
		Style.CIRCLE, Style.CIRCLE_DOT:
			# Around pellets it is always as wide as they really go.
			var wide := spread if pellets else gap + 5.0 * zoom
			_circle(on, center, wide, ARC_GAP if usual else 0.0, color, zoom)
			if style == Style.CIRCLE_DOT:
				_dot(on, center, 1.7 * zoom, color)
		Style.BLADES:
			_dot(on, center, 2.0 * zoom, color)
			_blades(on, center, close, color, zoom)
		Style.CHEVRON:
			var tip := center
			var wing := Vector2(7.0, 8.0) * zoom
			_strip(on, [tip + wing * Vector2(-1, 1), tip, tip + wing], color, 2.0 * zoom)
		Style.CORNERS:
			var out := gap + 5.0 * zoom
			for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				var at := center + corner * out
				_strip(on, [at - Vector2(corner.x * 5.0 * zoom, 0), at, at - Vector2(0, corner.y * 5.0 * zoom)], color, 2.0 * zoom)


## A line with a dark edge.
static func line(on: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float = 2.0) -> void:
	var step := (to - from).normalized()
	on.draw_line(from - step, to + step, Color(OUTLINE, OUTLINE.a * color.a), width + 2.0)
	on.draw_line(from, to, color, width)


static func _strip(on: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	on.draw_polyline(points, Color(OUTLINE, OUTLINE.a * color.a), width + 2.0, true)
	on.draw_polyline(points, color, width, true)


static func _dot(on: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	on.draw_circle(center, radius + 1.4, Color(OUTLINE, OUTLINE.a * color.a), true, -1.0, true)
	on.draw_circle(center, radius, color, true, -1.0, true)


## Broken at the top, bottom and sides if there is an opening.
static func _circle(on: CanvasItem, center: Vector2, radius: float, opening: float, color: Color, zoom: float) -> void:
	var dark := Color(OUTLINE, OUTLINE.a * color.a)
	var step := 1.0 / maxf(radius, 1.0) if opening > 0.0 else 0.0
	for i: int in 4:
		var from := TAU * i / 4.0 + opening
		var to := TAU * (i + 1) / 4.0 - opening
		on.draw_arc(center, radius, from - step, to + step, 24, dark, 2.2 * zoom + 2.3, true)
	for i: int in 4:
		on.draw_arc(center, radius, TAU * i / 4.0 + opening, TAU * (i + 1) / 4.0 - opening, 24, color, 2.2 * zoom, true)


## Close in a little and turn red when an enemy is in reach.
static func _blades(on: CanvasItem, center: Vector2, close: float, color: Color, zoom: float) -> void:
	for side: float in [1.0, -1.0]:
		var points := PackedVector2Array()
		for point: Vector2 in BLADE:
			points.append(center + (point - Vector2(2.5 * close, 0.0)) * side * zoom)
		var edge := points.duplicate()
		edge.append(points[0])
		on.draw_polyline(edge, Color(OUTLINE, OUTLINE.a * color.a), 3.5, true)
		on.draw_colored_polygon(points, color)
		on.draw_polyline(edge, color, 1.0, true)
