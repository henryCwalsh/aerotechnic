class_name AvatarScreen
extends Control
## The abilities screen, opened with B: what you can do, how that feels and
## which keys do it. Up to four abilities go in slots, which start empty. The heal is always there,
## and passive moves are switched on and off beside them. The weapons are picked
## on the loadout screen. Everything shown comes from AvatarBuild and AvatarKeys.
## Every change works at once and is saved on closing.

## The screen is laid out in this size and grows or shrinks with the window.
const STAGE: Vector2 = Vector2(1600, 900)
const MARGIN: float = 40.0
const DIM: Color = Color(0.03, 0.04, 0.06, 0.97)
const ACCENT: Color = Color(1.0, 0.92, 0.2)
const WARNING: Color = Color(1.0, 0.62, 0.35)
const PAGES: Array[String] = ["Abilities", "Fine tuning", "Keybinds"]
## The groups in each column of the keybinds page.
const KEY_COLUMNS: Array[Array] = [["Movement"], ["Abilities", "Fighting"], ["Weapons", "Screens"]]
const SAVES: int = 3
const NOTE_TIME: float = 4.0
## A slider that is being dragged takes effect this often, in seconds.
const APPLY_EVERY: float = 0.2
const WEAPONS: String = "Weapons"
## The icon of each ability.
const ABILITY_ICONS: Dictionary[StringName, String] = {
	&"dash": "Dash", &"grapple": "Grapple", &"updraft": "Updraft", &"satchels": "Satchel", &"blink": "Blink", &"ground_pound": "Pound",
}
const HEAL_ICON: String = "Heal"
const HEAL_KEY: StringName = &"avatar_speed_shot"
const PASSIVES_WIDTH: float = 690.0
## Which column each group of passives is in.
const PASSIVE_COLUMNS: Array[Array] = [["In the air", "Ground"], ["Jumping", "Walls", "Better abilities"]]
## Switches that do nothing without another one.
const NEEDS: Dictionary[StringName, StringName] = {
	&"auto_hop": &"bunny_hop", &"fast_harpoon": &"grapple", &"blink_any_way": &"blink", &"air_updraft": &"updraft",
	&"power_slide": &"sprint", &"always_sprint": &"sprint",
}

## An ability drawn like on the bar in play.
class Icon:
	extends Control
	var _name: String = ""
	var _color: Color = Color.WHITE

	func show_icon(icon: String, color: Color) -> void:
		_name = icon
		_color = color
		queue_redraw()

	func _draw() -> void:
		if _name:
			var half := minf(size.x, size.y) * 0.42
			AbilityBar.draw_icon(self, _name, size * 0.5, half, _color, maxf(2.0, half * 0.12))


@export var player: Player
@export var menu: MultiplayerMenu
@export var loadout_screen: LoadoutScreen

## Opens by itself the first time somebody plays. Kept here
## because the choice can load the map again.
static var _offered: bool = false
static var _asked: bool = false

var build: AvatarBuild = AvatarBuild.new()
var _stage: Control
var _pages: Array[Control] = []
var _page_buttons: Array[Button] = []
## The switch of each passive move.
var _cards: Dictionary[StringName, Button] = {}
## The abilities to choose from, and the slots they go in.
var _choices: Dictionary[StringName, Button] = {}
var _slots: Array[Button] = []
## The slot the next chosen ability goes in.
var _slot_now: int = 0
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


## Called when weapons were picked. Whoever has no abilities yet gets to pick
## them, once each time the game runs.
static func offer() -> void:
	if not AvatarBuild.has_saved() or not _asked and AvatarBuild.load_saved().picked().is_empty():
		_offered = true
	_asked = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	_build_screen()
	resized.connect(_fit)
	_fit()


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
	build.limit()
	_slot_now = maxi(0, build.slots.find(&""))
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
	return not visible and not loadout_screen.visible and not menu.is_open()


# --- Changing the build ---

func _apply() -> void:
	_apply_in = 0.0
	player.use_build(build.copy())


func choose_slot(slot: int) -> void:
	_slot_now = slot
	_fill()


## Puts an ability in the chosen slot, or takes it out if it is in there. After
## that the next empty slot is up.
func choose_ability(ability: StringName) -> void:
	build.pick(_slot_now, ability)
	var free := build.slots.find(&"")
	if build.slots[_slot_now] != &"" and free >= 0:
		_slot_now = free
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


func use_preset(title: String) -> void:
	_use(AvatarPresets.make(title), "%s abilities. Your weapons stay." % title)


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
		_use(AvatarBuild.load_from(AvatarBuild.settings(), _slot(number)), "Loaded slot %d." % number)


func _use(new_build: AvatarBuild, note: String) -> void:
	new_build.kits = build.kits.duplicate()
	new_build.butterfly = build.butterfly
	build = new_build
	_slot_now = maxi(0, build.slots.find(&""))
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
		card.add_theme_stylebox_override(&"normal", _style(0.2 if on else 0.1, on))
		card.add_theme_stylebox_override(&"disabled", _style(0.1, false))
		(card.get_meta(&"title") as Label).modulate = ACCENT if on and not card.disabled else Color.WHITE
		(card.get_meta(&"state") as Label).text = "On" if on and not card.disabled else "Off"
	_fill_slots()
	for key: StringName in _rows:
		(_rows[key].slider as HSlider).value = build.numbers[key]
		_show_number(key)
	for i: int in _load_buttons.size():
		_load_buttons[i].disabled = not AvatarBuild.has_saved(_slot(i + 1))
	_filling = false
	_fill_keys()


