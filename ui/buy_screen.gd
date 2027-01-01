class_name BuyScreen
extends Control
## The buy phase: first one of the two wall moves, then an ability. Opens by
## itself at the start of every game, and with B to buy more. What things cost is
## up to AbilityShop. In a game where everything is unlocked, all of it is free
## and the saved builds can be used.

const LAYOUT: Vector2 = Vector2(1600, 900)
const DIM: Color = LoadoutScreen.DIM
const WARNING: Color = Color(1.0, 0.42, 0.42)
const SAVES: int = 3
const NOTE_TIME: float = 4.0
enum Step { MOBILITY, ABILITIES }

@export var player: Player
@export var menu: MultiplayerMenu
@export var loadout_screen: LoadoutScreen

var build: AvatarBuild = AvatarBuild.new()
var step: int = Step.MOBILITY
## Opens by itself once in every game. Each game loads the map and this screen again.
var _offered: bool = true
## It is open for the start of a game, where the one free ability is picked.
var _starting: bool = false
## The cards of each step.
var _shops: Array[ShopCards] = [ShopCards.new(AbilityShop.WALLS), ShopCards.new(AbilityShop.ABILITIES + AbilityShop.EXTRAS)]
var _page: Control
var _title: Label
var _about: Label
var _note: Label
var _note_time_left: float = 0.0
var _marks: Array[ColorRect] = []
var _back: Button
var _next: Button
var _saves: Control
var _load_buttons: Array[Button] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = MenuStyle.theme()
	hide()
	_build_screen()
	resized.connect(_fit)
	_fit()
	for shop: ShopCards in _shops:
		shop.wanted.connect(buy)
	Net.roster_changed.connect(func() -> void:
		if visible:
			_fill())  # There may be new points.


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DIM)


func _process(delta: float) -> void:
	if _offered and Net.started and player.is_avatar() and _is_free():
		open()
		_starting = true
		show_step(Step.MOBILITY)
	if visible:
		_note_time_left = maxf(0.0, _note_time_left - delta)
		_note.modulate.a = minf(1.0, _note_time_left)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible:
		if event.is_action_pressed(&"avatar_builder") and Net.started and player.is_avatar() and _is_free():
			open()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"open_menu"):
		put_away()  # The menu opens instead.
		return
	if event.is_action_pressed(&"open_weapons"):
		loadout_screen.open()
	elif event.is_action_pressed(&"avatar_builder"):
		close()
	elif key and key.pressed and not key.echo:
		match key.physical_keycode:
			KEY_ESCAPE: close()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: go_on()
	get_viewport().set_input_as_handled()


## Goes straight to the abilities when the wall move is already there.
func open() -> void:
	_offered = false
	_starting = false
	build = player.build.copy()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_note.text = ""
	var has_wall := AbilityShop.WALLS.any(func(one: StringName) -> bool: return build.switches[one])
	show_step(Step.ABILITIES if has_wall else Step.MOBILITY)
	show()


func close() -> void:
	put_away()
	player.input.capture_mouse()


func put_away() -> void:
	hide()


func show_step(which: int) -> void:
	step = which
	_fill()


## To the abilities, and from there into the game.
func go_on() -> void:
	if step == Step.MOBILITY:
		show_step(Step.ABILITIES)
	else:
		close()


## No other screen is open.
func _is_free() -> bool:
	return not player.slow_pace and not visible and not loadout_screen.visible and not menu.is_open() and not DeathReplay.playing


## Buys an ability or a wall move, or gives it back.
func buy(what: StringName) -> void:
	var earned := Net.earned()
	var have := AbilityShop.owned(build)
	if _swaps() and what in AbilityShop.ABILITIES and what not in have:
		AbilityShop.trade(build, have[0], earned)
	var problem := AbilityShop.trade(build, what, earned)
	if problem:
		_say(problem, WARNING)
		return
	_note.text = ""
	_apply()


## At the start, clicking another ability changes the free one.
func _swaps() -> bool:
	return _starting and AbilityShop.owned(build).size() == 1 and Net.earned() in range(AbilityShop.PRICE)


