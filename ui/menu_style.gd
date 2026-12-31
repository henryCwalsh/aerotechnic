class_name MenuStyle
extends RefCounted
## The look of every menu: white on black, sharp and slanted like the health bar.
## Give a screen theme() and everything in it follows.

const PLAIN: FontFile = preload("res://ui/fonts/barlow_medium.ttf")
const BOLD: FontFile = preload("res://ui/fonts/barlow_semibold.ttf")
## Sideways for each pixel up, as in the health bar.
const SLANT: float = 0.28
## Something that is not picked or explains something else.
const QUIET: float = 0.5
const STATES: Array[StringName] = [&"normal", &"hover", &"pressed"]

static var _theme: Theme
static var _title: FontVariation


## The slanted, wide letters of the name of the game and of each screen.
static func title_font() -> FontVariation:
	if _title == null:
		_title = FontVariation.new()
		_title.base_font = BOLD
		_title.variation_transform = Transform2D(Vector2(1.0, 0.2), Vector2.DOWN, Vector2.ZERO)
		_title.spacing_glyph = 5
	return _title


static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	_theme.default_font = PLAIN
	_theme.default_font_size = 17
	for state: StringName in STATES:
		_theme.set_stylebox(state, &"Button", plate(false, state == &"hover", 6))
	var off := plate(false, false, 6)
	off.border_color.a = 0.12
	_theme.set_stylebox(&"disabled", &"Button", off)
	_theme.set_stylebox(&"focus", &"Button", StyleBoxEmpty.new())
	_theme.set_color(&"font_color", &"Button", Color.WHITE)
	_theme.set_color(&"font_disabled_color", &"Button", Color(1, 1, 1, 0.3))
	for state: StringName in [&"normal", &"focus", &"read_only"]:
		_theme.set_stylebox(state, &"LineEdit", _underline(0.9 if state == &"focus" else 0.3))
	_theme.set_color(&"font_placeholder_color", &"LineEdit", Color(1, 1, 1, 0.35))
	_theme.set_color(&"selection_color", &"LineEdit", Color(1, 1, 1, 0.3))
	_theme.set_stylebox(&"slider", &"HSlider", _track(0.18))
	_theme.set_stylebox(&"grabber_area", &"HSlider", _track(0.85))
	_theme.set_stylebox(&"grabber_area_highlight", &"HSlider", _track(1.0))
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		_theme.set_icon(state, &"HSlider", _piece(Vector2i(15, 20), 1.0, 0.0))
	for type: Array in [[&"checked", 1.0], [&"unchecked", 0.0]]:
		_theme.set_icon(type[0], &"CheckBox", _piece(Vector2i(26, 18), type[1], 1.0))
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]:
		_theme.set_stylebox(state, &"CheckBox", StyleBoxEmpty.new())
	_theme.set_color(&"font_pressed_color", &"CheckBox", Color.WHITE)
	_theme.set_constant(&"h_separation", &"CheckBox", 10)
	var tip := StyleBoxFlat.new()
	tip.bg_color = Color(0.015, 0.015, 0.02, 0.96)
	tip.border_color = Color(1, 1, 1, 0.3)
	tip.set_border_width_all(1)
	tip.set_content_margin_all(8)
	_theme.set_stylebox(&"panel", &"TooltipPanel", tip)
	_theme.set_font_size(&"font_size", &"TooltipLabel", 15)
	return _theme


## Behind a button. Filled is for the one that matters most, or is picked.
static func plate(filled: bool, lit: bool, inside: float = 0.0) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.skew = Vector2(SLANT, 0)
	made.bg_color = Color(1, 1, 1, 1.0 if lit else 0.92) if filled else Color(1, 1, 1, 0.14 if lit else 0.05)
	made.border_color = Color(1, 1, 1, 0.9 if filled or lit else 0.3)
	made.set_border_width_all(1)
	if inside > 0.0:
		made.set_content_margin_all(inside)
		made.content_margin_left = inside * 2.0
		made.content_margin_right = inside * 2.0
	return made


