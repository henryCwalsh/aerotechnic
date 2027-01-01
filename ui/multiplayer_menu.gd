class_name MultiplayerMenu
extends Control
## The start screen, and the menu that opens with M or Esc later. A few big words
## on the left, and what belongs to the picked one on the right.

## Laid out for a window this big. It grows and shrinks with the real one.
const LAYOUT: Vector2 = Vector2(1600, 900)
const LEFT: float = 110.0
## Where the pages start, sideways, and how wide the small ones are.
const PAGE: float = 660.0
const WIDTH: float = 460.0
const LIST_TOP: float = 300.0
const PICKER_LETTERS: int = 22

@export var loadout_screen: LoadoutScreen

var _hint: Label
var _hands_shown: bool = true
var _panel: Control
var _back: ColorRect
var _stage: Control
var _count: Label
var _status: Label
var _name: LineEdit
var _name_line: Control
## What can be picked on the left, by name, from top to bottom.
var _entries: Dictionary[StringName, MenuStyle.Entry] = {}
var _pages: Dictionary[StringName, Control] = {}
## The open page, or "".
var _page: StringName = &""
## What the arrow keys are on, or "".
var _aim: StringName = &""

var _games: VBoxContainer
var _address: LineEdit
## Every pair of pickers shows the same choice, as [mode, map, words].
var _pickers: Array[Array] = []
var _wifi: Label
var _online: Label
var _about_online: Label
var _copy: Button
var _go_online: Button
var _settings: Control
## The sections of the settings by title, as [page, tab].
var _sections: Dictionary[String, Array] = {}
## The "Unlock all abilities" switches, which all show the same choice.
var _unlocks: Array[MenuStyle.Toggle] = []


func _ready() -> void:
	theme = MenuStyle.theme()
	_hint = MenuStyle.text(self, "", 16, 0.6)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	_build()
	resized.connect(_fit)
	_fit()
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
		if not _panel.visible:
			open()
		elif Net.started:
			close()
		else:
			show_page(&"")
		get_viewport().set_input_as_handled()
	elif key and key.pressed and _panel.visible and key.physical_keycode in [KEY_UP, KEY_DOWN, KEY_ENTER, KEY_KP_ENTER]:
		match key.physical_keycode:
			KEY_UP: _aim_next(-1)
			KEY_DOWN: _aim_next(1)
			_:
				if _aim and not key.echo:
					_entries[_aim].pressed.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and _panel.visible:
		# Letting go counts too, or the game behind the menu takes the mouse.
		if event.is_pressed():  # A click beside everything.
			get_viewport().gui_release_focus()
			close()
		get_viewport().set_input_as_handled()


## Nobody plays while the menu is on the screen, whatever took the mouse.
func _process(_delta: float) -> void:
	if _panel.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func open() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_panel.show()
	_aim = &""
	# Whoever waits for friends wants the address.
	_page = &"invite" if Net.is_host() and Net.roster.size() < 2 else &""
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
	get_viewport().gui_release_focus()
	_panel.hide()
	_show_hint()
	if not Net.is_online():
		Net.finder.stop()


## Opens a page, or closes it if it is open already. "" is only the list.
func show_page(page: StringName) -> void:
	get_viewport().gui_release_focus()
	_page = &"" if page == _page else page
	_aim = &""
	_refresh()


func show_settings(on: bool) -> void:
	if on != (_page == &"settings"):
		show_page(&"settings" if on else &"")


func show_section(title: String) -> void:
	for section: String in _sections:
		(_sections[section][0] as Control).visible = section == title
		MenuStyle.mark_tab(_sections[section][1], section == title)


func _aim_next(way: int) -> void:
	var shown := _entries.keys().filter(func(entry: StringName) -> bool: return _entries[entry].visible)
	var here := shown.find(_aim)
	_aim = shown[posmod(here + way, shown.size()) if here >= 0 else 0 if way > 0 else -1]
	for entry: StringName in _entries:
		_entries[entry].aimed = entry == _aim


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


# --- Building it ---

