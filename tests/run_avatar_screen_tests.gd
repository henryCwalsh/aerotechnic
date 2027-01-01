extends GameTest
## Checks the screen where an Avatar is put together, and what shows it in play.
## Groups: slots switches sliders saves keys opening bar

const BUILDER: int = KEY_B

## Without its type: "Net", which it uses, does not exist yet when this script is read.
var _screen: Variant


func _groups() -> Dictionary[String, Callable]:
	return {"slots": _slots, "switches": _switches, "sliders": _sliders, "saves": _saves, "keys": _keys, "opening": _opening, "bar": _bar}


## A map with an Avatar in it, with the screen open.
func _begin() -> void:
	_clear()
	root.get_node(^"Net").started = true
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	_screen = _world.get_node(^"TestRig/HudLayer/AvatarScreen")
	Classes.picked = true
	await _frames(12)
	Classes.picked = false
	_player.use_build(AvatarPresets.make("All-rounder"))  # Every weapon.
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


func _on() -> Array:
	return AvatarBuild.abilities().filter(func(one: StringName) -> bool: return _player.abilities.mobility.get(one))


func _slots() -> void:
	await _begin()
	var build := AvatarBuild.starting()
	_player.use_build(build)
	_screen.open()
	_check("a new player has four empty slots and nearly every passive", build.slots == [&"", &"", &"", &""] and _on().is_empty()
			and _screen._cards.keys().all(func(one: StringName) -> bool: return build.switches[one]), build.slots)
	for ability: StringName in [&"dash", &"grapple", &"updraft", &"satchels"]:
		_screen._choices[ability].pressed.emit()
	_check("four clicks fill them in order", _player.build.slots == [&"dash", &"grapple", &"updraft", &"satchels"] and _on().size() == 4, _player.build.slots)
	_screen._slots[1].pressed.emit()
	_screen._choices[&"blink"].pressed.emit()
	build = _player.build
	_check("a chosen one takes the place of what was there, at once", build.slots == [&"dash", &"blink", &"updraft", &"satchels"]
			and _player.abilities.mobility.blink and not _player.abilities.mobility.grapple and _on().size() == 4, build.slots)
	_check("what makes the grapple better waits for it", _screen._cards[&"fast_harpoon"].disabled, "")
	_screen.choose_slot(0)
	_screen.choose_ability(&"satchels")
	_check("one from another slot changes places", _player.build.slots == [&"satchels", &"blink", &"updraft", &"dash"], _player.build.slots)
	_screen.choose_ability(&"satchels")
	_check("a second click takes it out", _player.build.slots == [&"", &"blink", &"updraft", &"dash"] and not _player.abilities.mobility.satchels, _player.build.slots)
	_screen.choose_ability(&"ground_pound")
	var bar: AbilityBar = _world.get_node(^"TestRig/HudLayer/AbilityBar")
	var names := bar.read().map(func(status: AbilityBar.Status) -> String: return status.name)
	_check("the bar follows the slots", names == ["Pound", "Blink", "Updraft", "Dash"], names)
	_screen.close()
	_check("the next game starts with empty slots, and the same passives", AvatarBuild.has_saved() and AvatarBuild.load_saved().picked().is_empty()
			and AvatarBuild.load_saved().switches[&"glide"], AvatarBuild.load_saved().slots)
	_screen.open()
	_check("but in this one they stay", _screen.build.slots == [&"ground_pound", &"blink", &"updraft", &"dash"], _screen.build.slots)
	var cheat := AvatarBuild.new()
	_check("nobody gets more than four over the network", AvatarBuild.from_wire(cheat.to_wire()).picked().size() == 4 and cheat.picked().size() == 6, "")
	var old := ConfigFile.new()
	for line: Array in AvatarBuild.SWITCHES:
		old.set_value("build", line[0], true)
	_check("a build from before starts with nothing picked", AvatarBuild.load_from(old, "build").picked().is_empty(), AvatarBuild.load_from(old, "build").slots)
	old.set_value("build", AvatarBuild.SLOTS_KEY, [&"gun", 5, &"dash", &"dash", &"blink"])
	_check("nonsense in the file does no harm", AvatarBuild.load_from(old, "build").slots == [&"", &"", &"dash", &""], AvatarBuild.load_from(old, "build").slots)


