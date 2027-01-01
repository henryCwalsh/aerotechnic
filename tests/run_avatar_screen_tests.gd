extends GameTest
## Checks the buy phase, the dev tools and keybinds in the settings, and what shows
## the abilities in play.
## Groups: shop unlocked switches sliders keys opening bar

const BUILDER: int = KEY_B

## Without its type: "Net", which it uses, does not exist yet when this script is read.
var _screen: Variant


func _groups() -> Dictionary[String, Callable]:
	return {"shop": _shop, "unlocked": _unlocked, "switches": _switches, "sliders": _sliders, "keys": _keys, "opening": _opening, "bar": _bar}


## A map with an Avatar in it, with the screen open.
func _begin() -> void:
	_clear()
	root.get_node(^"Net").started = true
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	_screen = _world.get_node(^"TestRig/HudLayer/BuyScreen")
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


## One of the sections of the settings, opened.
func _section(title: String) -> Variant:
	_screen.put_away()
	_screen.menu.open()
	_screen.menu.show_settings(true)
	_screen.menu.show_section(title)
	return _screen.menu._sections[title][0]


func _wear(build: AvatarBuild) -> void:
	build.kits = _player.build.kits.duplicate()
	_player.use_build(build)


func _buy(what: StringName) -> void:
	for shop: Node in _screen._shops:
		if shop.cards.has(what):
			shop.cards[what].pressed.emit()


func _offered() -> Array:
	return _screen._shops[_screen.step].cards.keys().filter(func(one: StringName) -> bool: return _screen._shops[_screen.step].cards[one].is_visible_in_tree())


func _shop() -> void:
	await _begin()
	var net := root.get_node(^"Net")
	net.earned_alone = 0
	_player.use_build(AvatarBuild.starting())
	_screen.close()
	_screen._offered = true
	await _frames(2)
	var build := _player.build
	_check("a new player has nothing that is for sale, and only the five usual passives", _on().is_empty() and AvatarBuild.passives().size() == 11
			and not build.switches[&"wall_run"] and not build.switches[&"wall_climb"] and not build.switches[&"wall_kick"]
			and AvatarBuild.passives().filter(func(one: StringName) -> bool: return build.switches[one])
			== [&"air_strafe", &"bunny_hop", &"auto_hop", &"power_slide", &"slide_jump"], _on())
	_check("first the two wall moves, and nothing else", _screen.visible and _offered() == [&"wall_run", &"wall_kick"] and not _screen._back.visible
			and not _screen._saves.visible, _offered())
	_buy(&"wall_run")
	var mobility := _player.abilities.mobility
	_check("wall run brings the climb", mobility.wall_run and mobility.wall_climb and not mobility.wall_kick, "")
	_buy(&"wall_kick")
	mobility = _player.abilities.mobility
	_check("never both wall moves", mobility.wall_kick and not mobility.wall_run and not mobility.wall_climb, "")
	await _press(KEY_ENTER)
	_check("then the four abilities", _offered() == [&"satchels", &"grapple", &"updraft", &"dash"] and _screen._next.text == "Play", _offered())
	_buy(&"dash")
	_check("the first is free and works at once", _on() == [&"dash"] and _player.abilities.mobility.dash and AbilityShop.left(_player.build, 0) == 0, _on())
	_buy(&"grapple")
	_check("at the start another click changes it", _on() == [&"grapple"] and _screen._note.text.is_empty(), _on())
	await _press(KEY_ENTER)
	_check("and then the game begins", not _screen.visible, _screen.visible)
	_screen.open()
	_check("later B goes straight to the abilities", _offered().size() == 4 and _screen._next.text == "Done", _offered())
	_buy(&"dash")
	_check("the second is not free", _on() == [&"grapple"] and _screen._note.text.contains("200 more"), _screen._note.text)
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


