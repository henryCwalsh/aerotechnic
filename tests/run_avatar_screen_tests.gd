extends GameTest
## Checks the screen where an Avatar is put together, and what shows it in play.
## Groups: switches sliders presets keys opening bar

const BUILDER: int = KEY_B

## Without its type: "Net", which it uses, does not exist yet when this script is read.
var _screen: Variant


func _groups() -> Dictionary[String, Callable]:
	return {"switches": _switches, "sliders": _sliders, "presets": _presets, "keys": _keys, "opening": _opening, "bar": _bar}


## A map with an Avatar in it, with the screen open.
func _begin() -> void:
	_clear()
	root.get_node(^"Net").started = true
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	_screen = _world.get_node(^"TestRig/HudLayer/AvatarScreen")
	Classes.chosen = Classes.LOADOUTS.size()  # The Avatar card.
	await _frames(12)
	Classes.chosen = -1
	_screen.open()


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _press(code: int, down: bool = true) -> void:
	var event := AvatarKeys._event(code)
	event.set(&"pressed", down)
	root.push_input(event)
	await process_frame


func _switches() -> void:
	await _begin()
	_check("the player is an Avatar", _player.is_avatar(), _player.abilities.mobility.display_name)
	_screen._cards[&"glide"].pressed.emit()
	_check("a switch works at once", not _player.abilities.mobility.glide and _player.abilities.mobility.grapple, _player.build.switches[&"glide"])
	_screen.toggle(&"glide")
	_check("and goes back on", _player.abilities.mobility.glide, _player.build.switches[&"glide"])
	for pair: Array in [[&"bunny_hop", &"auto_hop"], [&"grapple", &"fast_harpoon"], [&"sprint", &"power_slide"]]:
		_screen.toggle(pair[0])
		var off: bool = _screen._cards[pair[1]].disabled
		_screen.toggle(pair[0])
		_check("%s needs %s" % [pair[1], pair[0]], off and not _screen._cards[pair[1]].disabled, off)
	for property: StringName in [&"gun", &"sword", &"bow", &"launcher", &"second_shotgun"]:
		_screen.toggle(property)
	_check("only the sniper rifle is left", _player.weapons.allowed_kits() == [WeaponHolder.Kit.SNIPER], _player.weapons.allowed_kits())
	_screen.toggle(&"sniper")
	_check("the last weapon stays", _player.abilities.mobility.sniper and _screen._weapons_on() == 1, _screen._note.text)
	_screen.switch_moves(false)
	_check("all moves off keeps the weapon", _screen.build.switches.values().count(true) == 1 and _player.abilities.mobility.sniper, _screen.build.switches.values().count(true))


func _sliders() -> void:
	await _begin()
	var line: Array = AvatarBuild.SLIDERS.filter(func(one: Array) -> bool: return one[1] == &"run_speed")[0]
	var row: Dictionary = _screen._rows[AvatarBuild.key_of(line)]
	var changes := [0]
	_player.build_changed.connect(func() -> void: changes[0] += 1)
	var slider := row.slider as HSlider
	for i: int in 20:
		slider.value = 8.5 + i * 0.25
	_check("dragging does not apply every step", changes[0] == 0 and _player.motor.tuning.run_speed == 8.0, changes[0])
	slider.drag_ended.emit(true)
	_check("letting go does", changes[0] == 1 and is_equal_approx(_player.motor.tuning.run_speed, slider.value), _player.motor.tuning.run_speed)
	_check("a changed slider can be reset", not (row.reset as Button).disabled, (row.number as Label).text)
	(row.reset as Button).pressed.emit()
	_screen.close()
	_check("closing applies what is left", _player.motor.tuning.run_speed == 8.0 and (row.reset as Button).disabled, _player.motor.tuning.run_speed)
	for each: Array in AvatarBuild.SLIDERS:
		var one: HSlider = _screen._rows[AvatarBuild.key_of(each)].slider
		if absf(one.value - float(each[7])) > 0.001:
			_check("%s can show its start value" % each[3], false, "%s, not %s" % [one.value, each[7]])


func _presets() -> void:
	await _begin()
	for title: String in AvatarPresets.ALL:
		var numbers: Dictionary = AvatarPresets.ALL[title].get("numbers", {})
		var known: bool = numbers.keys().all(func(key: StringName) -> bool: return _screen._rows.has(key))
		var switches: Array = AvatarPresets.ALL[title].get("on", [])
		known = known and switches.all(func(property: StringName) -> bool: return _screen._cards.has(property))
		var kept: bool = numbers.keys().all(func(key: StringName) -> bool:
			return is_equal_approx(AvatarPresets.make(title).numbers[key], numbers[key]))
		_screen.use_preset(title)
		_check("preset %s" % title, known and kept and _player.build.is_same(AvatarPresets.make(title)) and _screen._weapons_on() > 0, _player.weapons.allowed_kits())
	_screen.use_preset("Falcon")
	_screen.save_slot(2)
	_screen.use_preset("Everything")
	_screen.load_slot(3)
	_check("an empty slot does nothing", _player.build.is_same(AvatarBuild.new()) and _screen._load_buttons[2].disabled, _screen._load_buttons[2].disabled)
	_screen.load_slot(2)
	_check("a slot brings a build back", _player.build.is_same(AvatarPresets.make("Falcon")), _player.build.switches.values().count(true))