func _switches() -> void:
	await _begin()
	_check("the player is an Avatar", _player.is_avatar(), _player.abilities.mobility.display_name)
	_screen._cards[&"glide"].pressed.emit()
	_check("a switch works at once", not _player.abilities.mobility.glide and _player.abilities.mobility.grapple, _player.build.switches[&"glide"])
	_screen.toggle(&"glide")
	_check("and goes back on", _player.abilities.mobility.glide, _player.build.switches[&"glide"])
	for pair: Array in [[&"bunny_hop", &"auto_hop"]]:
		_screen.toggle(pair[0])
		var off: bool = _screen._cards[pair[1]].disabled
		_screen.toggle(pair[0])
		_check("%s needs %s" % [pair[1], pair[0]], off and not _screen._cards[pair[1]].disabled, off)
	_check("weapons are not picked here", not _screen._cards.has(&"gun"), "")
	_screen.switch_passives(false)
	_check("all passives off keeps the weapons and abilities", _player.weapons.allowed_kits().size() == 6 and _player.abilities.mobility.dash
			and not _player.abilities.mobility.glide and not _player.abilities.mobility.wall_run, _player.weapons.allowed_kits())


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


func _saves() -> void:
	await _begin()
	for title: String in AvatarPresets.ALL:
		var numbers: Dictionary = AvatarPresets.ALL[title].get("numbers", {})
		var known: bool = numbers.keys().all(func(key: StringName) -> bool: return _screen._rows.has(key))
		var switches: Array = AvatarPresets.ALL[title].get("on", [])
		known = known and switches.all(func(property: StringName) -> bool: return AvatarBuild.new().switches.has(property))
		var kept: bool = numbers.keys().all(func(key: StringName) -> bool:
			return is_equal_approx(AvatarPresets.make(title).numbers[key], numbers[key]))
		_screen._use(AvatarPresets.make(title), "")
		_check("build %s" % title, known and kept and _player.build.is_same(AvatarPresets.make(title)) and not switches.any(func(one: StringName) -> bool: return not _player.build.switches[one]), _player.weapons.allowed_kits())
	_screen._use(AvatarPresets.make("Falcon"), "")
	_screen.save_slot(2)
	_screen._use(AvatarPresets.make("All-rounder"), "")
	_screen.load_slot(3)
	_check("an empty slot does nothing", _player.build.is_same(AvatarPresets.make("All-rounder")) and _screen._load_buttons[2].disabled, _screen._load_buttons[2].disabled)
	_screen.load_slot(2)
	_check("a slot brings a build back", _player.build.is_same(AvatarPresets.make("Falcon")), _player.build.switches.values().count(true))


