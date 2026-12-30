class_name ClassMenu
extends CanvasLayer
## A button for each class, shown whenever the mouse is free (Esc). Clicking one
## picks it and goes back to the game.

signal picked(path: String)

const HINT_TIME: float = 6.0

var _panel: PanelContainer
var _list: VBoxContainer
var _hint: Label
var _paths: Array[String] = []
var _hint_time_left: float = HINT_TIME


func _init() -> void:
	layer = 5
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.1, 0.88)
	style.set_content_margin_all(20.0)
	style.set_corner_radius_all(6)
	_panel.add_theme_stylebox_override(&"panel", style)
	_panel.hide()
	add_child(_panel)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 10)
	_panel.add_child(_list)
	_list.add_child(_label("Choose your class", 24))

	_hint = _label("Esc to choose a class", 18)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_top = 24.0
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)


func setup(paths: Array[String]) -> void:
	_paths = paths
	var group := ButtonGroup.new()
	for path: String in paths:
		var mobility := load(path) as MobilityClass
		var button := Button.new()
		button.text = "%s\n%s" % [mobility.display_name, mobility.summary]
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(520, 76)
		button.focus_mode = Control.FOCUS_NONE  # Space and Enter belong to the game.
		button.add_theme_font_size_override(&"font_size", 18)
		var chosen := StyleBoxFlat.new()
		chosen.bg_color = Color(0.2, 0.42, 0.62)
		chosen.set_corner_radius_all(4)
		button.add_theme_stylebox_override(&"pressed", chosen)
		button.pressed.connect(picked.emit.bind(path))
		_list.add_child(button)
	_list.add_child(_label("Click outside to keep playing", 14))


func buttons() -> Array[Button]:
	var found: Array[Button] = []
	found.assign(_list.get_children().filter(func(child: Node) -> bool: return child is Button))
	return found


## Shows which class is being played.
func mark(path: String) -> void:
	var all := buttons()
	for i: int in all.size():
		all[i].set_pressed_no_signal(_paths[i] == path)


func _process(delta: float) -> void:
	_panel.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	_hint_time_left -= delta
	_hint.visible = _hint_time_left > 0.0 and not _panel.visible


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	return label