func _build() -> void:
	_panel = Control.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back = ColorRect.new()
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material_now := ShaderMaterial.new()
	material_now.shader = preload("res://ui/menu_back.gdshader")
	_back.material = material_now
	_panel.add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_stage)
	MenuStyle.title(_stage, "Aerotechnic", 54).position = Vector2(LEFT, 104)
	_count = MenuStyle.text(_stage, "", 16, MenuStyle.QUIET)
	_count.position = Vector2(LEFT + 2.0, 184)

	var list := _column(4)
	list.position = Vector2(LEFT, LIST_TOP)
	_add_entry(list, &"play", "Play", func() -> void:
		_save_name()
		_begin(_play_alone))
	_add_entry(list, &"resume", "Resume", close)
	_add_entry(list, &"match", "Match")
	_add_entry(list, &"invite", "Invite")
	_add_entry(list, &"host", "Host")
	_add_entry(list, &"join", "Join")
	_add_entry(list, &"team", "Switch team", Net.switch_team)
	_add_entry(list, &"settings", "Settings")
	_add_entry(list, &"leave", "Leave", func() -> void: Net.leave())

	_name_line = _line(_stage)
	_name_line.position = Vector2(LEFT, 808)
	MenuStyle.text(_name_line, "Name", 15, MenuStyle.QUIET)
	_name = _field(_name_line, Net.player_name, "Name")
	_name.max_length = 16
	_name.custom_minimum_size.x = 220.0
	_name.text_submitted.connect(func(_text_now: String) -> void:
		_save_name()
		_name.release_focus())

	_build_host(_new_page(&"host"))
	_build_join(_new_page(&"join"))
	var now := _new_page(&"match")
	_add_pickers(now)
	_buttons(now, [["Start", func() -> void: Net.start_match(Net.next_mode, Net.next_map), true]])
	_build_invite(_new_page(&"invite"))
	_build_settings(_new_page(&"settings"))

	_status = MenuStyle.text(_stage, "", 18)
	_status.position = Vector2(PAGE, 800)
	_status.size = Vector2(LAYOUT.x - PAGE - LEFT, 60)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Without something to do it opens the page of the same name.
func _add_entry(parent: Node, entry: StringName, words: String, action: Callable = Callable()) -> void:
	var line := MenuStyle.Entry.new(words)
	line.pressed.connect(action if action.is_valid() else show_page.bind(entry))
	parent.add_child(line)
	_entries[entry] = line


func _new_page(page: StringName) -> VBoxContainer:
	var made := _column(14)
	# Clicks between two lines do not close the menu.
	made.mouse_filter = Control.MOUSE_FILTER_STOP
	made.position = Vector2(PAGE, LIST_TOP + 12.0)
	made.custom_minimum_size.x = WIDTH
	_pages[page] = made
	return made


func _build_host(page: Control) -> void:
	_add_pickers(page)
	_buttons(page, [
		["Online", func() -> void:
			_save_name()
			_begin(Net.host_online), true, "Friends anywhere can join"],
		["Wi-Fi only", func() -> void:
			_save_name()
			_begin(Net.host), false, "Only for people in your home"]])


func _build_join(page: Control) -> void:
	_games = VBoxContainer.new()
	_games.add_theme_constant_override(&"separation", 8)
	page.add_child(_games)
	var line := _line(page)
	_address = _field(line, "", "Friend's address")
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.text_submitted.connect(func(_text_now: String) -> void: _join_typed())
	MenuStyle.button(line, "Join", _join_typed).custom_minimum_size = Vector2(110, 40)


func _build_invite(page: Control) -> void:
	_wifi = _fact(page, "Wi-Fi")
	_online = _fact(page, "Online")
	_about_online = MenuStyle.text(page, "", 15, MenuStyle.QUIET)
	_about_online.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var made := _buttons(page, [
		["Copy address", func() -> void:
			DisplayServer.clipboard_set(Net.door.address)
			_copy.text = "Copied", true],
		["", Net.host_online, true]])
	_copy = made[0]
	_go_online = made[1]