## White with black letters, or back to normal.
static func fill(button: Button, filled: bool, inside: float = 6.0) -> void:
	for state: StringName in STATES:
		button.add_theme_stylebox_override(state, plate(filled, state == &"hover", inside))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		button.add_theme_color_override(state, Color.BLACK if filled else Color.WHITE)


static func button(parent: Node, text: String, action: Callable = Callable(), filled: bool = false) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	if filled:
		fill(made, true)
	if action.is_valid():
		made.pressed.connect(action)
	parent.add_child(made)
	return made


## Words with a line below them while they are picked.
static func tab(parent: Node, words: String, action: Callable) -> Button:
	var made := button(parent, words, action)
	made.add_theme_font_size_override(&"font_size", 22)
	mark_tab(made, false)
	return made


static func mark_tab(made: Button, on: bool) -> void:
	for state: StringName in STATES:
		var line := _underline(1.0 if on else 0.0)
		line.border_width_bottom = 3
		made.add_theme_stylebox_override(state, line)
	made.add_theme_color_override(&"font_color", Color(1, 1, 1, 1.0 if on else QUIET))


static func text(parent: Node, words: String, font_size: int = 17, alpha: float = 1.0) -> Label:
	var made := Label.new()
	made.text = words
	made.modulate.a = alpha
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(made)
	return made


## The name of a screen or of the game.
static func title(parent: Node, words: String, font_size: int) -> Label:
	var made := text(parent, words.to_upper(), font_size)
	made.add_theme_font_override(&"font", title_font())
	return made


static func _underline(alpha: float) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = Color(1, 1, 1, 0.0)
	made.border_color = Color(1, 1, 1, alpha)
	made.border_width_bottom = 1
	made.content_margin_left = 0
	made.content_margin_right = 0
	made.content_margin_top = 5
	made.content_margin_bottom = 7
	return made


static func _track(alpha: float) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = Color(1, 1, 1, alpha)
	made.content_margin_top = 1.5
	made.content_margin_bottom = 1.5
	return made


## A small slanted piece, filled this much and with this strong an edge.
static func _piece(area: Vector2i, inner: float, edge: float) -> ImageTexture:
	var image := Image.create_empty(area.x, area.y, false, Image.FORMAT_RGBA8)
	var lean := SLANT * area.y
	for y: int in area.y:
		var left := lean * (1.0 - (y + 0.5) / area.y)
		for x: int in area.x:
			# From the nearest edge, so it is smooth.
			var in_x := minf(x + 0.5 - left, left + area.x - lean - x - 0.5)
			var cover := clampf(in_x + 0.5, 0.0, 1.0)
			var rim := 1.0 - clampf(minf(in_x, minf(y + 0.5, area.y - y - 0.5)) - 1.0, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, cover * maxf(inner, edge * rim)))
	return ImageTexture.create_from_image(image)


