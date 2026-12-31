class_name DamageStyle
extends RefCounted
## The looks of the damage numbers to pick from. To add one, add it to Style,
## STYLES and SIZES, and to the lists in draw().

enum Style { CLASSIC, CLEAN, ARCADE, PLATE, FIXED }

const STYLES: Array[String] = ["Classic", "Clean", "Arcade", "Plate", "By the crosshair"]
const BODY: Color = Color(1, 1, 1)
const HEAD: Color = Color(1.0, 0.80, 0.30)
const POP_TIME: float = 0.14
## Letter size for the body and for the head, by style.
const SIZES: Array[Vector2i] = [Vector2i(32, 40), Vector2i(25, 30), Vector2i(40, 52), Vector2i(20, 24), Vector2i(24, 28)]

## The lettering, with what to use on computers without the first ones.
static var serif: SystemFont = _new_font(["Times New Roman", "Times", "Liberation Serif", "Tinos", "DejaVu Serif", "serif"], 700)
static var clean: SystemFont = _new_font(["Segoe UI", "Helvetica Neue", "Arial", "Liberation Sans", "sans-serif"], 600)
static var heavy: SystemFont = _new_font(["Arial Black", "Impact", "Arial", "Liberation Sans", "sans-serif"], 900)


## Ticks of health as people write them: ½, 1, 1½.
static func in_words(ticks: float) -> String:
	var halves := ceili(ticks * 2.0 - 0.001)
	@warning_ignore("integer_division")
	var whole := halves / 2
	return ("" if whole == 0 and halves > 0 else str(whole)) + ("½" if halves % 2 else "")


## zoom is 1 for a screen 900 pixels high.
static func draw(on: CanvasItem, style: Style, amount: float, headshot: bool, side: float, since_hit: float,
		at: Vector2, zoom: float, alpha: float) -> void:
	var text := in_words(amount)
	var color := Color(HEAD if headshot else BODY, alpha)
	var letters := SIZES[style].y if headshot else SIZES[style].x
	var font: Font = serif if style == Style.CLASSIC else heavy if style == Style.ARCADE else clean
	var fresh := 1.0 - minf(since_hit / POP_TIME, 1.0)
	var pop: float = 1.0 + fresh * fresh * [0.55, 0.15, 1.1, 0.2, 0.25][style]
	var tilt := deg_to_rad(-7.0 * signf(side)) if style == Style.ARCADE else 0.0
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var start := Vector2(0.0 if style == Style.FIXED else -width * 0.5, 0.0)
	on.draw_set_transform(at, tilt, Vector2.ONE * zoom * pop)
	if style == Style.PLATE:
		# Like the health bar.
		var plate := AbilityBar.slanted(Rect2(-width * 0.5 - 9.0, -letters * 0.92, width + 18.0, letters * 1.16), 0.0, 1.0)
		on.draw_colored_polygon(plate, Color(color if headshot else HealthBar.BACK, alpha * (1.0 if headshot else HealthBar.BACK.a)))
		color = Color(HealthBar.BACK, alpha) if headshot else color
	else:
		var edge: int = [5, 3, 12, 0, 4][style]
		on.draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, edge, Color(0.03, 0.02, 0.01, (0.95 if style == Style.ARCADE else 0.7) * alpha))
	on.draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)


static func _new_font(names: PackedStringArray, weight: int) -> SystemFont:
	var made := SystemFont.new()
	made.font_names = names
	made.font_weight = weight
	return made
