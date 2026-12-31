class_name MultiplayerMenu
extends Control
## The start screen: join a game nearby or online, host one or play alone.
## Later it opens with M or Esc. A second tab holds the settings.

const WIDTH: float = 420.0

@export var loadout_screen: LoadoutScreen

var _name: LineEdit
var _address: LineEdit
var _status: Label
var _hint: Label
var _panel: PanelContainer
var _alone: VBoxContainer
var _together: VBoxContainer
var _games: VBoxContainer
var _info: Label
var _copy: Button
var _go_online: Button
var _switch: Button
var _start: Button
## Every pair of pickers shows the same choice.
var _pickers: Array[Array] = []
var _title: Label
var _back: ColorRect
var _play: Button
var _tabs: Array[Button] = []
var _settings: VBoxContainer
var _in_settings: bool = false
## The two sections of the settings.
var _general: VBoxContainer
var _visuals: VisualsPage
var _sections: Array[Button] = []


func _ready() -> void:
	_hint = Label.new()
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
	Net.door.changed.connect(_refresh)
	_panel.hide()
	_refresh()
	if not Net.started:
		open()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if event.is_action_pressed(&"open_menu") or (key and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE):
		if _panel.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.is_pressed() and _panel.visible:
		# A click beside the panel.
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_panel.show()
	_in_settings = false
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
	_show_hint()
	if not Net.is_online():
		Net.finder.stop()


## Runs an answer to the start screen, after picking weapons if that was not done yet.
func _begin(action: Callable) -> void:
	if not Classes.picked:
		hide_panel()
		loadout_screen.open_before(action)
	else:
		action.call()


func _play_alone() -> void:
	Net.play_alone()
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
	var tabs := HBoxContainer.new()
	rows.add_child(tabs)
	for title: String in ["Play", "Settings"]:
		var tab := _button(tabs, title, show_settings.bind(title == "Settings"))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.append(tab)
	_build_settings(rows)

	_alone = _column(rows)
	_text(_alone, "Your name")
	_name = _field(_alone, Net.player_name, "Name")
	_name.max_length = 16
	_text(_alone, "Join a game on your Wi-Fi", 20)
	_games = _column(_alone)
	_text(_alone, "Join a friend online", 20)
	var line := HBoxContainer.new()
	_alone.add_child(line)
	_address = _field(line, "", "Paste the address they sent you")
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.text_submitted.connect(func(_text_now: String) -> void: _join_typed())
	_button(line, "Join", _join_typed)
	_alone.add_child(HSeparator.new())
	_add_pickers(_alone)
	_button(_alone, "Host for friends online", func() -> void:
		_save_name()
		_begin(Net.host_online))
	_button(_alone, "Host on this Wi-Fi only", func() -> void:
		_save_name()
		_begin(Net.host))
	_play = _button(_alone, "Play alone", func() -> void:
		_save_name()
		_begin(_play_alone))

	_together = _column(rows)
	_info = _text(_together, "")
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_copy = _button(_together, "", func() -> void:
		DisplayServer.clipboard_set(Net.door.address)
		_copy.text = "Copied. Send it to your friends")
	_go_online = _button(_together, "", Net.host_online)
	_switch = _button(_together, "Switch team", Net.switch_team)
	_add_pickers(_together)
	_start = _button(_together, "Start this now", func() -> void: Net.start_match(Net.next_mode, Net.next_map))
	_button(_together, "Back to the game", close)
	_button(_together, "Leave", func() -> void: Net.leave())

	_status = _text(rows, "")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate = Color(1.0, 0.85, 0.4)


func show_settings(on: bool) -> void:
	if on and not _in_settings:
		# As tall as the other tab, so the tabs stay under the mouse.
		_settings.custom_minimum_size.y = (_alone if _alone.visible else _together).size.y
	_in_settings = on
	_refresh()


func show_section(visuals: bool) -> void:
	_visuals.visible = visuals
	_general.visible = not visuals
	for i: int in _sections.size():
		_sections[i].modulate.a = 1.0 if (i == 1) == visuals else 0.5


## General has one button for each switch, with its state on the right.
func _build_settings(parent: Node) -> void:
	_settings = _column(parent)
	var line := HBoxContainer.new()
	_settings.add_child(line)
	for title: String in ["General", "Visuals"]:
		_sections.append(_button(line, title, show_section.bind(title == "Visuals")))
	_general = _column(_settings)
	_visuals = VisualsPage.new()
	_settings.add_child(_visuals)
	show_section(false)
	for setting: StringName in [GameSettings.DEBUG_MENU, GameSettings.ABILITY_KEYS]:
		var words: Array = GameSettings.SWITCHES[setting]
		var button := _button(_general, words[0], Callable())
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var state := _text(button, "")
		state.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var show_state := func() -> void:
			state.text = "On" if GameSettings.is_on(setting) else "Off"
			state.modulate.a = 1.0 if GameSettings.is_on(setting) else 0.5
		button.pressed.connect(func() -> void:
			GameSettings.turn(setting, not GameSettings.is_on(setting))
			show_state.call())
		# Its own key may have changed it since.
		_general.visibility_changed.connect(show_state)
		show_state.call()
		_text(_general, words[1], 14).modulate.a = 0.7
	_build_pen_choice()


## Each press goes on to the other look of the third weapon.
func _build_pen_choice() -> void:
	var words: Array = GameSettings.CHOICES[GameSettings.PEN_STYLE]
	var button := _button(_general, words[0], Callable())
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var state := _text(button, "")
	state.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var show_state := func() -> void: state.text = words[1][GameSettings.choice(GameSettings.PEN_STYLE)]
	button.pressed.connect(func() -> void:
		GameSettings.choose(GameSettings.PEN_STYLE, (GameSettings.choice(GameSettings.PEN_STYLE) + 1) % (words[1] as Array).size())
		show_state.call())
	show_state.call()
	_text(_general, "Everyone carries it on 3. A hit gives you half your health back.", 14).modulate.a = 0.7


