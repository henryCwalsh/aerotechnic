class_name SettingsPage
extends HBoxContainer
## Lines of settings with their names on the left. Each section
## says which ones. Most of it comes from GameSettings.

const COLUMN: float = 400.0

## Each brings one line up to date.
var _refreshers: Array[Callable] = []


func _ready() -> void:
	add_theme_constant_override(&"separation", 56)
	_fill()
	visibility_changed.connect(refresh)
	refresh()


## Adds the lines.
func _fill() -> void:
	pass


func refresh() -> void:
	for refresher: Callable in _refreshers:
		refresher.call()


func _choice(parent: Node, setting: StringName, about: String = "") -> void:
	var line: Array = GameSettings.CHOICES[setting]
	_stepper(parent, line[0], func() -> String: return line[1][GameSettings.choice(setting)], func(step: int) -> void:
		GameSettings.choose(setting, posmod(GameSettings.choice(setting) + step, (line[1] as Array).size()))).tooltip_text = about


## What is picked, between two arrows that go back and on.
func _stepper(parent: Node, title: String, shown: Callable, go: Callable) -> Control:
	var row := _row(parent, title)
	var stepper := Stepper.new(178.0, 17)
	stepper.stepped.connect(func(step: int) -> void:
		go.call(step)
		refresh())
	row.add_child(stepper)
	_refreshers.append(func() -> void: stepper.show_text(shown.call()))
	return row


func _switch(parent: Node, setting: StringName, usable: Callable = Callable()) -> MenuStyle.Toggle:
	var line: Array = GameSettings.SWITCHES[setting]
	return _toggle(parent, line[0], line[1], GameSettings.is_on.bind(setting), func() -> void:
		GameSettings.turn(setting, not GameSettings.is_on(setting)), usable)


## On or off, for something that is not in GameSettings.
func _toggle(parent: Node, title: String, about: String, is_on: Callable, turn_over: Callable, usable: Callable = Callable()) -> MenuStyle.Toggle:
	var row := _row(parent, title)
	row.tooltip_text = about
	var toggle := MenuStyle.Toggle.new()
	toggle.tooltip_text = about
	toggle.pressed.connect(func() -> void:
		turn_over.call()
		refresh())
	row.add_child(toggle)
	_refreshers.append(func() -> void:
		toggle.on = is_on.call()
		toggle.disabled = usable.is_valid() and not usable.call()
		row.modulate.a = 0.35 if toggle.disabled else 1.0)
	return toggle


func _slider(parent: Node, setting: StringName, usable: Callable = Callable()) -> void:
	var line: Array = GameSettings.SLIDERS[setting]
	var row := _row(parent, line[0])
	var slider := HSlider.new()
	slider.min_value = line[1]
	slider.max_value = line[2]
	slider.step = line[3]
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size.x = 160.0
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var number := MenuStyle.text(row, "")
	number.custom_minimum_size.x = 52.0
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(to: float) -> void:
		GameSettings.slide(setting, to)
		number.text = line[5] % to)
	_refreshers.append(func() -> void:
		slider.set_value_no_signal(GameSettings.value(setting))
		number.text = line[5] % GameSettings.value(setting)
		slider.editable = not usable.is_valid() or usable.call()
		row.modulate.a = 1.0 if slider.editable else 0.35)


func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = COLUMN
	column.add_theme_constant_override(&"separation", 3)
	add_child(column)
	return column


func _title(parent: Node, text: String) -> void:
	var label := MenuStyle.text(parent, text, 22)
	label.add_theme_font_override(&"font", MenuStyle.BOLD)
	label.custom_minimum_size.y = 42.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func _row(parent: Node, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS  # For the words that explain it.
	row.custom_minimum_size.y = 32.0
	parent.add_child(row)
	MenuStyle.text(row, title).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row
