class_name AvatarScreen
extends Control
## The abilities screen, opened with B: what you can do, how that feels and
## which keys do it. Abilities and wall moves are bought here, anew in every game,
## see AbilityShop. The heal is always there, and passive moves are switched on
## and off beside them.
## The weapons are picked on the loadout screen. Everything shown comes from
## AvatarBuild and AvatarKeys, and the look from MenuStyle. Every change works at
## once and is saved on closing.

## The screen is laid out in this size and grows or shrinks with the window.
const STAGE: Vector2 = Vector2(1600, 900)
const MARGIN: float = 40.0
const DIM: Color = LoadoutScreen.DIM
const WARNING: Color = Color(1.0, 0.42, 0.42)
const PAGES: Array[String] = ["Abilities", "Fine tuning", "Keybinds"]
## The groups in each column of the keybinds page.
const KEY_COLUMNS: Array[Array] = [["Movement"], ["Abilities", "Fighting"], ["Weapons", "Screens"]]
const SAVES: int = 3
const NOTE_TIME: float = 4.0
## A slider that is being dragged takes effect this often, in seconds.
const APPLY_EVERY: float = 0.2
const WEAPONS: String = "Weapons"
const HEAL_KEY: StringName = &"avatar_speed_shot"
const PASSIVES_WIDTH: float = 690.0
## Which column each group of passives is in.
const PASSIVE_COLUMNS: Array[Array] = [["In the air", "Ground"], ["Jumping", "Better abilities"]]
## Switches that do nothing without another one.
const NEEDS: Dictionary[StringName, StringName] = {
	&"auto_hop": &"bunny_hop", &"fast_harpoon": &"grapple",
}
## Passives of abilities that are not for sale.
const LEFT_OUT: Array[StringName] = [&"blink_any_way"]

@export var player: Player
@export var menu: MultiplayerMenu
@export var loadout_screen: LoadoutScreen

## Opens by itself once in every game, because the first ability is free. Each game
## loads the map and this screen again.
var _offered: bool = true

var build: AvatarBuild = AvatarBuild.new()
var _stage: Control
var _pages: Array[Control] = []
var _page_buttons: Array[Button] = []
## The switch of each passive move.
var _cards: Dictionary[StringName, Button] = {}
var _shop: ShopCards = ShopCards.new()
var _groups: Dictionary[String, Control] = {}
var _group_buttons: Dictionary[String, Button] = {}
## Slider key to {line, slider, number, reset, title}.
var _rows: Dictionary[StringName, Dictionary] = {}
var _key_labels: Dictionary[StringName, Label] = {}
var _key_buttons: Dictionary[StringName, Button] = {}
var _load_buttons: Array[Button] = []
var _note: Label
var _note_time_left: float = 0.0
var _heal_key: Label
## The action that waits for a new key, or "".
var _waiting: StringName = &""
var _apply_in: float = 0.0
## While the controls are being set from the build, not by the player.
var _filling: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = MenuStyle.theme()
	hide()
	_build_screen()
	resized.connect(_fit)
	_fit()
	_shop.wanted.connect(buy)
	Net.roster_changed.connect(func() -> void:
		if visible:
			_fill_shop())  # There may be new points.


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DIM)


func _process(delta: float) -> void:
	if _offered and Net.started and player.is_avatar() and _is_free():
		open()
	if not visible:
		return
	if _apply_in > 0.0:
		_apply_in -= delta
		if _apply_in <= 0.0:
			_apply()
	_note_time_left = maxf(0.0, _note_time_left - delta)
	_note.modulate.a = minf(1.0, _note_time_left)


## A new key is taken before any button can see it.
func _input(event: InputEvent) -> void:
	if _waiting == &"" or not visible:
		return
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo():
		_take_key(AvatarKeys.code_of(event))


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
	if event.is_action_pressed(&"avatar_builder") or (key and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE):
		close()
	get_viewport().set_input_as_handled()


func open() -> void:
	_offered = false
	build = player.build.copy()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fill()
	show()


func go_to_weapons() -> void:
	loadout_screen.open()


func close() -> void:
	put_away()
	player.input.capture_mouse()


func put_away() -> void:
	_stop_waiting()
	if _apply_in > 0.0:
		_apply()
	build.save()
	hide()


## No other screen is open.
func _is_free() -> bool:
	return not player.slow_pace and not visible and not loadout_screen.visible and not menu.is_open() and not DeathReplay.playing


# --- Changing the build ---

func _apply() -> void:
	_apply_in = 0.0
	player.use_build(build.copy())