## Everything for free, and the saved builds.
func _unlocked() -> void:
	await _begin()
	var net := root.get_node(^"Net")
	AvatarBuild._test_settings.clear()
	var falcon := AvatarPresets.make("Falcon")
	falcon.switches[&"wall_run"] = true
	falcon.save_as("slot2")
	_wear(AvatarBuild.starting())
	_screen.open()
	_screen.load_slot(2)
	_check("saved builds do nothing in a normal game", _on().is_empty() and not _screen._saves.visible, _on())
	net.unlocked = true
	_screen.open()
	_buy(&"wall_run")
	_buy(&"wall_kick")
	_check("both wall moves", _player.abilities.mobility.wall_run and _player.abilities.mobility.wall_climb and _player.abilities.mobility.wall_kick, "")
	_screen.go_on()
	_check("all six abilities are there", _offered().size() == 6, _offered())
	for what: StringName in [&"blink", &"dash", &"satchels", &"grapple"]:
		_buy(what)
	_check("any four, each with a key", _on().size() == 4 and not _player.build.slots.has(&"") and _player.build.slots[3] == &"dash", _player.build.slots)
	_buy(&"updraft")
	_check("but not five", _on().size() == 4 and _screen._note.text.contains("four keys"), _screen._note.text)
	_buy(&"blink")
	_buy(&"updraft")
	_check("one can be changed for another", _on().size() == 4 and _player.abilities.mobility.updraft and not _player.abilities.mobility.blink, _player.build.slots)
	_screen.save_slot(1)
	_check("empty builds can't be picked", _screen._saves.visible and not _screen._load_buttons[0].disabled and _screen._load_buttons[2].disabled, "")
	_screen.load_slot(3)
	_check("an empty one does nothing", _on().size() == 4, _on())
	_screen.load_slot(2)
	_check("a saved build brings its abilities, wall moves and passives", _on() == [&"grapple", &"updraft"] and _player.build.switches[&"wall_run"]
			and _player.build.switches[&"fast_harpoon"] and _player.build.kits == _screen.build.kits, _player.build.slots)
	_screen.load_slot(1)
	_check("so does one saved here", _on().size() == 4 and _player.abilities.mobility.wall_kick, _on())
	_screen.load_slot(2)
	_screen.close()
	var next := AvatarBuild.load_saved()
	_check("the next game starts as always", next.picked().is_empty() and not next.switches[&"fast_harpoon"] and next.switches[&"air_strafe"], next.switches)
	var everything := AvatarBuild.new()
	everything.limit()
	_check("the host allows everything there", AbilityShop.fit(everything.copy(), net.earned()).is_same(everything), "")
	net.unlocked = false
	AvatarBuild._test_settings.clear()


func _switches() -> void:
	await _begin()
	AvatarBuild._test_settings.clear()
	_wear(AvatarBuild.starting())
	var page: Variant = _section("Dev tools")
	_check("the player is an Avatar", _player.is_avatar(), _player.abilities.mobility.display_name)
	_check("every passive is in the dev tools, and nothing else", page.toggles.keys() == AvatarBuild.passives(), page.toggles.keys())
	page.toggles[&"glide"].pressed.emit()
	_check("a switch works at once", _player.abilities.mobility.glide and page.toggles[&"glide"].on, "")
	_check("and in the next game", AvatarBuild.load_saved().switches[&"glide"], "")
	page.turn(&"bunny_hop")
	_check("auto hop needs bunny hop", page.toggles[&"auto_hop"].disabled, "")
	page.change(func(one: AvatarBuild) -> void: one.reset_passives())
	_check("reset", not _player.abilities.mobility.glide and _player.abilities.mobility.bunny_hop and not page.toggles[&"auto_hop"].disabled, "")
	_player.build.switches[&"hover"] = true
	page.refresh()
	page.turn(&"air_jump")
	var kept := AvatarBuild.load_saved()
	_check("only what was changed here is kept", kept.switches[&"air_jump"] and not kept.switches[&"hover"] and _player.build.switches[&"hover"], "")
	var old := AvatarBuild.new()
	old.set_number(AvatarBuild.SLIDERS[0], 2.0)
	old.save()
	AvatarBuild._test_settings.set_value("build", AvatarBuild.VERSION_KEY, 1)
	kept = AvatarBuild.load_saved()
	_check("who played before gets the new passives and keeps the numbers", not kept.switches[&"glide"] and not kept.switches[&"fast_harpoon"]
			and kept.switches[&"power_slide"] and kept.numbers[AvatarBuild.key_of(AvatarBuild.SLIDERS[0])] == 2.0, kept.switches)
	AvatarBuild._test_settings.clear()
	_screen.menu.close()


func _sliders() -> void:
	await _begin()
	AvatarBuild._test_settings.clear()
	_wear(AvatarBuild.starting())
	var page: Variant = _section("Dev tools")
	var line: Array = AvatarBuild.SLIDERS.filter(func(one: Array) -> bool: return one[1] == &"run_speed")[0]
	var row: Dictionary = page.rows[AvatarBuild.key_of(line)]
	var changes := [0]
	_player.build_changed.connect(func() -> void: changes[0] += 1)
	var slider := row.slider as HSlider
	for i: int in 20:
		slider.value = 8.5 + i * 0.25
	_check("dragging only shows the number", changes[0] == 0 and _player.motor.tuning.run_speed == 8.0 and row.number.text == "13.5", row.number.text)
	slider.drag_ended.emit(true)
	_check("letting go applies it", changes[0] == 1 and is_equal_approx(_player.motor.tuning.run_speed, slider.value), _player.motor.tuning.run_speed)
	_check("and keeps it", AvatarBuild.load_saved().numbers[AvatarBuild.key_of(line)] == slider.value, "")
	_check("one group at a time", page._groups.values().filter(func(one: Control) -> bool: return one.visible).size() == 1, page._shown)
	for each: Array in AvatarBuild.SLIDERS:
		var one: HSlider = page.rows[AvatarBuild.key_of(each)].slider
		if each != line and absf(one.value - float(each[7])) > 0.001:
			_check("%s can show its start value" % each[3], false, "%s, not %s" % [one.value, each[7]])
	AvatarBuild._test_settings.clear()
	_screen.menu.close()


