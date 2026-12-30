class_name MultiplayerMenu
extends Control
## The start screen: join a game on the same Wi-Fi, host one or play alone.
## Later it opens with M or Esc.

const WIDTH: float = 420.0

@export var class_screen: ClassScreen

var _name: LineEdit
var _address: LineEdit
var _status: Label
var _hint: Label
var _panel: PanelContainer
var _alone: VBoxContainer
var _together: VBoxContainer
var _games: VBoxContainer
var _info: Label
var _title: Label
var _back: ColorRect
var _play: Button


func _ready() -> void:
	_hint = Label.new()
	show_avatar_key(false)
	_hint.modulate.a = 0.6
	add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	_build()
	Net.notice.connect(func(text: String) -> void:
		# Joining can fail after the panel closed. Then try again from here.
		if text and not Net.is_online() and not Net.rejoining and not is_open():
			open()
		_refresh())
	Net.roster_changed.connect(_refresh)
	Net.finder.changed.connect(_list_games)
	_panel.hide()
	_refresh()
	if not Net.started:
		open()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode in [KEY_M, KEY_ESCAPE]:
		if _panel.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.is_pressed() and _panel.visible:
		# A click beside the panel.
		close()
		get_viewport().set_input_as_handled()


## Only an Avatar has a screen of its own.
func show_avatar_key(on: bool) -> void:
	_hint.text = "M  Play with others     Tab  Change class"
	if on:
		_hint.text += "     %s  Avatar screen" % AbilityBar.key_name(&"avatar_builder")
	if _hint.is_inside_tree():
		_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)


func open() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_panel.show()
	_hint.hide()
	# Automatic tests should not call out on the network.
	if not Net.is_online() and DisplayServer.get_name() != "headless":
		Net.finder.look()
	_refresh()


func close() -> void:
	if not Net.started:
		return
	hide_panel()
	var player := (get_tree().get_first_node_in_group(&"local_player") as Player)
	if player:
		player.input.capture_mouse()


func is_open() -> bool:
	return _panel.visible


func hide_panel() -> void:
	_panel.hide()
	_back.hide()
	_hint.visible = Net.started and not Net.is_online()
	if not Net.is_online():
		Net.finder.stop()


## Runs an answer to the start screen, after choosing a class if there is none.
func _begin(action: Callable) -> void:
	if Classes.chosen < 0:
		hide_panel()
		class_screen.open_before(action)
	else:
		action.call()


func _play_alone() -> void:
	Net.started = true
	Net.last_notice = ""
	close()


func _build() -> void:
	_back = ColorRect.new()
	_back.color = Color(0.03, 0.04, 0.06, 0.8)
	add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.07, 0.08, 0.1, 0.94)
	back.set_corner_radius_all(8)
	back.set_content_margin_all(22)
	_panel.add_theme_stylebox_override(&"panel", back)
	middle.add_child(_panel)
	var rows := _column(_panel)
	rows.custom_minimum_size.x = WIDTH
	_title = _text(rows, "", 26)

	_alone = _column(rows)
	_text(_alone, "Your name")
	_name = _field(_alone, Net.player_name, "Name")
	_name.max_length = 16
	_text(_alone, "Join a game on your Wi-Fi", 20)
	_games = _column(_alone)
	var line := HBoxContainer.new()
	_alone.add_child(line)
	_address = _field(line, "", "Or type the host's address")
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.text_submitted.connect(func(_text_now: String) -> void: _join_typed())
	_button(line, "Join", _join_typed)
	_alone.add_child(HSeparator.new())
	_button(_alone, "Host a game", func() -> void:
		_save_name()
		_begin(Net.host))
	_play = _button(_alone, "Play alone", func() -> void:
		_save_name()
		_begin(_play_alone))

	_together = _column(rows)
	_info = _text(_together, "")
	_button(_together, "Back to the game", close)
	_button(_together, "Leave", func() -> void: Net.leave())

	_status = _text(rows, "")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate = Color(1.0, 0.85, 0.4)


func _refresh() -> void:
	_alone.visible = not Net.is_online() and not Net.rejoining
	_together.visible = not _alone.visible
	_hint.visible = Net.started and not Net.is_online() and not _panel.visible
	_title.text = "Multiplayer" if Net.started else "AEROTECHNIC"
	_title.add_theme_font_size_override(&"font_size", 26 if Net.started else 44)
	_back.visible = not Net.started and _panel.visible
	_play.visible = not Net.started
	_status.text = Net.last_notice
	_status.visible = not Net.last_notice.is_empty()
	if Net.is_host():
		var addresses := NetFinder.local_addresses()
		var typed := addresses[0] if not addresses.is_empty() else "this computer's address"
		if Net.port != Net.PORT:
			typed += ":%d" % Net.port
		_info.text = "You are hosting. %d of %d players.\nOthers on your Wi-Fi press M and pick your game,\nor type  %s" % [
				Net.roster.size(), Net.MAX_PLAYERS, typed]
	elif Net.is_online():
		_info.text = "In a game with %d players." % Net.roster.size()
	else:
		_info.text = ""
	_list_games()


func _list_games() -> void:
	for old: Node in _games.get_children():
		old.queue_free()
	if Net.finder.games.is_empty():
		_text(_games, "Looking for games…").modulate.a = 0.6
	for address: String in Net.finder.games:
		var game: Dictionary = Net.finder.games[address]
		var title := "%s's game   %d/%d" % [game.name, game.players, game.limit]
		if game.protocol != Net.PROTOCOL:
			title += "   (other version)"
		_button(_games, title, func() -> void:
			_save_name()
			_begin(Net.join.bind(address, int(game.port))))


func _join_typed() -> void:
	var typed := _address.text.strip_edges()
	if typed.is_empty():
		return
	_save_name()
	var at_port := Net.PORT
	if typed.count(":") == 1:
		at_port = clampi(typed.get_slice(":", 1).to_int(), 1, 65535)
		typed = typed.get_slice(":", 0)
	_begin(Net.join.bind(typed, at_port))


func _save_name() -> void:
	Net.set_player_name(_name.text)


func _column(parent: Node) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	parent.add_child(column)
	return column


func _text(parent: Node, text: String, font_size: int = 16) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label


func _field(parent: Node, text: String, example: String) -> LineEdit:
	var field := LineEdit.new()
	field.text = text
	field.placeholder_text = example
	parent.add_child(field)
	return field


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	for state: Array in [[&"normal", 0.2], [&"hover", 0.3], [&"pressed", 0.14]]:
		var back := StyleBoxFlat.new()
		back.bg_color = Color(state[1], state[1] * 1.15, state[1] * 1.4)
		back.set_corner_radius_all(5)
		back.set_content_margin_all(8)
		button.add_theme_stylebox_override(state[0], back)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