func _keys() -> void:
	await _begin()
	_check("every key is on the page", _screen._key_buttons.size() == AvatarKeys.ALL.size(), _screen._key_buttons.size())
	_screen.wait_for_key(&"avatar_ability_1")
	await _press(KEY_J)
	await _press(KEY_J, false)
	_check("a new key", AvatarKeys.codes_of(&"avatar_ability_1") == [KEY_J] and _screen.visible, AvatarKeys.codes_of(&"avatar_ability_1"))
	_check("the slot shows it", (_screen._slots[0].get_meta(&"key") as Label).text == "J", (_screen._slots[0].get_meta(&"key") as Label).text)
	_screen.wait_for_key(&"avatar_ability_1")
	await _press(KEY_F1)
	_check("a key of the game itself is refused, and it keeps asking", AvatarKeys.codes_of(&"avatar_ability_1") == [KEY_J] and _screen._waiting == &"avatar_ability_1", _screen._note.text)
	await _press(KEY_ESCAPE)
	_check("Esc only cancels", _screen._waiting == &"" and _screen.visible, _screen._note.text)
	_screen.wait_for_key(&"avatar_ability_1")
	await _press(-MOUSE_BUTTON_WHEEL_UP)
	_check("the wheel works, and whoever had it gets the old key", AvatarKeys.codes_of(&"avatar_ability_1") == [-MOUSE_BUTTON_WHEEL_UP]
			and AvatarKeys.codes_of(&"avatar_last_weapon") == [KEY_J] and _screen._note.text.contains("Previous weapon"), _screen._note.text)
	_screen.wait_for_key(&"avatar_speed_shot")
	await _press(KEY_C)
	_check("one of two keys is just taken away", AvatarKeys.codes_of(&"crouch") == [KEY_CTRL] and AvatarKeys.codes_of(&"avatar_speed_shot") == [KEY_C], AvatarKeys.codes_of(&"crouch"))
	_screen.wait_for_key(&"move_forward")
	await _press(KEY_UP)
	_check("walking keys can change", AvatarKeys.codes_of(&"move_forward") == [KEY_UP], AvatarKeys.codes_of(&"move_forward"))
	AvatarKeys.set_up()
	_check("changed keys are kept", AvatarKeys.codes_of(&"move_forward") == [KEY_UP] and AvatarKeys.codes_of(&"crouch") == [KEY_CTRL], "")
	_screen.close()
	Input.action_release(&"move_forward")
	# What a key press gives the game. The mouse is never caught in tests.
	for case: Array in [[&"avatar_ability_2", InputCommand.Action.GRAPPLE], [&"avatar_speed_shot", InputCommand.Action.HEAL], [&"avatar_stab", InputCommand.Action.STAB]]:
		_check("%s does its thing" % case[0], _player.input.bindings[case[0]] == case[1], _player.input.bindings[case[0]])
	_screen.open()
	_screen.wait_for_key(&"open_menu")
	await _press(KEY_N)
	_screen.close()
	await _press(KEY_N)
	_check("the menu has its new key too", _screen.menu.is_open(), "")
	_screen.menu.close()
	_screen.reset_keys()
	_check("reset", AvatarKeys.codes_of(&"avatar_ability_1") == [KEY_Q] and AvatarKeys.codes_of(&"crouch") == [KEY_CTRL, KEY_C] and AvatarKeys.ALL.all(func(line: Array) -> bool:
		return AvatarKeys.shared_with(line[0]).is_empty()), AvatarKeys.codes_of(&"avatar_ability_1"))
	# Keys that were changed before the scoreboard had one of its own.
	for case: Array in [[{&"open_weapons": [KEY_TAB]}, KEY_TAB, KEY_L], [{&"open_weapons": [KEY_I]}, KEY_TAB, KEY_I],
			[{&"avatar_ability_1": [KEY_L]}, KEY_TAB, KEY_O], [{&"avatar_ability_1": [KEY_TAB], &"open_weapons": [KEY_Q]}, KEY_L, KEY_Q],
			[{&"avatar_ability_1": [KEY_L], &"open_weapons": [KEY_TAB]}, KEY_TAB, KEY_O], [{&"open_scores": [KEY_O]}, KEY_O, KEY_L]]:
		AvatarKeys.reset_all()
		var saved := AvatarBuild.settings()
		for action: StringName in case[0]:
			saved.set_value(AvatarKeys.SECTION, action, case[0][action])
		AvatarBuild.write_settings(saved)
		AvatarKeys.set_up()
		_check("old keys %s" % case[0], AvatarKeys.codes_of(&"open_scores") == [case[1]] and AvatarKeys.codes_of(&"open_weapons") == [case[2]]
				and AvatarKeys.ALL.all(func(line: Array) -> bool: return AvatarKeys.shared_with(line[0]).is_empty()),
				[AvatarKeys.codes_of(&"open_scores"), AvatarKeys.codes_of(&"open_weapons")])
	AvatarKeys.reset_all()
	_check("the start keys are those of the project", AvatarKeys.codes_of(&"move_forward") == [KEY_W], "")
	_check("no key belongs to the game too", AvatarKeys.ALL.all(func(line: Array) -> bool:
		return not (line[2] as Array).any(AvatarKeys.is_taken)), "")