## Buys an ability or a wall move, or gives it back.
func buy(what: StringName) -> void:
	var problem := AbilityShop.trade(build, what, Net.earned())
	if problem:
		_say(problem, WARNING)
		return
	_apply()
	_fill()


## A passive move on or off.
func toggle(property: StringName) -> void:
	var on := not build.switches[property]
	build.switches[property] = on
	_apply()
	_fill()


func set_number(line: Array, number: float) -> void:
	build.set_number(line, number)
	_show_number(AvatarBuild.key_of(line))
	if _apply_in <= 0.0:
		_apply_in = APPLY_EVERY


## Every passive move on or off.
func switch_passives(on: bool) -> void:
	for property: StringName in _cards:
		build.switches[property] = on
	_use(build, "All passives on." if on else "All passives off.")


func save_slot(number: int) -> void:
	build.save_as(_slot(number))
	_say("Saved in slot %d." % number)
	_fill()


func load_slot(number: int) -> void:
	if AvatarBuild.has_saved(_slot(number)):
		var saved := AvatarBuild.load_from(AvatarBuild.settings(), _slot(number))
		AbilityShop.copy_bought(build, saved)  # Those cost points.
		_use(saved, "Loaded slot %d." % number)


func _use(new_build: AvatarBuild, note: String) -> void:
	new_build.kits = build.kits.duplicate()
	new_build.butterfly = build.butterfly
	build = new_build
	_apply()
	_fill()
	_say(note)


static func _slot(number: int) -> String:
	return "slot%d" % number


# --- Keys ---

func wait_for_key(action: StringName) -> void:
	_stop_waiting()
	_waiting = action
	_key_buttons[action].text = "Press a key…"
	_say("Press a key or a mouse button.  Esc cancels.")


func _stop_waiting() -> void:
	_waiting = &""
	_fill_keys()


func _take_key(code: int) -> void:
	var action := _waiting
	if code == KEY_ESCAPE:
		_stop_waiting()
		_say("Nothing changed.")
	elif code == 0 or AvatarKeys.is_taken(code):
		_say("%s is already used by the game. Try another." % AbilityBar.event_name(AvatarKeys._event(code)) if code else "That key does not work.", WARNING)
	else:
		var others := AvatarKeys.change(action, code)
		_stop_waiting()
		var parts: Array[String] = ["%s is now %s." % [_label_of(action), AbilityBar.key_name(action)]]
		for other: StringName in others:
			parts.append("%s is now %s." % [_label_of(other), _keys_text(other)])
		_say("  ".join(parts), WARNING if others.size() > 0 else Color.WHITE)


func reset_keys() -> void:
	_stop_waiting()
	AvatarKeys.reset_all()
	_fill_keys()
	_say("All keys are back to how they started.")


static func _label_of(action: StringName) -> String:
	for line: Array in AvatarKeys.ALL:
		if line[0] == action:
			return line[1]
	return ""


# --- Showing the build ---

func _fill() -> void:
	_filling = true
	for property: StringName in _cards:
		var card := _cards[property]
		var on := build.switches[property]
		var needs: StringName = NEEDS.get(property, &"")
		card.disabled = needs != &"" and not build.switches[needs]
		card.modulate.a = 0.4 if card.disabled else 1.0
		(card.get_meta(&"toggle") as MenuStyle.Toggle).on = on and not card.disabled
	_fill_shop()
	for key: StringName in _rows:
		(_rows[key].slider as HSlider).value = build.numbers[key]
		_show_number(key)
	for i: int in _load_buttons.size():
		_load_buttons[i].disabled = not AvatarBuild.has_saved(_slot(i + 1))
	_filling = false
	_fill_keys()


func _fill_shop() -> void:
	_shop.show_build(build, Net.earned())


func _show_number(key: StringName) -> void:
	var row := _rows[key]
	var step: float = row.line[6]
	var number := build.numbers[key]
	(row.number as Label).text = ("%.2f" if step < 0.1 else "%.1f" if step < 1.0 else "%.0f") % number
	var changed := absf(number - float(row.line[7])) > step * 0.25
	(row.number as Label).modulate.a = 1.0 if changed else 0.6
	(row.reset as Button).disabled = not changed
	(row.reset as Button).modulate.a = 1.0 if changed else 0.0
	var group: String = row.line[2]
	var any := AvatarBuild.SLIDERS.any(func(line: Array) -> bool:
		return line[2] == group and absf(build.numbers[AvatarBuild.key_of(line)] - float(line[7])) > float(line[6]) * 0.25)
	_group_buttons[group].text = group + ("  •" if any else "")


