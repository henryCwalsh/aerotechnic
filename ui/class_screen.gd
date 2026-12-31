class_name ClassScreen
extends Control
## Choose a class. Opens after the start screen, then with Tab.
## The loadout screen comes next.
## Also shows the scores while in a game with others.

const CARD: Vector2 = Vector2(294, 440)
## The screen is laid out for a window this wide, and shrinks in smaller ones.
const WIDTH: float = 1600.0
const DIM: Color = Color(0.03, 0.04, 0.06, 0.82)
const ACCENT: Color = Color(1.0, 0.92, 0.2)

@export var player: Player
@export var menu: MultiplayerMenu
@export var loadout_screen: LoadoutScreen

var _cards: Array[Button] = []
## [label, move] for every key on the cards, because an Avatar's can change.
var _keys: Array[Array] = []
var _middle: CenterContainer
var _scores: GridContainer
var _hint: Label
## What the start screen wants done after the first choice.
var _then: Callable


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	resized.connect(_fit)
	_fit()
	Net.roster_changed.connect(_list_scores)
	hide()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_TAB:
		if not Net.started:
			return
		if visible:
			close()
		else:
			open()
	elif not visible:
		return
	elif key.physical_keycode == KEY_ESCAPE:
		close()
	elif key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + Classes.ALL.size():
		choose(key.physical_keycode - KEY_1)
	elif key.physical_keycode == KEY_M:
		hide()  # The multiplayer menu opens instead.
		return
	else:
		return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DIM)


func open() -> void:
	menu.hide_panel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i: int in _cards.size():
		_cards[i].add_theme_stylebox_override(&"normal", _style(0.13, i == Classes.chosen))
	_hint.text = "Click a class or press its number" + (".  Tab closes this." if Net.started else ".  Esc goes back.")
	for key: Array in _keys:
		(key[0] as Label).text = _key_names(key[1])
	_list_scores()
	show()


func open_before(action: Callable) -> void:
	_then = action
	open()


func close() -> void:
	hide()
	if not Net.started:
		menu.open()  # Back to the start screen without choosing.
		return
	player.input.capture_mouse()


## An Avatar has a screen of its own for weapons. Every other class picks two.
func choose(index: int) -> void:
	if Classes.ALL[index].loadout == Classes.AVATAR:
		AvatarScreen.offer()
		settle(index)
	else:
		hide()
		loadout_screen.open_for(index)


## The class and its weapons are chosen.
func settle(index: int) -> void:
	Classes.chosen = index
	if _then.is_valid():
		var action := _then
		_then = Callable()
		hide()
		action.call()
		return
	close()


func _build() -> void:
	_middle = CenterContainer.new()
	_middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_middle)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 16)
	_middle.add_child(rows)
	_text(rows, "Choose your class", 32, HORIZONTAL_ALIGNMENT_CENTER)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override(&"separation", 22)
	rows.add_child(line)
	for i: int in Classes.ALL.size():
		line.add_child(_new_card(i))
	_hint = _text(rows, "", 16, HORIZONTAL_ALIGNMENT_CENTER)
	_hint.modulate.a = 0.7
	_scores = GridContainer.new()
	_scores.columns = 4
	_scores.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_scores.add_theme_constant_override(&"h_separation", 40)
	rows.add_child(_scores)


## Never larger than usual, so big windows look the same as before.
func _fit() -> void:
	var share := minf(1.0, size.x / WIDTH)
	_middle.scale = Vector2.ONE * share
	_middle.position = Vector2.ZERO
	_middle.size = size / share


static func _key_names(move: Array) -> String:
	var keys := AbilityBar.key_name(move[0])
	return keys if move.size() <= 2 else keys + ", " + AbilityBar.key_name(move[2])


func _new_card(index: int) -> Button:
	var info: Dictionary = Classes.ALL[index]
	var card := Button.new()
	card.custom_minimum_size = CARD
	card.focus_mode = Control.FOCUS_NONE
	card.add_theme_stylebox_override(&"hover", _style(0.2, true))
	card.add_theme_stylebox_override(&"pressed", _style(0.1, true))
	card.pressed.connect(choose.bind(index))
	_cards.append(card)
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override(&"separation", 8)
	card.add_child(rows)
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	var picture := TextureRect.new()
	picture.texture = load(info.picture)
	picture.custom_minimum_size = Vector2(0, 130)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(picture)
	_text(rows, "%d   %s" % [index + 1, info.name], 26)
	_text(rows, info.about, 16).modulate.a = 0.7
	for move: Array in info.moves:
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_child(line)
		_text(line, move[1], 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var keys := _text(line, _key_names(move), 16)
		keys.modulate = ACCENT
		_keys.append([keys, move])
	return card


func _list_scores() -> void:
	for old: Node in _scores.get_children():
		old.free()
	if not Net.is_online():
		return
	for title: String in ["Player", "Score", "Kills", "Deaths"]:
		_text(_scores, title, 16).modulate.a = 0.6
	var teams: bool = MatchRules.MODES[Net.game_mode].teams
	var entries: Array = Net.roster.values()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if teams and a.team != b.team:
			return a.team < b.team
		if a.score != b.score:
			return a.score > b.score
		return a.kills > b.kills if a.kills != b.kills else a.deaths < b.deaths)
	for entry: Dictionary in entries:
		var title := _text(_scores, entry.name, 18)
		if teams:
			title.modulate = MatchRules.TEAM_COLORS[entry.team].lightened(0.35)
		_text(_scores, str(entry.score), 18, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(_scores, str(entry.kills), 18, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(_scores, str(entry.deaths), 18, HORIZONTAL_ALIGNMENT_RIGHT)


func _style(shade: float, outlined: bool) -> StyleBoxFlat:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(shade, shade * 1.15, shade * 1.4, 0.96)
	back.set_corner_radius_all(10)
	back.border_color = ACCENT if outlined else Color(1, 1, 1, 0.12)
	back.set_border_width_all(2)
	return back


func _text(parent: Node, text: String, font_size: int,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label