func _refresh() -> void:
	var alone := not Net.is_online() and not Net.rejoining
	_settings.visible = _in_settings
	_alone.visible = alone and not _in_settings
	_together.visible = not alone and not _in_settings
	for i: int in _tabs.size():
		_tabs[i].modulate.a = 1.0 if (i == 1) == _in_settings else 0.5
	_show_hint()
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
		_info.text = "You are hosting. %d of %d players.\nOn your Wi-Fi: press %s and pick your game, or type  %s\n%s" % [
				Net.roster.size(), Net.MAX_PLAYERS, AbilityBar.key_name(&"open_menu"), typed, _about_door(typed)]
	elif Net.is_online():
		_info.text = "In a game with %d players." % Net.roster.size()
	else:
		_info.text = ""
	_copy.visible = Net.is_host() and Net.door.status == NetDoor.Status.OPEN
	_copy.text = "Copy the address"
	_go_online.visible = Net.is_host() and Net.door.status in [NetDoor.Status.SHUT, NetDoor.Status.FAILED]
	_switch.visible = Net.team_of(Net.match_.local_id) > 0
	_start.visible = Net.is_host()
	_show_choice()
	_go_online.text = "Try again" if Net.door.status == NetDoor.Status.FAILED else "Let friends join online"
	_list_games()


## Two buttons that step through the modes and the maps. Only for whoever hosts.
func _add_pickers(parent: Node) -> void:
	var box := _column(parent)
	var mode := _button(box, "", func() -> void:
		Net.next_mode = (Net.next_mode + 1) % MatchRules.MODES.size()
		Net.next_map = Maps.fitting(Net.next_map, MatchRules.needs_hoops(Net.next_mode))
		_show_choice())
	var map := _button(box, "", func() -> void:
		Net.next_map = Maps.after(Net.next_map, MatchRules.needs_hoops(Net.next_mode))
		_show_choice())
	var about := _text(box, "", 14)
	about.modulate.a = 0.7
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pickers.append([box, mode, map, about])


func _show_choice() -> void:
	var mode := MatchRules.MODES[Net.next_mode]
	var map := Maps.ALL[Net.next_map]
	for picker: Array in _pickers:
		(picker[0] as Control).visible = not Net.is_online() or Net.is_host()
		(picker[1] as Button).text = "Mode:  %s   >" % mode.name
		(picker[2] as Button).text = "Map:  %s   >" % map.name
		(picker[3] as Label).text = "%s. %s." % [mode.about, map.about]


## For the host: whether friends elsewhere can get in.
func _about_door(local: String) -> String:
	match Net.door.status:
		NetDoor.Status.OPENING:
			return "Online: asking your router to let friends in…"
		NetDoor.Status.OPEN:
			return "Online: send friends this address. Only give it to people you know.\n%s" % Net.door.address
		NetDoor.Status.FAILED:
			return "Online: %s\nOr forward UDP port %d to %s in your router's settings yourself." % [
					Net.door.problem, Net.port, local.get_slice(":", 0)]
	return "Friends elsewhere cannot join yet."


## The line at the top while playing.
func _show_hint() -> void:
	var menu := AbilityBar.key_name(&"open_menu")
	_hint.text = "%s  Menu     %s  Weapons     %s  Abilities" % [menu, AbilityBar.key_name(&"open_weapons"), AbilityBar.key_name(&"avatar_builder")]
	if Net.is_host():
		match Net.door.status:
			NetDoor.Status.OPENING: _hint.text = "Getting ready for friends online…"
			NetDoor.Status.OPEN: _hint.text = "Friends can join online.  %s  Copy the address" % menu if Net.roster.size() < 2 else ""
			NetDoor.Status.FAILED: _hint.text = "Friends online cannot join yet.  %s  See why" % menu if Net.roster.size() < 2 else ""
			_: _hint.text = ""
	elif Net.is_online():
		_hint.text = ""
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	_hint.visible = Net.started and not _panel.visible and not _hint.text.is_empty()


func _list_games() -> void:
	for old: Node in _games.get_children():
		old.queue_free()
	if Net.finder.games.is_empty():
		_text(_games, "Looking for games…").modulate.a = 0.6
	for address: String in Net.finder.games:
		var game: Dictionary = Net.finder.games[address]
		var title := "%s's game   %d/%d" % [game.name, game.players, game.limit]
		if game.what:
			title += "\n%s" % game.what
		if game.protocol != Net.PROTOCOL:
			title += "   (other version)"
		_button(_games, title, func() -> void:
			_save_name()
			_begin(Net.join.bind(address, int(game.port))))


func _join_typed() -> void:
	if _address.text.strip_edges().is_empty():
		return
	var typed := NetDoor.read_address(_address.text, Net.PORT)
	if typed.is_empty():
		_status.text = "That address does not look right."
		_status.show()
		return
	_save_name()
	_begin(Net.join.bind(typed[0], typed[1]))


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
	var button := new_button(text, 8)
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


## In the look of this menu.
static func new_button(text: String, inside: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	for state: Array in [[&"normal", 0.2], [&"hover", 0.3], [&"pressed", 0.14]]:
		var back := StyleBoxFlat.new()
		back.bg_color = Color(state[1], state[1] * 1.15, state[1] * 1.4)
		back.set_corner_radius_all(5)
		back.set_content_margin_all(inside)
		button.add_theme_stylebox_override(state[0], back)
	return button