func _fill_keys() -> void:
	_heal_key.text = AbilityBar.key_name(HEAL_KEY)
	_fill_shop()
	for action: StringName in _key_buttons:
		var button := _key_buttons[action]
		button.text = _keys_text(action)
		button.add_theme_color_override(&"font_color", Color.WHITE if AvatarKeys.shared_with(action).is_empty() else WARNING)


static func _keys_text(action: StringName) -> String:
	var events := InputMap.action_get_events(action)
	return " or ".join(events.map(AbilityBar.event_name)) if events else "None"


func _show_page(index: int) -> void:
	_stop_waiting()
	for i: int in _pages.size():
		_pages[i].visible = i == index
		MenuStyle.mark_tab(_page_buttons[i], i == index)


func _show_group(title: String) -> void:
	for group: String in _groups:
		_groups[group].visible = group == title
		MenuStyle.fill(_group_buttons[group], group == title, 8.0)


func _say(text: String, color: Color = Color.WHITE) -> void:
	_note.text = text
	_note.add_theme_color_override(&"font_color", color)
	_note_time_left = NOTE_TIME


# --- Layout ---

func _fit() -> void:
	var share := minf(size.x / STAGE.x, size.y / STAGE.y)
	_stage.scale = Vector2.ONE * share
	_stage.position = (size - STAGE * share) * 0.5


func _build_screen() -> void:
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 16)
	_stage.add_child(rows)
	rows.position = Vector2(MARGIN, 26)
	rows.size = STAGE - Vector2(MARGIN * 2.0, 52)

	var top := _line(rows, 34)
	MenuStyle.title(top, "Abilities", 34).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i: int in PAGES.size():
		_page_buttons.append(MenuStyle.tab(top, PAGES[i], _show_page.bind(i)))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var ends := _line(top, 14)
	_button(ends, "Weapons", go_to_weapons, 18).custom_minimum_size = Vector2(150, 44)
	var done := _button(ends, "Done", close, 18)
	done.custom_minimum_size = Vector2(150, 44)
	MenuStyle.fill(done, true)

	var saves := _line(rows, 10)
	_text(saves, "Your builds", 16, MenuStyle.QUIET)
	for i: int in range(1, SAVES + 1):
		var pair := _line(saves, 5)
		var load_button := _button(pair, "Saved %d" % i, load_slot.bind(i))
		load_button.tooltip_text = "Use this one"
		_load_buttons.append(load_button)
		var save_button := _button(pair, "Save", save_slot.bind(i))
		save_button.tooltip_text = "Keep what you have now in slot %d" % i

	for page: Control in [_moves_page(), _tuning_page(), _keys_page()]:
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rows.add_child(page)
		_pages.append(page)

	var bottom := _line(rows, 10)
	_note = _text(bottom, "", 18)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_show_page(0)
	_show_group(AvatarBuild.SLIDERS[0][2])


## What is for sale on the left, passive moves on the right.
func _moves_page() -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override(&"separation", 34)
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 18)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(left)
	left.add_child(_shop)
	var heal := _line(left, 10)
	_text(heal, "Everyone can heal:", 16, MenuStyle.QUIET)
	_heal_key = _text(heal, "", 16)

	var right := VBoxContainer.new()
	right.add_theme_constant_override(&"separation", 8)
	right.custom_minimum_size.x = PASSIVES_WIDTH
	page.add_child(right)
	var head := _line(right, 8)
	_text(head, "Passives", 22)
	var about := _text(head, "Always work. Any number of them.", 16)
	about.modulate.a = MenuStyle.QUIET
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "All on", switch_passives.bind(true))
	_button(head, "All off", switch_passives.bind(false))
	var columns := _line(right, 12)
	for groups: Array in PASSIVE_COLUMNS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 4)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(column)
		for group: String in groups:
			_text(column, group, 16, MenuStyle.QUIET)
			for line: Array in AvatarBuild.SWITCHES:
				if line[1] == group and line[0] not in LEFT_OUT:
					_add_passive(column, line)
	return page


## The contents of a card, which let clicks through to it. The plate is slanted,
## so they need more room at the sides the taller it is.
func _inside(card: Button, gap: int, room: float) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override(&"separation", gap)
	card.add_child(rows)
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	rows.offset_left = room
	rows.offset_right = -room
	return rows


