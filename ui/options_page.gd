class_name OptionsPage
extends VBoxContainer
## The settings of the next match, for one mode at a time. Every line comes from
## MatchOptions, and the choices are kept in Net.

signal changed

const HIGH: float = 372.0
const WIDE: float = 848.0
const COLUMN: float = 392.0
const SLIDER: float = 120.0

## Option key to {line, slider, number}.
var rows: Dictionary[StringName, Dictionary] = {}
var unlock: MenuStyle.Toggle
var _mode: StringName = &""
var _scroll: ScrollContainer = ScrollContainer.new()
var _reset: Button


func _init() -> void:
	add_theme_constant_override(&"separation", 10)
	_scroll.custom_minimum_size = Vector2(WIDE, HIGH)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_reset = MenuStyle.button(self, "Reset these", func() -> void:
		Net.next_unlocked = false
		Net.reset_next_options(_mode)
		changed.emit())
	_reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func show_mode(mode: StringName) -> void:
	if mode != _mode:
		_mode = mode
		_build()
	unlock.on = Net.next_unlocked
	for key: StringName in rows:
		var row := rows[key]
		var value := Net.next_option(_mode, row.line)
		(row.slider as HSlider).set_value_no_signal(value)
		_tell(row, value)
	_reset.disabled = not Net.next_unlocked and Net.next_options.get(_mode, {}).is_empty()


func _tell(row: Dictionary, value: float) -> void:
	(row.number as Label).text = MatchOptions.text_of(row.line, value)
	(row.number as Label).modulate.a = MenuStyle.QUIET if is_equal_approx(value, MatchOptions.usual(row.line)) else 1.0


## Two columns. Each group goes where there is more room.
func _build() -> void:
	rows.clear()
	for old: Node in _scroll.get_children():
		_scroll.remove_child(old)
		old.queue_free()
	var both := HBoxContainer.new()
	both.mouse_filter = Control.MOUSE_FILTER_PASS
	both.add_theme_constant_override(&"separation", 40)
	_scroll.add_child(both)
	var columns: Array[VBoxContainer] = []
	for i: int in 2:
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_PASS
		column.custom_minimum_size.x = COLUMN
		column.add_theme_constant_override(&"separation", 3)
		both.add_child(column)
		columns.append(column)
	var groups: Dictionary[String, Array] = {}
	for line: Dictionary in MatchOptions.for_mode(_mode):
		(groups.get_or_add(line.group, []) as Array).append(line)
	for group: String in groups:
		var column := columns[0] if columns[0].get_child_count() <= columns[1].get_child_count() else columns[1]
		var title := MenuStyle.text(column, group, 20)
		title.add_theme_font_override(&"font", MenuStyle.BOLD)
		title.custom_minimum_size.y = 36.0
		title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		if group == "Players":
			_add_unlock(column)
		for line: Dictionary in groups[group]:
			_add_slider(column, line)


func _row(parent: Node, title: String, about: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.custom_minimum_size.y = 30.0
	row.tooltip_text = about
	parent.add_child(row)
	MenuStyle.text(row, title, 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row


## Every ability and wall move for free, and the saved builds, for everyone.
func _add_unlock(parent: Node) -> void:
	var row := _row(parent, "Unlock all abilities", "Everyone gets every ability and wall move for free, and can use their saved builds")
	unlock = MenuStyle.Toggle.new()
	unlock.tooltip_text = row.tooltip_text
	unlock.pressed.connect(func() -> void:
		Net.next_unlocked = not Net.next_unlocked
		changed.emit())
	row.add_child(unlock)


func _add_slider(parent: Node, line: Dictionary) -> void:
	var row := _row(parent, line.name, line.get("about", ""))
	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.mouse_filter = Control.MOUSE_FILTER_PASS
	slider.scrollable = false  # The wheel moves the page.
	slider.min_value = line.low
	slider.max_value = line.high
	slider.step = line.step
	slider.tooltip_text = row.tooltip_text
	slider.custom_minimum_size.x = SLIDER
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var number := MenuStyle.text(row, "", 16)
	number.custom_minimum_size.x = 68.0
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rows[line.key] = {"line": line, "slider": slider, "number": number}
	slider.value_changed.connect(func(to: float) -> void:
		Net.set_next_option(_mode, line, to)
		changed.emit())
	slider.drag_ended.connect(func(_moved: bool) -> void: Net.save_next_options())