func _keys() -> void:
	await _begin()
	var page: Variant = _section("Keybinds")
	_check("every key is on the page", page._buttons.size() == AvatarKeys.ALL.size(), page._buttons.size())
	page.wait_for_key(&"avatar_ability_1")
	await _press(KEY_J)
	await _press(KEY_J, false)
	_check("a new key", AvatarKeys.codes_of(&"avatar_ability_1") == [KEY_J] and page.visible, AvatarKeys.codes_of(&"avatar_ability_1"))
	var state: Label = _screen._shops[1].cards[&"dash"].get_meta(&"state")
	_screen._fill()
	_check("the card shows it", state.text == "J", state.text)
	page.wait_for_key(&"avatar_ability_1")
	await _press(KEY_F1)
	_check("a key of the game itself is refused, and it keeps asking", AvatarKeys.codes_of(&"avatar_ability_1") == [KEY_J] and page._waiting == &"avatar_ability_1", page._note.text)
	await _press(KEY_ESCAPE)
	_check("Esc only cancels", page._waiting == &"" and _screen.menu.is_open() and page.visible, page._note.text)
	page.wait_for_key(&"avatar_ability_1")
	await _press(-MOUSE_BUTTON_WHEEL_UP)
	_check("the wheel works, and whoever had it gets the old key", AvatarKeys.codes_of(&"avatar_ability_1") == [-MOUSE_BUTTON_WHEEL_UP]
			and AvatarKeys.codes_of(&"avatar_last_weapon") == [KEY_J] and page._note.text.contains("Previous weapon"), page._note.text)
	page.wait_for_key(&"avatar_speed_shot")
	await _press(KEY_C)
	_check("one of two keys is just taken away", AvatarKeys.codes_of(&"crouch") == [KEY_CTRL] and AvatarKeys.codes_of(&"avatar_speed_shot") == [KEY_C], AvatarKeys.codes_of(&"crouch"))
	page.wait_for_key(&"move_forward")
	await _press(KEY_UP)
	_check("walking keys can change", AvatarKeys.codes_of(&"move_forward") == [KEY_UP], AvatarKeys.codes_of(&"move_forward"))
	AvatarKeys.set_up()
	_check("changed keys are kept", AvatarKeys.codes_of(&"move_forward") == [KEY_UP] and AvatarKeys.codes_of(&"crouch") == [KEY_CTRL], "")
	_screen.menu.close()
	Input.action_release(&"move_forward")
	# What a key press gives the game. The mouse is never caught in tests.
	for case: Array in [[&"avatar_ability_2", InputCommand.Action.GRAPPLE], [&"avatar_speed_shot", InputCommand.Action.HEAL], [&"avatar_stab", InputCommand.Action.STAB]]:
		_check("%s does its thing" % case[0], _player.input.bindings[case[0]] == case[1], _player.input.bindings[case[0]])
	_section("Keybinds")
	page.wait_for_key(&"open_menu")
	await _press(KEY_N)
	_screen.menu.close()
	await _press(KEY_N)
	_check("the menu has its new key too", _screen.menu.is_open(), "")
	_screen.menu.close()
	page.reset_keys()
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
		_screen = _world.get_node(^"TestRig/HudLayer/BuyScreen")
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
	_wear(AvatarPresets.make("Falcon"))
	_check("only the chosen ones", names.call() == ["Grapple", "Updraft"], names.call())
	_wear(AvatarPresets.make("Junkrat"))
	_player.weapons._change_kit(WeaponHolder.Kit.SHOTGUN)
	await _frames(25)
	_check("nothing for the shotgun", names.call() == ["Satchel"] and _player.weapons.holds_shotgun(), names.call())
	_check("keys have short names", AbilityBar.key_name(&"avatar_next_weapon") == "Wheel down" and AbilityBar.key_name(&"avatar_swap") == "`", AbilityBar.key_name(&"avatar_swap"))
	_wear(AvatarPresets.make("All-rounder"))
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