func _build_settings(page: Control) -> void:
	_settings = page
	page.position.y = 100.0
	var line := _line(page)
	for section: Array in [["General", GeneralPage.new()], ["Visuals", VisualsPage.new()], ["Keybinds", KeysPage.new()], ["Dev tools", DevPage.new()]]:
		page.add_child(section[1])
		_sections[section[0]] = [section[1], MenuStyle.tab(line, section[0], show_section.bind(section[0]))]
	show_section("General")


## What is played, and where.
func _add_pickers(page: Control) -> void:
	var steppers: Array[Stepper] = []
	for title: String in ["Mode", "Map"]:
		var line := _line(page)
		MenuStyle.text(line, title, 17, MenuStyle.QUIET).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var stepper := Stepper.new(330.0, PICKER_LETTERS)
		line.add_child(stepper)
		steppers.append(stepper)
	steppers[0].stepped.connect(func(way: int) -> void:
		Net.next_mode = posmod(Net.next_mode + way, MatchRules.MODES.size())
		Net.next_map = Maps.fitting(Net.next_map, MatchRules.needs_hoops(Net.next_mode))
		_show_choice())
	steppers[1].stepped.connect(func(way: int) -> void:
		Net.next_map = Maps.after(Net.next_map, MatchRules.needs_hoops(Net.next_mode), way)
		_show_choice())
	_pickers.append(steppers)
	_add_unlock(page)
	page.add_child(Control.new())  # A little room before the buttons.


## Every ability and wall move for free, and the saved builds, for everyone.
func _add_unlock(page: Control) -> void:
	var line := _line(page)
	line.tooltip_text = "Everyone gets every ability and wall move for free, and can use their saved builds"
	MenuStyle.text(line, "Unlock all abilities", 17, MenuStyle.QUIET).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var toggle := MenuStyle.Toggle.new()
	toggle.tooltip_text = line.tooltip_text
	toggle.pressed.connect(func() -> void:
		Net.next_unlocked = not Net.next_unlocked
		_show_choice())
	line.add_child(toggle)
	_unlocks.append(toggle)


## Next to each other, as [words, action, filled, what it is for].
func _buttons(page: Control, lines: Array) -> Array[Button]:
	var row := _line(page)
	row.add_theme_constant_override(&"separation", 16)
	var made: Array[Button] = []
	for line: Array in lines:
		var button := MenuStyle.button(row, line[0], line[1], line[2])
		button.custom_minimum_size = Vector2(170, 46)
		button.tooltip_text = line[3] if line.size() > 3 else ""
		made.append(button)
	return made


func _fact(page: Control, title: String) -> Label:
	var line := _line(page)
	MenuStyle.text(line, title, 17, MenuStyle.QUIET).custom_minimum_size.x = 90.0
	return MenuStyle.text(line, "", PICKER_LETTERS)


