class_name KeysPage
extends SettingsPage
## The keybinds section of the settings. Click a key, then press the new one.
## The keys are listed in AvatarKeys.

const WARNING: Color = Color(1.0, 0.42, 0.42)
const COLUMNS: Array[Array] = [["Movement", "Abilities", "Fighting"], ["Weapons", "Screens"]]
const ABOUT: String = "Click a key, then press the new one. If something else has it, the two change places."

var _buttons: Dictionary[StringName, Button] = {}
var _note: Label
## The action that waits for a new key, or "".
var _waiting: StringName = &""


func _fill() -> void:
	var column: VBoxContainer
	for groups: Array in COLUMNS:
		column = _column()
		for group: String in groups:
			_title(column, group)
			for line: Array in AvatarKeys.ALL:
				if line[3] == group:
					_add_key(column, line)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14.0
	column.add_child(gap)
	MenuStyle.button(column, "Reset all keys", reset_keys).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_note = MenuStyle.text(column, ABOUT, 15, 0.7)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	visibility_changed.connect(func() -> void:
		_stop_waiting()
		_say(ABOUT))


## A new key is taken before any button can see it.
func _input(event: InputEvent) -> void:
	if _waiting == &"" or not is_visible_in_tree():
		return
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo():
		_take_key(AvatarKeys.code_of(event))


func refresh() -> void:
	super()
	for action: StringName in _buttons:
		var button := _buttons[action]
		button.text = _keys_text(action)
		button.add_theme_color_override(&"font_color", Color.WHITE if AvatarKeys.shared_with(action).is_empty() else WARNING)


func wait_for_key(action: StringName) -> void:
	_stop_waiting()
	_waiting = action
	_buttons[action].text = "Press a key…"
	_say("Press a key or a mouse button. Esc cancels.")


func reset_keys() -> void:
	AvatarKeys.reset_all()
	_stop_waiting()
	_say("All keys are back to how they started.")


func _stop_waiting() -> void:
	_waiting = &""
	refresh()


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


func _say(text: String, color: Color = Color.WHITE) -> void:
	_note.text = text
	_note.add_theme_color_override(&"font_color", color)


func _add_key(parent: Node, line: Array) -> void:
	var row := _row(parent, line[1])
	var button := MenuStyle.button(row, "", wait_for_key.bind(line[0]))
	button.add_theme_font_size_override(&"font_size", 15)
	button.custom_minimum_size.x = 180.0
	for state: StringName in MenuStyle.STATES:
		button.add_theme_stylebox_override(state, MenuStyle.plate(false, state == &"hover", 3.0))
	_buttons[line[0]] = button


static func _label_of(action: StringName) -> String:
	for line: Array in AvatarKeys.ALL:
		if line[0] == action:
			return line[1]
	return ""


static func _keys_text(action: StringName) -> String:
	var events := InputMap.action_get_events(action)
	return " or ".join(events.map(AbilityBar.event_name)) if events else "None"