func _fill_slots() -> void:
	for i: int in _slots.size():
		var ability := build.slots[i]
		var chosen := i == _slot_now
		_slots[i].add_theme_stylebox_override(&"normal", _style(0.22 if ability else 0.1, chosen))
		(_slots[i].get_meta(&"title") as Label).text = _name_of(ability) if ability else "Empty"
		(_slots[i].get_meta(&"title") as Label).modulate.a = 1.0 if ability else 0.45
		(_slots[i].get_meta(&"icon") as Icon).show_icon(ABILITY_ICONS[ability] if ability else "", ACCENT if chosen else Color.WHITE)
	for ability: StringName in _choices:
		var place := build.slots.find(ability)
		var card := _choices[ability]
		card.add_theme_stylebox_override(&"normal", _style(0.2 if place >= 0 else 0.1, place >= 0))
		(card.get_meta(&"title") as Label).modulate = ACCENT if place >= 0 else Color.WHITE
		(card.get_meta(&"icon") as Icon).show_icon(ABILITY_ICONS[ability], ACCENT if place >= 0 else Color.WHITE)
		(card.get_meta(&"key") as Label).text = "Ability %d" % (place + 1) if place >= 0 else ""


static func _name_of(property: StringName) -> String:
	for line: Array in AvatarBuild.SWITCHES:
		if line[0] == property:
			return line[2]
	return ""


func _show_number(key: StringName) -> void:
	var row := _rows[key]
	var step: float = row.line[6]
	var number := build.numbers[key]
	(row.number as Label).text = ("%.2f" if step < 0.1 else "%.1f" if step < 1.0 else "%.0f") % number
	var changed := absf(number - float(row.line[7])) > step * 0.25
	(row.number as Label).modulate = ACCENT if changed else Color.WHITE
	(row.reset as Button).disabled = not changed
	(row.reset as Button).modulate.a = 1.0 if changed else 0.0
	var group: String = row.line[2]
	var any := AvatarBuild.SLIDERS.any(func(line: Array) -> bool:
		return line[2] == group and absf(build.numbers[AvatarBuild.key_of(line)] - float(line[7])) > float(line[6]) * 0.25)
	_group_buttons[group].text = group + ("  •" if any else "")


func _fill_keys() -> void:
	_heal_key.text = AbilityBar.key_name(HEAL_KEY)
	for i: int in _slots.size():
		(_slots[i].get_meta(&"key") as Label).text = AbilityBar.key_name(AvatarKeys.of_slot(i))
		var ability := build.slots[i]
		_key_labels[AvatarKeys.of_slot(i)].text = "Ability %d" % (i + 1) + (":  %s" % _name_of(ability) if ability else "")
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
		_mark(_page_buttons[i], i == index)


func _show_group(title: String) -> void:
	for group: String in _groups:
		_groups[group].visible = group == title
		_mark(_group_buttons[group], group == title)


func _mark(button: Button, on: bool) -> void:
	button.add_theme_stylebox_override(&"normal", _style(0.22 if on else 0.12, on, 8))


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

	var top := _line(rows, 10)
	_text(top, "Abilities", 32).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i: int in PAGES.size():
		var button := _button(top, PAGES[i], _show_page.bind(i), 18)
		button.custom_minimum_size = Vector2(200, 44)
		_page_buttons.append(button)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	_button(top, "Weapons", go_to_weapons, 18).custom_minimum_size = Vector2(130, 44)
	_button(top, "Done", close, 18).custom_minimum_size = Vector2(110, 44)

	var presets := _line(rows, 8)
	_text(presets, "Start from", 16).modulate.a = 0.7
	for title: String in AvatarPresets.ALL:
		_button(presets, title, use_preset.bind(title))
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	presets.add_child(push)
	_text(presets, "Your own", 16).modulate.a = 0.7
	for i: int in range(1, SAVES + 1):
		var pair := _line(presets, 2)
		var load_button := _button(pair, "Saved %d" % i, load_slot.bind(i))
		load_button.tooltip_text = "Use this one"
		_load_buttons.append(load_button)
		var save_button := _button(pair, "Save", save_slot.bind(i))
		save_button.tooltip_text = "Keep what you have now in slot %d" % i
		save_button.modulate.a = 0.75

	for page: Control in [_moves_page(), _tuning_page(), _keys_page()]:
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rows.add_child(page)
		_pages.append(page)

	var bottom := _line(rows, 10)
	_note = _text(bottom, "", 18)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(bottom, "Changes work right away and are saved when you close.  Esc closes.", 15).modulate.a = 0.6
	_show_page(0)
	_show_group(AvatarBuild.SLIDERS[0][2])


