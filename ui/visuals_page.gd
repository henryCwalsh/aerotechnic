class_name VisualsPage
extends HBoxContainer
## The visuals section of the settings: what to pick, next to a preview that
## shows it at once. To add a line, add the setting to GameSettings and a call
## in _ready().

const COLUMN: float = 400.0
const PREVIEW_HEIGHT: float = 216.0
const NAMES: Dictionary[int, String] = {
	WeaponHolder.Kit.GUN: "Rifle", WeaponHolder.Kit.SHOTGUN: "Shotgun", WeaponHolder.Kit.SNIPER_SHOTGUN: "Sniper shotgun",
	WeaponHolder.Kit.SNIPER: "Sniper rifle", WeaponHolder.Kit.SWORD: "Katana", WeaponHolder.Kit.BOW: "Bow",
	WeaponHolder.Kit.LAUNCHER: "Grenade launcher", WeaponHolder.Kit.PEN: "Pen",
}

var preview: VisualPreview = VisualPreview.new()
## Each brings one line up to date.
var _refreshers: Array[Callable] = []


func _ready() -> void:
	add_theme_constant_override(&"separation", 28)
	var left := _column()
	preview.custom_minimum_size = Vector2(COLUMN, PREVIEW_HEIGHT)
	left.add_child(preview)
	_title(left, "Damage numbers")
	_switch(left, GameSettings.DAMAGE_NUMBERS)
	_choice(left, GameSettings.DAMAGE_STYLE)
	_slider(left, GameSettings.DAMAGE_SIZE)
	_switch(left, GameSettings.DAMAGE_ADDS)
	_slider(left, GameSettings.DAMAGE_WINDOW, func() -> bool: return GameSettings.is_on(GameSettings.DAMAGE_ADDS))
	_title(left, "Hit marker")
	_choice(left, GameSettings.HIT_STYLE)
	_slider(left, GameSettings.HIT_SIZE)
	var right := _column()
	_title(right, "Crosshair")
	var kits := NAMES.keys()
	_stepper(right, "For the", func() -> String: return NAMES[preview.kit], func(step: int) -> void:
		preview.kit = kits[posmod(kits.find(preview.kit) + step, kits.size())])
	_stepper(right, "Style", func() -> String: return Crosshair.STYLES[GameSettings.crosshair(preview.kit)], func(step: int) -> void:
		GameSettings.choose_crosshair(preview.kit, posmod(GameSettings.crosshair(preview.kit) + step, Crosshair.STYLES.size())))
	_choice(right, GameSettings.CROSSHAIR_COLOR)
	_slider(right, GameSettings.CROSSHAIR_SIZE)
	_switch(right, GameSettings.CROSSHAIR_SPREADS)
	_title(right, "Effects")
	_choice(right, GameSettings.BULLET_CAMERA)
	for setting: StringName in [GameSettings.KILL_FEED, GameSettings.IMPACTS, GameSettings.BULLET_TRAILS, GameSettings.SPEED_LINES,
			GameSettings.SPEED_VIEW, GameSettings.HURT_FLASH]:
		_switch(right, setting)
	_slider(right, GameSettings.FIELD_OF_VIEW)
	var reset := _button(right, "Reset visuals", func() -> void:
		GameSettings.reset_visuals()
		refresh())
	reset.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	visibility_changed.connect(refresh)
	refresh()


func refresh() -> void:
	for refresher: Callable in _refreshers:
		refresher.call()


func _choice(parent: Node, setting: StringName) -> void:
	var line: Array = GameSettings.CHOICES[setting]
	_stepper(parent, line[0], func() -> String: return line[1][GameSettings.choice(setting)], func(step: int) -> void:
		GameSettings.choose(setting, posmod(GameSettings.choice(setting) + step, (line[1] as Array).size())))


## What is picked, between two buttons that go back and on.
func _stepper(parent: Node, title: String, shown: Callable, go: Callable) -> void:
	var row := _row(parent, title)
	var turn := func(step: int) -> void:
		go.call(step)
		refresh()
	_button(row, "<", turn.bind(-1)).custom_minimum_size.x = 30.0
	var name_button := _button(row, "", turn.bind(1))
	name_button.custom_minimum_size.x = 158.0
	_button(row, ">", turn.bind(1)).custom_minimum_size.x = 30.0
	_refreshers.append(func() -> void: name_button.text = shown.call())


func _switch(parent: Node, setting: StringName) -> void:
	var line: Array = GameSettings.SWITCHES[setting]
	var row := _row(parent, line[0])
	row.tooltip_text = line[1]
	var button := _button(row, "", func() -> void:
		GameSettings.turn(setting, not GameSettings.is_on(setting))
		refresh())
	button.custom_minimum_size.x = 64.0
	button.tooltip_text = line[1]
	_refreshers.append(func() -> void:
		button.text = "On" if GameSettings.is_on(setting) else "Off"
		button.modulate.a = 1.0 if GameSettings.is_on(setting) else 0.55)


func _slider(parent: Node, setting: StringName, usable: Callable = Callable()) -> void:
	var line: Array = GameSettings.SLIDERS[setting]
	var row := _row(parent, line[0])
	var slider := HSlider.new()
	slider.min_value = line[1]
	slider.max_value = line[2]
	slider.step = line[3]
	slider.focus_mode = Control.FOCUS_NONE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.27, 0.31, 0.38)
	track.set_content_margin_all(2)
	track.set_corner_radius_all(2)
	slider.add_theme_stylebox_override(&"slider", track)
	slider.custom_minimum_size.x = 170.0
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var number := Label.new()
	number.custom_minimum_size.x = 48.0
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	slider.value_changed.connect(func(to: float) -> void:
		GameSettings.slide(setting, to)
		number.text = line[5] % to)
	_refreshers.append(func() -> void:
		slider.set_value_no_signal(GameSettings.value(setting))
		number.text = line[5] % GameSettings.value(setting)
		slider.editable = not usable.is_valid() or usable.call()
		row.modulate.a = 1.0 if slider.editable else 0.4)


func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = COLUMN
	column.add_theme_constant_override(&"separation", 6)
	add_child(column)
	return column


func _title(parent: Node, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", 19)
	parent.add_child(label)


## A line with its name on the left.
func _row(parent: Node, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	row.custom_minimum_size.y = 30.0
	parent.add_child(row)
	var label := Label.new()
	label.text = title
	label.modulate.a = 0.85
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := MultiplayerMenu.new_button(text, 4)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
