class_name MatchPicker
extends VBoxContainer
## The mode and the map of the next match. Every mode is a word, every map that
## fits it is a picture. Which maps fit is in Maps.ALL. The choice itself is in Net,
## so that all pickers show the same. A second tab has the settings of the match.

signal changed

const WIDE: float = 832.0
const COLUMNS: int = 4
const GAP: int = 12
## More rows than these scroll. One more would push the buttons off the page.
const MOST_ROWS: int = 3

var _modes: Dictionary[int, Button] = {}
var _about_mode: Label
var _about_map: Label
## Only for maps with a choice.
var _weathers: HBoxContainer
var _cards: Array[Card] = []
var _scroll: ScrollContainer
var _options: OptionsPage
## The maps, and the settings.
var _tabs: Array[Button] = []
var _shows_options: bool = false


## Without modes it is for playing alone, where every map fits.
func _init(with_modes: bool = true) -> void:
	add_theme_constant_override(&"separation", 12)
	custom_minimum_size.x = WIDE
	if with_modes:
		_add_modes()
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_theme_constant_override(&"separation", 24)
	add_child(line)
	for with_options: bool in [false, true]:
		_tabs.append(MenuStyle.tab(line, "Settings" if with_options else "Map", show_options.bind(with_options)))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 0)
	grid.add_theme_constant_override(&"v_separation", GAP)
	_scroll.add_child(grid)
	for i: int in Maps.ALL.size():
		var card := Card.new(i)
		card.pressed.connect(func() -> void:
			Net.next_map = i
			Net.next_weather = Maps.fitting_weather(i, Net.next_weather)
			changed.emit())
		grid.add_child(card)
		_cards.append(card)
	_about_map = MenuStyle.text(self, "", 16, MenuStyle.QUIET)
	_weathers = HBoxContainer.new()
	_weathers.add_theme_constant_override(&"separation", 12)
	add_child(_weathers)
	_options = OptionsPage.new()
	_options.changed.connect(func() -> void: changed.emit())
	add_child(_options)
	show_options(false)


func _add_modes() -> void:
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_PASS
	flow.add_theme_constant_override(&"h_separation", 12)
	flow.add_theme_constant_override(&"v_separation", 8)
	add_child(flow)
	for i: int in MatchRules.MODES.size():
		_modes[i] = MenuStyle.button(flow, MatchRules.MODES[i].name, func() -> void:
			Net.next_mode = i
			Net.next_map = Maps.fitting(Net.next_map, MatchRules.key_of(i))
			Net.next_weather = Maps.fitting_weather(Net.next_map, Net.next_weather)
			changed.emit())
	_about_mode = MenuStyle.text(self, "", 16, MenuStyle.QUIET)


func show_options(on: bool) -> void:
	_shows_options = on
	_scroll.visible = not on
	_about_map.visible = not on
	_options.visible = on
	_show_weathers()
	for i: int in _tabs.size():
		MenuStyle.mark_tab(_tabs[i], (i == 1) == on)


func show_choice() -> void:
	var key := MatchRules.key_of(Net.next_mode) if _about_mode else MatchOptions.ALONE
	_options.show_mode(key)
	var count: int = Net.next_options.get(key, {}).size()
	_tabs[1].text = "Settings  (%d changed)" % count if count else "Settings"
	var fitting := Maps.for_mode()
	if _about_mode:
		fitting = Maps.for_mode(MatchRules.key_of(Net.next_mode))
		_about_mode.text = MatchRules.MODES[Net.next_mode].about
		for i: int in _modes:
			MenuStyle.fill(_modes[i], i == Net.next_mode)
	for i: int in _cards.size():
		_cards[i].visible = i in fitting
		_cards[i].on = i == Net.next_map
	var rows := clampi(ceili(float(fitting.size()) / COLUMNS), 1, MOST_ROWS)
	_scroll.custom_minimum_size.y = rows * (Card.HIGH + GAP) - GAP
	_about_map.text = Maps.ALL[Net.next_map].about
	_show_weathers()


func _show_weathers() -> void:
	var names := Maps.weathers_of(Net.next_map)
	_weathers.visible = not names.is_empty() and not _shows_options
	while _weathers.get_child_count() < names.size():
		var i := _weathers.get_child_count()
		MenuStyle.button(_weathers, "", func() -> void:
			Net.next_weather = i
			changed.emit())
	for i: int in _weathers.get_child_count():
		var button := _weathers.get_child(i) as Button
		button.visible = i < names.size()
		if button.visible:
			button.text = names[i]
			MenuStyle.fill(button, i == Net.next_weather)


## One map: its picture on a slanted piece, with its name below.
class Card:
	extends BaseButton

	const HIGH: float = 112.0
	const PICTURE: float = 86.0
	const SPEED: float = 16.0

	var map: int = 0
	var on: bool = false
	var _picture: Texture2D
	var _share: float = 0.0

	func _init(which: int) -> void:
		map = which
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_PASS  # The wheel scrolls here too.
		custom_minimum_size = Vector2(WIDE / COLUMNS, HIGH)
		tooltip_text = Maps.ALL[map].about
		var path := Maps.CARD % Maps.scene_of(map)
		if ResourceLoader.exists(path):
			_picture = load(path)

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_share = lerpf(_share, 1.0 if on else 0.45 if is_hovered() else 0.0, 1.0 - exp(-SPEED * delta))
			queue_redraw()

	func _draw() -> void:
		var lean := MenuStyle.SLANT * PICTURE
		var right := size.x - GAP
		var shape := PackedVector2Array([Vector2(lean, 1), Vector2(right, 1), Vector2(right - lean, PICTURE), Vector2(0, PICTURE)])
		if _picture:
			# Cut out of the middle, whatever shape the picture has.
			var scale_now := maxf(right / _picture.get_width(), PICTURE / _picture.get_height())
			var shown := Vector2(right, PICTURE) / (_picture.get_size() * scale_now)
			var places := PackedVector2Array()
			for corner: Vector2 in shape:
				places.append(corner / Vector2(right, PICTURE) * shown + (Vector2.ONE - shown) * 0.5)
			draw_colored_polygon(shape, Color(Color.WHITE * lerpf(0.62, 1.0, _share), 1.0), places, _picture)
		else:
			draw_colored_polygon(shape, Color(1, 1, 1, 0.08))
		shape.append(shape[0])
		draw_polyline(shape, Color(1, 1, 1, lerpf(0.25, 1.0, _share)), lerpf(1.2, 2.6, _share), true)
		draw_string(MenuStyle.BOLD if on else MenuStyle.PLAIN, Vector2(2, PICTURE + 21), Maps.ALL[map].name, HORIZONTAL_ALIGNMENT_LEFT, right, 17,
				Color(1, 1, 1, lerpf(0.65, 1.0, _share)))
