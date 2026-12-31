class_name Stepper
extends HBoxContainer
## One of a few things, with an arrow on each side that goes back or on. A click
## on the words goes on too.

signal stepped(way: int)

var _name: Button


func _init(wide: float, font_size: int) -> void:
	add_theme_constant_override(&"separation", 0)
	for way: int in [-1, 0, 1]:
		if way == 0:
			_name = Button.new()
			_name.focus_mode = Control.FOCUS_NONE
			_name.custom_minimum_size.x = wide - 56.0
			_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_name.add_theme_font_size_override(&"font_size", font_size)
			for state: StringName in MenuStyle.STATES:
				_name.add_theme_stylebox_override(state, StyleBoxEmpty.new())
			_name.pressed.connect(func() -> void: stepped.emit(1))
			add_child(_name)
			continue
		var arrow := MenuStyle.Arrow.new(way, font_size * 0.36)
		arrow.pressed.connect(func() -> void: stepped.emit(way))
		add_child(arrow)


func show_text(text: String) -> void:
	_name.text = text