## The slots and what can go in them on the left, passive moves on the right.
func _moves_page() -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override(&"separation", 34)
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(left)
	_text(left, "Your abilities", 22)
	var row := _line(left, 10)
	for i: int in AvatarBuild.SLOTS:
		_slots.append(_add_slot(row, "Ability %d" % (i + 1), choose_slot.bind(i)))
	var heal := _add_slot(row, "Everyone has", Callable())
	heal.disabled = true
	heal.add_theme_stylebox_override(&"disabled", _style(0.16, false))
	(heal.get_meta(&"title") as Label).text = "Heal"
	(heal.get_meta(&"icon") as Icon).show_icon(HEAL_ICON, Color.WHITE)
	_heal_key = heal.get_meta(&"key")
	_text(left, "Pick up to four: click a slot, then an ability below. Click it again to take it out.", 16).modulate.a = 0.7
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	left.add_child(gap)
	_text(left, "Choose from", 22)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	left.add_child(grid)

	var right := VBoxContainer.new()
	right.add_theme_constant_override(&"separation", 8)
	right.custom_minimum_size.x = PASSIVES_WIDTH
	page.add_child(right)
	var head := _line(right, 8)
	_text(head, "Passives", 22)
	var about := _text(head, "Always work. Any number of them.", 16)
	about.modulate.a = 0.7
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "All on", switch_passives.bind(true))
	_button(head, "All off", switch_passives.bind(false))
	var columns := _line(right, 12)
	for groups: Array in PASSIVE_COLUMNS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 6)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(column)
		for group: String in groups:
			_text(column, group, 16).modulate.a = 0.6
			for line: Array in AvatarBuild.SWITCHES:
				if line[1] == group:
					_add_passive(column, line)
	for line: Array in AvatarBuild.SWITCHES:
		if line[1] == AvatarBuild.ABILITY:
			_add_choice(grid, line)
	return page


## The contents of a card, which let clicks through to it.
func _inside(card: Button, gap: int) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override(&"separation", gap)
	card.add_child(rows)
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	for state: StringName in [&"hover", &"pressed"]:
		card.add_theme_stylebox_override(state, _style(0.26, true))
	return rows


func _add_icon(parent: Control, tall: float) -> Icon:
	var icon := Icon.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(tall, tall)
	parent.add_child(icon)
	return icon


func _add_slot(parent: Control, heading: String, action: Callable) -> Button:
	var card := _button(parent, "", action)
	card.custom_minimum_size = Vector2(0, 168)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows := _inside(card, 4)
	var above := _text(rows, heading, 14)
	above.modulate.a = 0.65
	card.set_meta(&"icon", _add_icon(rows, 58.0))
	card.set_meta(&"title", _text(rows, "", 18))
	card.set_meta(&"key", _text(rows, "", 16))
	for label: Node in rows.get_children():
		if label is Label:
			(label as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return card


func _add_choice(parent: Control, line: Array) -> void:
	var card := _button(parent, "", choose_ability.bind(line[0]))
	card.custom_minimum_size = Vector2(0, 142)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows := _inside(card, 4)
	var top := _line(rows, 10)
	card.set_meta(&"icon", _add_icon(top, 38.0))
	var title := _text(top, line[2], 19)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta(&"title", title)
	var about := _text(rows, line[3], 15)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	about.modulate.a = 0.7
	card.set_meta(&"key", _text(rows, "", 14))
	_choices[line[0]] = card


func _add_passive(parent: Control, line: Array) -> void:
	var card := _button(parent, "", toggle.bind(line[0]))
	card.custom_minimum_size = Vector2(0, 56)
	var rows := _inside(card, 0)
	rows.offset_top = 5
	rows.offset_bottom = -5
	var top := _line(rows, 8)
	var title := _text(top, line[2], 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta(&"title", title)
	card.set_meta(&"state", _text(top, "", 14))
	_text(rows, line[3], 13).modulate.a = 0.7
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
	choice.text = "Show my speed below the crosshair"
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
			_text(column, group, 20).modulate.a = 0.75
			for line: Array in AvatarKeys.ALL:
				if line[3] == group:
					_add_key(column, line)
	var bottom := _line(page, 16)
	_button(bottom, "Reset all keys", reset_keys)
	_text(bottom, "Click a key, then press the new one. If something else has it, the two change places.", 16).modulate.a = 0.7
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


func _text(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable, font_size: int = 16) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", font_size)
	button.add_theme_stylebox_override(&"normal", _style(0.16, false, 8))
	button.add_theme_stylebox_override(&"hover", _style(0.26, true, 8))
	button.add_theme_stylebox_override(&"pressed", _style(0.1, true, 8))
	button.add_theme_stylebox_override(&"disabled", _style(0.08, false, 8))
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


func _style(shade: float, outlined: bool, inside: int = 0) -> StyleBoxFlat:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(shade, shade * 1.15, shade * 1.4, 0.96)
	back.set_corner_radius_all(8)
	back.border_color = ACCENT if outlined else Color(1, 1, 1, 0.12)
	back.set_border_width_all(2)
	back.set_content_margin_all(inside)
	back.content_margin_left = inside * 1.5
	back.content_margin_right = inside * 1.5
	return back