## A line like in the settings. All of it can be clicked.
func _add_passive(parent: Control, line: Array) -> void:
	var card := _button(parent, "", toggle.bind(line[0]))
	card.custom_minimum_size = Vector2(0, 52)
	for state: StringName in [&"normal", &"disabled"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state: StringName in [&"hover", &"pressed"]:
		var lit := MenuStyle.plate(false, false)
		lit.set_border_width_all(0)
		card.add_theme_stylebox_override(state, lit)
	var rows := _inside(card, -2, 12.0)
	rows.offset_top = 3
	rows.offset_bottom = -3
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	_text(rows, line[2], 18)
	_text(rows, line[3], 14, MenuStyle.QUIET)
	var shown := MenuStyle.Toggle.new()
	shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(shown)
	shown.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	card.set_meta(&"toggle", shown)
	_cards[line[0]] = card


func _tuning_page() -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override(&"separation", 30)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 8)
	page.add_child(list)
	for line: Array in AvatarBuild.SLIDERS:
		var group: String = line[2]
		if not _groups.has(group):
			var button := _button(list, group, _show_group.bind(group), 18)
			button.custom_minimum_size = Vector2(240, 48)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_group_buttons[group] = button
			var grid := GridContainer.new()
			grid.columns = 2
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_theme_constant_override(&"h_separation", 44)
			grid.add_theme_constant_override(&"v_separation", 12)
			page.add_child(grid)
			_groups[group] = grid
		_add_slider(_groups[group], line)
	_button(list, "Reset all numbers", func() -> void:
		for line: Array in AvatarBuild.SLIDERS:
			build.set_number(line, line[7])
		_use(build, "All numbers are back to how they started.")).custom_minimum_size.y = 40
	_add_speed_choice(_groups[AvatarBuild.SLIDERS[0][2]])
	return page


func _add_slider(parent: Control, line: Array) -> void:
	var key := AvatarBuild.key_of(line)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 4)
	parent.add_child(box)
	var head := _line(box, 8)
	head.custom_minimum_size.y = 32
	var title := _text(head, line[3], 17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var reset := _button(head, "Reset", func() -> void:
		(_rows[key].slider as HSlider).value = line[7], 13)
	var number := _text(head, "", 19)
	number.custom_minimum_size.x = 62
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.scrollable = false
	slider.min_value = line[4]
	slider.max_value = line[5]
	slider.step = line[6]
	slider.custom_minimum_size.y = 24
	box.add_child(slider)
	_rows[key] = {"line": line, "slider": slider, "number": number, "reset": reset}
	slider.value_changed.connect(func(value: float) -> void:
		if not _filling:
			set_number(line, value))
	slider.drag_ended.connect(func(_changed: bool) -> void:
		if _apply_in > 0.0:
			_apply())


## Only for this computer, so it is not part of the build.
func _add_speed_choice(parent: Control) -> void:
	var choice := CheckBox.new()
	choice.text = "Show my speed in the top left corner"
	choice.focus_mode = Control.FOCUS_NONE
	choice.add_theme_font_size_override(&"font_size", 17)
	choice.button_pressed = AvatarBuild.settings().get_value("hud", "speedometer", true) == true
	choice.toggled.connect(func(on: bool) -> void:
		Hud.speedometer = on
		var saved := AvatarBuild.settings()
		saved.set_value("hud", "speedometer", on)
		AvatarBuild.write_settings(saved))
	parent.add_child(choice)


func _keys_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 14)
	var columns := _line(page, 50)
	for groups: Array in KEY_COLUMNS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 6)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_stretch_ratio = 1.0
		columns.add_child(column)
		for group: String in groups:
			_text(column, group, 20, MenuStyle.QUIET)
			for line: Array in AvatarKeys.ALL:
				if line[3] == group:
					_add_key(column, line)
	var bottom := _line(page, 16)
	_button(bottom, "Reset all keys", reset_keys)
	_text(bottom, "Click a key, then press the new one. If something else has it, the two change places.", 16, MenuStyle.QUIET)
	return page


func _add_key(parent: Control, line: Array) -> void:
	var row := _line(parent, 10)
	var label := _text(row, line[1], 17)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	_key_labels[line[0]] = label
	var button := _button(row, "", wait_for_key.bind(line[0]), 16)
	button.custom_minimum_size = Vector2(210, 40)
	_key_buttons[line[0]] = button


func _line(parent: Node, gap: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", gap)
	parent.add_child(line)
	return line


func _text(parent: Node, text: String, font_size: int, alpha: float = 1.0) -> Label:
	return MenuStyle.text(parent, text, font_size, alpha)


func _button(parent: Node, text: String, action: Callable, font_size: int = 16) -> Button:
	var button := MenuStyle.button(parent, text, action)
	button.add_theme_font_size_override(&"font_size", font_size)
	return button