func _column(gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", gap)
	_stage.add_child(column)
	return column


func _line(parent: Node) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_theme_constant_override(&"separation", 18)
	parent.add_child(line)
	return line


func _field(parent: Node, text: String, example: String) -> LineEdit:
	var field := LineEdit.new()
	field.text = text
	field.placeholder_text = example
	parent.add_child(field)
	return field


func _fit() -> void:
	var share := minf(size.x / LAYOUT.x, size.y / LAYOUT.y)
	_stage.scale = Vector2.ONE * share
	# On a wide screen the words stay at the left.
	_stage.position = Vector2(0.0, (size.y - LAYOUT.y * share) * 0.5)


# --- Showing how things are ---

func _refresh() -> void:
	var alone := not Net.is_online() and not Net.rejoining
	var hosting := Net.is_host()
	var shown: Dictionary[StringName, bool] = {
		&"play": alone and not Net.started, &"resume": Net.started, &"match": hosting, &"invite": hosting, &"host": alone, &"join": alone,
		&"team": Net.team_of(Net.match_.local_id) > 0, &"settings": true, &"leave": not alone,
	}
	if _page and not shown[_page]:
		_page = &""
	if _aim and not shown[_aim]:
		_aim = &""
	for entry: StringName in _entries:
		_entries[entry].visible = shown[entry]
		_entries[entry].on = entry == _page
		_entries[entry].aimed = entry == _aim
	for page: StringName in _pages:
		_pages[page].visible = page == _page
	(_back.material as ShaderMaterial).set_shader_parameter(&"start", 0.0 if Net.started else 1.0)
	_name_line.visible = alone
	_count.text = "%d of %d players" % [Net.roster.size(), Net.MAX_PLAYERS] if Net.is_online() else ""
	_status.text = Net.last_notice
	_show_hint()
	_show_choice()
	_show_door()
	_list_games()


func _show_choice() -> void:
	var mode := MatchRules.MODES[Net.next_mode]
	var map := Maps.ALL[Net.next_map]
	for picker: Array in _pickers:
		(picker[0] as Stepper).show_text(mode.name)
		(picker[1] as Stepper).show_text(map.name)
	for toggle: MenuStyle.Toggle in _unlocks:
		toggle.on = Net.next_unlocked


## For the host: how friends get in.
func _show_door() -> void:
	if not Net.is_host():
		return
	var addresses := NetFinder.local_addresses()
	var local := addresses[0] if not addresses.is_empty() else "this computer's address"
	_wifi.text = local + (":%d" % Net.port if Net.port != Net.PORT else "")
	var status := Net.door.status
	_copy.visible = status == NetDoor.Status.OPEN
	_copy.text = "Copy address"
	_go_online.visible = status in [NetDoor.Status.SHUT, NetDoor.Status.FAILED]
	_go_online.text = "Try again" if status == NetDoor.Status.FAILED else "Go online"
	match status:
		NetDoor.Status.OPENING:
			_online.text = "Opening…"
			_about_online.text = "Asking your router to let friends in."
		NetDoor.Status.OPEN:
			_online.text = Net.door.address
			_about_online.text = "Only give it to people you know."
		NetDoor.Status.FAILED:
			_online.text = "Closed"
			_about_online.text = "%s\nOr forward UDP port %d to %s in your router's settings yourself." % [Net.door.problem, Net.port, local]
		_:
			_online.text = "Off"
			_about_online.text = "Friends elsewhere cannot join yet."


## The line at the top while playing.
func _show_hint() -> void:
	var menu := AbilityBar.key_name(&"open_menu")
	_hint.text = "%s  Menu     %s  Weapons     %s  Buy" % [menu, AbilityBar.key_name(&"open_weapons"), AbilityBar.key_name(&"avatar_builder")]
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
	if _hands_shown == Net.started:
		return
	# Nobody plays yet, so the picture behind the start screen has no hands.
	_hands_shown = Net.started
	for part: NodePath in [^"PlayerView/Camera3D/WeaponView", ^"PlayerView/Camera3D/Arms/Model"]:
		(loadout_screen.player.get_node(part) as Node3D).visible = Net.started


func _list_games() -> void:
	for old: Node in _games.get_children():
		old.queue_free()
	if Net.finder.games.is_empty():
		MenuStyle.text(_games, "Looking for games on your Wi-Fi…", 17, MenuStyle.QUIET)
	for address: String in Net.finder.games:
		var game: Dictionary = Net.finder.games[address]
		var button := MenuStyle.button(_games, "", func() -> void:
			_save_name()
			_begin(Net.join.bind(address, int(game.port))))
		button.custom_minimum_size.y = 62.0
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left = 26.0
		line.offset_right = -26.0
		var words := VBoxContainer.new()
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override(&"separation", -2)
		line.add_child(words)
		MenuStyle.text(words, game.name, 20)
		var about: String = "Other version" if game.protocol != Net.PROTOCOL else game.what
		if about:
			MenuStyle.text(words, about, 14, MenuStyle.QUIET)
		MenuStyle.text(line, "%d/%d" % [game.players, game.limit], 20)


func _join_typed() -> void:
	if _address.text.strip_edges().is_empty():
		return
	var typed := NetDoor.read_address(_address.text, Net.PORT)
	if typed.is_empty():
		_status.text = "That address does not look right."
		return
	_save_name()
	_begin(Net.join.bind(typed[0], typed[1]))


func _save_name() -> void:
	Net.set_player_name(_name.text)