func _keys() -> void:
	await _begin()
	_screen.wait_for_key(&"avatar_dash")
	await _press(KEY_J)
	await _press(KEY_J, false)
	_check("a new key", AvatarKeys.codes_of(&"avatar_dash") == [KEY_J] and _screen.visible, AvatarKeys.codes_of(&"avatar_dash"))
	_screen.wait_for_key(&"avatar_dash")
	await _press(KEY_W)
	_check("W stays for walking, and it keeps asking", AvatarKeys.codes_of(&"avatar_dash") == [KEY_J] and _screen._waiting == &"avatar_dash", _screen._note.text)
	await _press(KEY_ESCAPE)
	_check("Esc only cancels", _screen._waiting == &"" and _screen.visible, _screen._note.text)
	_screen.wait_for_key(&"avatar_dash")
	await _press(-MOUSE_BUTTON_WHEEL_UP)
	_check("the wheel works, and double use is said", AvatarKeys.codes_of(&"avatar_dash") == [-MOUSE_BUTTON_WHEEL_UP]
			and AvatarKeys.shared_with(&"avatar_dash") == [&"avatar_last_weapon"] and _screen._note.text.contains("Previous weapon"), _screen._note.text)
	_screen.reset_keys()
	_check("reset", AvatarKeys.codes_of(&"avatar_dash") == [KEY_Q] and AvatarKeys.ALL.all(func(line: Array) -> bool:
		return AvatarKeys.shared_with(line[0]).is_empty()), AvatarKeys.codes_of(&"avatar_dash"))
	_check("no key belongs to the game too", AvatarKeys.ALL.all(func(line: Array) -> bool:
		return not (line[2] as Array).any(AvatarKeys.is_taken)), "")


func _opening() -> void:
	await _begin()
	var classes: Variant = _screen.class_screen
	await _press(KEY_ESCAPE)
	_check("Esc closes", not _screen.visible and not _screen.menu.is_open(), _screen.visible)
	await _press(BUILDER)
	_check("B opens", _screen.visible, _screen.visible)
	await _press(BUILDER)
	_check("B closes", not _screen.visible, _screen.visible)
	await _press(BUILDER)
	await _press(KEY_TAB)
	_check("Tab changes to the class screen", classes.visible and not _screen.visible, _screen.visible)
	await _press(BUILDER)
	_check("B does nothing there", not _screen.visible, _screen.visible)
	await _press(KEY_TAB)
	await _press(BUILDER)
	await _press(KEY_M)
	_check("M changes to the menu", _screen.menu.is_open() and not _screen.visible, _screen.visible)
	_screen.menu.close()
	_player.weapons.data.loadout = 0
	_player.follow_loadout()
	await _press(BUILDER)
	_check("only for Avatars", not _screen.visible, _screen.visible)

	AvatarBuild._test_settings.clear()
	classes.open()
	classes.choose(4)
	await _frames(20)
	_check("opens by itself the first time", _screen.visible and _player.is_avatar(), _player.is_avatar())
	_screen.close()
	classes.open()
	classes.choose(4)
	await _frames(20)
	_check("but only then", not _screen.visible, _screen.visible)
	Classes.chosen = -1


func _bar() -> void:
	await _begin()
	var bar: AbilityBar = _world.get_node(^"TestRig/HudLayer/AbilityBar")
	var names := func() -> Array: return bar.read().map(func(status: AbilityBar.Status) -> String: return status.name)
	_check("all recharging moves are shown", names.call().size() >= 9, names.call())
	_check("each has an icon and a key", bar.read().all(func(status: AbilityBar.Status) -> bool:
		return AbilityBar.ICONS.has(status.name) and AbilityBar.key_name(status.action) != "?"), "")
	_screen.use_preset("Falcon")
	_check("only the chosen ones", names.call() == ["Grapple", "Updraft"], names.call())
	_screen.use_preset("Junkrat")
	_player.weapons._change_kit(WeaponHolder.Kit.SHOTGUN)
	await _frames(25)
	_check("push shot with the shotgun", names.call()[0] == "Push shot" and _player.weapons.holds_shotgun(), names.call())
	_check("keys have short names", AbilityBar.key_name(&"avatar_next_weapon") == "Wheel down" and AbilityBar.key_name(&"avatar_swap") == "`", AbilityBar.key_name(&"avatar_swap"))
	_screen.use_preset("Everything")
	var weapons := _player.weapons
	weapons._change_kit(WeaponHolder.Kit.GUN)
	await _frames(25)
	_player.set_physics_process(false)
	for i: int in 6:  # Three quick notches, far faster than a weapon comes up.
		var command := InputCommand.new()
		command.buttons = InputCommand.Action.NEXT_KIT if i % 2 == 0 else 0
		weapons.simulate(command)
	_check("quick notches of the wheel all count", weapons.data.kit == weapons.allowed_kits()[3], weapons.kit_name())
	_check("weapons passed on the way are not the last used", weapons.data.previous_kit == WeaponHolder.Kit.GUN, weapons.data.previous_kit)
	_player.set_physics_process(true)