func _opening() -> void:
	await _begin()
	var weapons: Variant = _screen.loadout_screen
	await _press(KEY_ESCAPE)
	_check("Esc closes", not _screen.visible and not _screen.menu.is_open(), _screen.visible)
	await _press(BUILDER)
	_check("B opens", _screen.visible, _screen.visible)
	await _press(BUILDER)
	_check("B closes", not _screen.visible, _screen.visible)
	await _press(BUILDER)
	await _press(KEY_L)
	_check("L changes to the weapons", weapons.visible and not _screen.visible, _screen.visible)
	await _press(BUILDER)
	_check("B comes back", _screen.visible and not weapons.visible, _screen.visible)
	await _press(KEY_M)
	_check("M changes to the menu", _screen.menu.is_open() and not _screen.visible, _screen.visible)
	_screen.menu.close()
	_player.weapons.data.loadout = 0
	_player.follow_loadout()
	await _press(BUILDER)
	_check("only for Avatars", not _screen.visible, _screen.visible)

	# Every game loads the map again, and the screen with it.
	for title: String in ["opens by itself in a game", "and again in the next one"]:
		_clear()
		_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_player = _world.get_node(^"TestRig/Player")
		_screen = _world.get_node(^"TestRig/HudLayer/AvatarScreen")
		weapons = _screen.loadout_screen
		root.get_node(^"Net").started = false
		Classes.picked = true
		await _frames(20)
		var early: bool = _screen.visible
		_screen.menu.close()
		root.get_node(^"Net").started = true
		weapons.open()
		weapons.confirm()
		await _frames(20)
		_check(title, not early and _screen.visible and _player.is_avatar() and _player.build.picked().is_empty(), _player.build.slots)
		_screen.choose_ability(&"dash")
		_screen.close()
		weapons.open()
		weapons.confirm()
		await _frames(20)
		_check("but only once, and new weapons keep the abilities", not _screen.visible and _player.build.slots[0] == &"dash", _player.build.slots)
	Classes.picked = false


func _bar() -> void:
	await _begin()
	var bar: AbilityBar = _world.get_node(^"TestRig/HudLayer/AbilityBar")
	var names := func() -> Array: return bar.read().map(func(status: AbilityBar.Status) -> String: return status.name)
	_check("only the four abilities are shown", names.call() == ["Dash", "Grapple", "Updraft", "Satchel"], names.call())
	_check("each has an icon and a key", bar.read().all(func(status: AbilityBar.Status) -> bool:
		return AbilityBar.ICONS.has(status.name) and AbilityBar.key_name(status.action) != "?"), "")
	_screen._use(AvatarPresets.make("Falcon"), "")
	_check("only the chosen ones", names.call() == ["Grapple", "Updraft"], names.call())
	_screen._use(AvatarPresets.make("Junkrat"), "")
	_player.weapons._change_kit(WeaponHolder.Kit.SHOTGUN)
	await _frames(25)
	_check("nothing for the shotgun", names.call() == ["Satchel"] and _player.weapons.holds_shotgun(), names.call())
	_check("keys have short names", AbilityBar.key_name(&"avatar_next_weapon") == "Wheel down" and AbilityBar.key_name(&"avatar_swap") == "`", AbilityBar.key_name(&"avatar_swap"))
	_screen._use(AvatarPresets.make("All-rounder"), "")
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