## A line of the main menu: only big letters, until a slanted white piece slides
## in behind them.
class Entry:
	extends BaseButton

	const LETTERS: int = 40
	const HIGH: float = 58.0
	const SPEED: float = 16.0
	## The stripe that slides out of the end of the plate once it is chosen.
	const STRIPE: Color = Color(0.9, 0.13, 0.16)
	const STRIPE_WIDE: float = 9.0
	const STRIPE_GAP: float = 6.0
	const STRIPE_SPEED: float = 11.0

	var words: String = ""
	## Its page is open.
	var on: bool = false
	## The arrow keys are on it.
	var aimed: bool = false
	var _share: float = 0.0
	var _chosen: float = 0.0

	func _init(shown: String) -> void:
		words = shown
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(BOLD.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x + 52.0, HIGH)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_share = lerpf(_share, 1.0 if on or aimed or is_hovered() else 0.0, 1.0 - exp(-SPEED * delta))
			_chosen = lerpf(_chosen, 1.0 if on or is_pressed() else 0.0, 1.0 - exp(-STRIPE_SPEED * delta))
			queue_redraw()

	func _draw() -> void:
		var lean := SLANT * size.y
		if _share > 0.01:
			var right := lean + (size.x - lean) * _share
			if _chosen > 0.01:
				# From under the plate, which is drawn over it.
				var end := right + (STRIPE_GAP + STRIPE_WIDE) * _chosen
				var red := Color(STRIPE, minf(1.0, _share * 1.5))
				draw_colored_polygon(PackedVector2Array([Vector2(end - STRIPE_WIDE, 0), Vector2(end, 0),
						Vector2(end - lean, size.y), Vector2(end - STRIPE_WIDE - lean, size.y)]), red)
				for x: float in [end - STRIPE_WIDE, end]:
					draw_line(Vector2(x, 0), Vector2(x - lean, size.y), red, 1.0, true)
			var color := Color(1, 1, 1, minf(1.0, _share * 1.5))
			draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(right, 0), Vector2(right - lean, size.y), Vector2(0, size.y)]), color)
			for x: float in [0.0, right - lean]:  # Smooth slants.
				draw_line(Vector2(x + lean, 0), Vector2(x, size.y), color, 1.0, true)
		var line := size.y * 0.5 + (BOLD.get_ascent(LETTERS) - BOLD.get_descent(LETTERS)) * 0.5
		# In the way of the plate as it comes, not all at once.
		var ink := Color(1, 1, 1, 0.8).lerp(Color.BLACK, smoothstep(0.3, 0.7, _share))
		draw_string(BOLD, Vector2(26.0 * _share, line), words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, ink)


## On is a white half on the right, off a faint one on the left.
class Toggle:
	extends BaseButton

	var on: bool = false:
		set(value):
			on = value
			queue_redraw()
	var _share: float = -1.0

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(50, 18)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _process(delta: float) -> void:
		var goal := 1.0 if on else 0.0
		if is_visible_in_tree() and _share != goal:
			_share = goal if _share < 0.0 else move_toward(_share, goal, delta / 0.09)
			queue_redraw()

	func _draw() -> void:
		var share := maxf(_share, 0.0)
		var edge := _part(0.0, 1.0, 0.0)
		edge.append(edge[0])
		draw_polyline(edge, Color(1, 1, 1, 0.8 if is_hovered() else lerpf(0.3, 0.6, share)), 1.2, true)
		draw_colored_polygon(_part(0.5 * share, 0.5 + 0.5 * share, 3.5), Color(1, 1, 1, lerpf(0.28, 1.0, share)))

	func _part(from: float, to: float, inside: float) -> PackedVector2Array:
		var lean := SLANT * size.y
		var wide := size.x - lean
		var left := wide * from + inside
		var right := wide * to - inside
		var over := SLANT * inside
		return PackedVector2Array([Vector2(left + lean - over, inside), Vector2(right + lean - over, inside),
				Vector2(right + over, size.y - inside), Vector2(left + over, size.y - inside)])


## Goes one back or on.
class Arrow:
	extends BaseButton

	var way: int = 1
	var tall: float = 6.0

	func _init(to: int, half_height: float = 6.0) -> void:
		way = to
		tall = half_height
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(28, 28)
		mouse_filter = Control.MOUSE_FILTER_PASS  # The wheel works here too.

	func _draw() -> void:
		var middle := size * 0.5
		var points := PackedVector2Array([middle + Vector2(-0.4 * tall * way, -tall), middle + Vector2(0.4 * tall * way, 0), middle + Vector2(-0.4 * tall * way, tall)])
		draw_polyline(points, Color(1, 1, 1, 1.0 if is_hovered() else 0.55), clampf(tall * 0.1, 1.8, 3.0), true)