func _apply() -> void:
	player.use_build(build.copy())
	_fill()


# --- Saved builds, only where everything is unlocked ---

func save_slot(number: int) -> void:
	build.save_as(_slot(number))
	_say("Saved as build %d." % number)
	_fill()


func load_slot(number: int) -> void:
	if not Net.unlocked or not AvatarBuild.has_saved(_slot(number)):
		return
	var saved := AvatarBuild.load_from(AvatarBuild.settings(), _slot(number))
	# The weapons, the pen and the recoil are chosen elsewhere.
	saved.kits = build.kits.duplicate()
	saved.butterfly = build.butterfly
	saved.recoil = build.recoil.duplicate()
	AbilityShop.give(saved)
	build = saved
	_apply()
	_say("Using build %d." % number)


static func _slot(number: int) -> String:
	return "slot%d" % number


# --- Showing it ---

func _fill() -> void:
	var earned := Net.earned()
	var first := step == Step.MOBILITY
	for i: int in _shops.size():
		_shops[i].visible = i == step
		_shops[i].show_build(build, earned, _swaps())
		_marks[i].color.a = 1.0 if i == step else 0.25
	_title.text = ("Pick your mobility" if first else "Pick your abilities" if Net.unlocked
			else "Buy one ability" if _starting else "Buy abilities").to_upper()
	_about.text = "" if first or Net.unlocked else "Your first one is free" if _starting and earned == 0 \
			else "%d points.  A kill is %d, a goal %d." % [AbilityShop.left(build, earned), AbilityShop.KILL, AbilityShop.GOAL]
	_back.visible = not first
	_next.text = "Next" if first else "Play" if _starting else "Done"
	_saves.visible = Net.unlocked
	for i: int in _load_buttons.size():
		_load_buttons[i].disabled = not AvatarBuild.has_saved(_slot(i + 1))


func _say(text: String, color: Color = Color.WHITE) -> void:
	_note.text = text
	_note.add_theme_color_override(&"font_color", color)
	_note_time_left = NOTE_TIME


# --- Layout ---

func _fit() -> void:
	var share := minf(size.x / LAYOUT.x, size.y / LAYOUT.y)
	_page.scale = Vector2.ONE * share
	_page.position = (size - LAYOUT * share) * 0.5


func _build_screen() -> void:
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	_title = MenuStyle.title(_page, "", 40)
	_about = MenuStyle.text(_page, "", 18, 0.7)
	_note = MenuStyle.text(_page, "", 18)
	for line: Array in [[_title, 130.0], [_about, 196.0], [_note, 646.0]]:
		var label: Label = line[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(0.0, line[1])
		label.size.x = LAYOUT.x
	for shop: ShopCards in _shops:
		_page.add_child(shop)
		shop.position = Vector2(0.0, 270.0)
		shop.size.x = LAYOUT.x
	var marks := _line(690.0, 8)
	for i: int in _shops.size():
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(44, 4)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marks.add_child(mark)
		_marks.append(mark)
	var ends := _line(718.0, 14)
	_back = MenuStyle.button(ends, "Back", show_step.bind(Step.MOBILITY))
	_next = MenuStyle.button(ends, "", go_on, true)
	for button: Button in [_back, _next]:
		button.custom_minimum_size = Vector2(150 if button == _back else 260, 48)
		button.add_theme_font_size_override(&"font_size", 20)
	_saves = _line(808.0, 12)
	MenuStyle.text(_saves, "Your builds", 16, MenuStyle.QUIET)
	for i: int in range(1, SAVES + 1):
		_load_buttons.append(MenuStyle.button(_saves, "Build %d" % i, load_slot.bind(i)))
		MenuStyle.button(_saves, "Save", save_slot.bind(i)).tooltip_text = "Keep what you have now as build %d" % i


## A row in the middle of the screen.
func _line(y: float, gap: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", gap)
	_page.add_child(line)
	line.position = Vector2(0.0, y)
	line.size.x = LAYOUT.x
	return line
