extends GameTest
## Checks the screen where an Avatar is put together, and what shows it in play.
## Groups: shop switches sliders saves keys opening bar

const BUILDER: int = KEY_B

## Without its type: "Net", which it uses, does not exist yet when this script is read.
var _screen: Variant


func _groups() -> Dictionary[String, Callable]:
	return {"shop": _shop, "switches": _switches, "sliders": _sliders, "saves": _saves, "keys": _keys, "opening": _opening, "bar": _bar}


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


func _buy(what: StringName) -> void:
	_screen._shop.cards[what].pressed.emit()


func _shop() -> void:
	await _begin()
	var net := root.get_node(^"Net")
	net.earned_alone = 0
	_player.use_build(AvatarBuild.starting())
	_screen.open()
	var build := _player.build
	_check("a new player has nothing that is for sale, and every passive", _on().is_empty() and not build.switches[&"wall_run"]
			and not build.switches[&"wall_climb"] and not build.switches[&"wall_kick"]
			and _screen._cards.keys().all(func(one: StringName) -> bool: return build.switches[one]), _on())
	_check("four abilities and two wall moves are for sale", _screen._shop.cards.keys() == [&"satchels", &"grapple", &"updraft", &"dash", &"wall_run", &"wall_kick"], _screen._shop.cards.keys())
	_buy(&"dash")
	_check("the first is free and works at once", _on() == [&"dash"] and _player.abilities.mobility.dash and AbilityShop.left(_player.build, 0) == 0, _on())
	_buy(&"grapple")
	_check("the second is not", _on() == [&"dash"] and _screen._note.text.contains("200 more"), _screen._note.text)
	_buy(&"dash")
	_buy(&"grapple")
	_check("the first can be changed", _on() == [&"grapple"], _on())
	_buy(&"wall_run")
	var mobility := _player.abilities.mobility
	_check("wall run brings the climb", mobility.wall_run and mobility.wall_climb and not mobility.wall_kick, "")
	_buy(&"wall_kick")
	mobility = _player.abilities.mobility
	_check("never both wall moves", mobility.wall_kick and not mobility.wall_run and not mobility.wall_climb, "")
	net.earned_alone = 1000
	for what: StringName in [&"satchels", &"dash", &"updraft"]:
		_buy(what)
	_check("three abilities at most", _on().size() == 3 and not _player.abilities.mobility.updraft and _screen._note.text.contains("Three"), _on())
	_check("two of them were paid", AbilityShop.left(_player.build, 1000) == 600, AbilityShop.left(_player.build, 1000))
	var bar: AbilityBar = _world.get_node(^"TestRig/HudLayer/AbilityBar")
	var names := bar.read().map(func(status: AbilityBar.Status) -> String: return status.name)
	_check("the bar has them and no wall move", names == ["Satchel", "Grapple", "Dash"], names)
	_check("dash is on Shift whatever else there is", AbilityBar.key_name(bar.read()[2].action) == "Shift", AbilityBar.key_name(bar.read()[2].action))
	_buy(&"satchels")
	_check("giving one back returns the points", AbilityShop.left(_player.build, 1000) == 800 and _on().size() == 2, _on())
	_screen.close()
	var next := AvatarBuild.load_saved()
	_check("the next game starts with nothing, and the same passives", AvatarBuild.has_saved() and next.picked().is_empty()
			and not next.switches[&"wall_kick"] and next.switches[&"glide"], next.slots)
	_check("numbers", _player.abilities.blast_tuning.satchel_charges == 2 and _player.abilities.blast_tuning.satchel_recharge == 4.0
			and is_equal_approx(_player.abilities.sword_tuning.dash_cooldown, 2.25) and _player.abilities.grapple_cooldown() == 5.0
			and _player.abilities.updraft_tuning.updraft_cooldown == 2.0, _player.abilities.sword_tuning.dash_cooldown)
	var old := ConfigFile.new()
	for line: Array in AvatarBuild.SLIDERS:
		old.set_value("build", AvatarBuild.key_of(line), 4.4)
	var loaded := AvatarBuild.load_from(old, "build")
	_check("saves from before get the new cooldowns and keep the rest", is_equal_approx(loaded.numbers[&"sword_movement/dash_cooldown"], 2.25)
			and is_equal_approx(loaded.numbers[&"movement/run_speed"], 4.4), loaded.numbers[&"sword_movement/dash_cooldown"])
	var cheat := AbilityShop.fit(AvatarBuild.from_wire(AvatarBuild.new().to_wire()), 200)
	_check("the host takes away what was not paid", AbilityShop.owned(cheat).size() == 2 and not cheat.switches[&"blink"]
			and cheat.switches[&"wall_run"] and not cheat.switches[&"wall_kick"], cheat.picked())
	net.earned_alone = 0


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
			and not _player.abilities.mobility.glide, _player.weapons.allowed_kits())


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
	var before := _on()
	_screen.load_slot(2)
	_check("a slot brings the passives and numbers back, not what costs points", not _player.build.switches[&"glide"]
			and _player.build.numbers == AvatarPresets.make("Falcon").numbers and _on() == before, _on())


func _keys() -> void:
	await _begin()
	_check("every key is on the page", _screen._key_buttons.size() == AvatarKeys.ALL.size(), _screen._key_buttons.size())
	_screen.wait_for_key(&"avatar_ability_1")
	await _press(KEY_J)
	await _press(KEY_J, false)
	_check("a new key", AvatarKeys.codes_of(&"avatar_ability_1") == [KEY_J] and _screen.visible, AvatarKeys.codes_of(&"avatar_ability_1"))
	var state: Label = _screen._shop.cards[&"satchels"].get_meta(&"state")
	_check("the card shows it", state.text == "J", state.text)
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
	await _press(KEY_TAB)
	_check("Tab changes to the weapons", weapons.visible and not _screen.visible, _screen.visible)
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
		_screen.buy(&"dash")
		_screen.close()
		weapons.open()
		weapons.confirm()
		await _frames(20)
		_check("but only once, and new weapons keep the abilities", not _screen.visible and _player.build.slots[3] == &"dash", _player.build.slots)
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
