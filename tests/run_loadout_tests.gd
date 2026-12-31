extends GameTest
## Checks both shotguns, picking weapons, the damage numbers, the health bar,
## the settings tab and the health a kill gives.
## Groups: slug iron classes picks screen numbers health settings siphon tally visuals feed

const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const SWAP: int = InputCommand.Action.SWAP_KIT
const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE

const RIFLE: int = 0  # Places in Classes.ALL.
const KATANA: int = 1
const JUNKRAT: int = 2
const FALCON: int = 3


func _groups() -> Dictionary[String, Callable]:
	return {"slug": _slug, "iron": _iron, "classes": _classes, "picks": _picks, "screen": _screen, "numbers": _numbers, "health": _health, "settings": _settings, "siphon": _siphon, "tally": _tally, "visuals": _visuals, "feed": _feed}


## Plays a class with these weapons, the first of them up and the push shot used.
func _play(card: int, kits: Array[int] = []) -> void:
	var build := AvatarBuild.new()
	build.kits = kits
	_player.use_build(build)
	_step(NONE, Classes.LOADOUT_ACTIONS[Classes.ALL[card].loadout])
	_steps(25, NONE)


func _data() -> WeaponData:
	return _player.weapons.data


func _height(aim: float, distance: float) -> float:
	return atan2(aim - _player.motor.eye_position().y, distance)


func _slug() -> void:
	for case: Array in [[5.0, 1.0, 65.0], [40.0, 1.0, 65.0], [90.0, 1.0, 65.0], [5.0, 1.62, 100.0], [40.0, 1.62, 100.0]]:
		await _range(case[0])
		_play(JUNKRAT, [WeaponHolder.Kit.SNIPER_SHOTGUN, WeaponHolder.Kit.SNIPER])
		var volleys: Array = []
		_player.weapons.volley_fired.connect(func(shots: Array[ShotResult]) -> void: volleys.append(shots))
		_data().push_used = true
		_steps(12, NONE, AIM)
		_step(NONE, AIM | FIRE, 0.0, _height(case[1], case[0]))
		_check("scoped at %d m, aimed %.2f m high -> %d damage" % case, volleys.size() == 1 and volleys[0].size() == 1
				and absf(100.0 - _dummy().health.current - float(case[2])) < 0.001 and _data().ammo == 5, 100.0 - _dummy().health.current)
	_check("a head shot kills", not _dummy().health.is_alive(), _dummy().health.current)
	_steps(60, NONE)
	var pellets := [0]
	_player.weapons.volley_fired.connect(func(shots: Array[ShotResult]) -> void: pellets[0] = shots.size())
	_step(NONE, FIRE)
	_check("from the hip it is a shotgun", pellets[0] == 14, pellets[0])


func _iron() -> void:
	await _range(8.0)
	_play(RIFLE, [WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.GUN])
	var volleys: Array = []
	_player.weapons.volley_fired.connect(func(shots: Array[ShotResult]) -> void: volleys.append(shots))
	var pushes := [0]
	_player.weapons.push_fired.connect(func() -> void: pushes[0] += 1)
	_step(NONE, AIM, 0.0, 0.8)
	_steps(90, NONE)
	_check("the first right click is a push shot", pushes[0] == 1 and _data().aim == 0.0 and _data().ammo == 5, _data().ammo)
	var totals: Array[float] = []
	for aim: int in [0, AIM]:
		var total := 0.0
		for i: int in 6:
			_dummy().health.reset(100.0)
			_data().ammo = 6
			_steps(70 + i, NONE, aim)
			_step(NONE, FIRE | aim, 0.0, _height(1.0, 8.0))
			total += 100.0 - _dummy().health.current
		totals.append(total / 6.0)
	_check("aiming puts more pellets in the middle", totals[1] > totals[0] * 1.2, "%.0f from the hip, %.0f aimed" % totals)
	_check("still a shotgun when aiming", _data().aim == 1.0 and volleys[-1].size() == 14, volleys[-1].size())
	var view: PlayerView = _player.get_node(^"PlayerView")
	for i: int in 3:
		await process_frame
	_check("down the iron sight, not through a scope", view.aim > 0.9 and not view.in_scope(), view.aim)
	var model := _player.get_node(^"PlayerView/Camera3D/WeaponView/Shotgun/Model")
	_check("with the iron sight on it", model.get_node(^"Sight").visible and not model.get_node(^"Scope").visible, "")


## The moves of a class do not depend on the weapon that was picked.
func _classes() -> void:
	for pair: Array in [[0, 5], [6, 1], [4, 5]]:
		var kits: Array[int] = []
		kits.assign(pair)
		await _flat_world()
		_play(RIFLE, kits)
		var start := _player.global_position
		_step(NONE, DASH)
		_check("Rifle blinks with %s" % _player.weapons.kit_name(), start.distance_to(_player.global_position) > 5.0, _player.global_position)
		_play(KATANA, kits)
		_step(NONE, DASH)
		_check("Katana dashes with %s" % _player.weapons.kit_name(), _state("Dash"), _player.motor.state_name())
		_steps(120, NONE)
		_play(FALCON, kits)
		_step(NONE, DASH)
		_check("Falcon flies up with %s" % _player.weapons.kit_name(), _player.motor.data.velocity.y > 10.0, _player.motor.data.velocity.y)
		_steps(150, NONE)
		_play(JUNKRAT, kits)
		start = _player.global_position
		_step(NONE, DASH)
		_step(NONE, GRAPPLE)
		_check("Junkrat does none of it with %s" % _player.weapons.kit_name(), start.distance_to(_player.global_position) < 0.1
				and _player.abilities.data.harpoon == AbilityData.Harpoon.STOWED, _player.motor.state_name())
	await _range(1.6)
	_play(FALCON, [WeaponHolder.Kit.SWORD, WeaponHolder.Kit.GUN])
	_step(NONE, GRAPPLE)
	_steps(20, NONE)
	_check("anyone can stab with the katana", _dummy().health.current < 100.0 and _player.abilities.data.harpoon == AbilityData.Harpoon.STOWED, _dummy().health.current)
	_step(NONE, SWAP)
	_steps(25, NONE)
	_check("swap goes to the other weapon", _data().kit == WeaponHolder.Kit.GUN, _player.weapons.kit_name())
	_step(NONE, SWAP)
	_check("and back", _data().kit == WeaponHolder.Kit.SWORD, _player.weapons.kit_name())


func _picks() -> void:
	var build := AvatarBuild.new()
	for case: Array in [[[5, 6], [5, 6]], [[], []], [[5, 5], []], [[2, 0], []], [[0, 99], []], [[0], []]]:
		build.kits.assign(case[0])
		_check("sending %s gives %s" % case, AvatarBuild.from_wire(build.to_wire()).kits == case[1], AvatarBuild.from_wire(build.to_wire()).kits)
	for card: int in Classes.ALL.size():
		if Classes.ALL[card].loadout != Classes.AVATAR:
			_check("%s starts with two weapons" % Classes.ALL[card].name, Loadouts.is_valid(Loadouts.default_for(card)), Loadouts.default_for(card))
	await _flat_world()
	_play(JUNKRAT)
	_step(NONE, FIRE)
	_steps(5, NONE)
	var same := _player.build.copy()
	_player.use_build(same)
	_check("choosing the same again does not reload", _data().ammo == 5, _data().ammo)
	var old := ConfigFile.new()
	old.set_value("build", "second_shotgun", false)
	var loaded := AvatarBuild.load_from(old, "build")
	_check("builds from before keep their choice", not loaded.switches[&"shotgun"] and not loaded.switches[&"sniper_shotgun"], "")


func _press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	await process_frame


func _screen() -> void:
	_clear()
	root.get_node(^"Net").started = true
	AvatarBuild._test_settings.clear()
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	# No types: these need "Net", which does not exist yet when this is read.
	var cards: Node = _world.get_node(^"TestRig/HudLayer/ClassScreen")
	var screen: Node = _world.get_node(^"TestRig/HudLayer/LoadoutScreen")
	await process_frame
	cards.open()
	await _press(KEY_1)
	_check("choosing a class opens the loadout first", screen.visible and not cards.visible and Classes.chosen == -1, Classes.chosen)
	_check("one model at a time", screen._models.values().filter(func(one: Node3D) -> bool: return one.visible).size() == 1, "")
	var seen: Array[int] = []
	await _press(KEY_2)
	for i: int in 4:
		seen.append(screen.picks[1])
		await _press(KEY_RIGHT)
	_check("scrolling shows all but the other pick", seen.size() == 4 and not seen.has(WeaponHolder.Kit.GUN) and screen.picks[1] == seen[0], seen)
	screen._look = Vector2.ONE
	await process_frame
	_check("the model only tilts a little", absf(screen._pivot.rotation_degrees.y) <= 20.0 and absf(screen._pivot.rotation_degrees.x) <= 12.0, screen._pivot.rotation_degrees)
	await _press(KEY_ESCAPE)
	_check("Esc goes back to the classes", cards.visible and not screen.visible, "")
	cards.choose(RIFLE)
	screen._pick(WeaponHolder.Kit.SNIPER_SHOTGUN, 1)
	screen.choose_slot(1)
	screen._pick(WeaponHolder.Kit.SWORD, 1)
	await _press(KEY_ENTER)
	for i: int in 50:
		await physics_frame
	_check("then the game has the picked weapons", not screen.visible and Classes.chosen == RIFLE and _data().kit == WeaponHolder.Kit.SNIPER_SHOTGUN
			and _data().previous_kit == WeaponHolder.Kit.SWORD and _player.abilities.has_gun_moves(), _player.weapons.kit_name())
	_check("remembered for next time", Loadouts.saved_for(RIFLE) == [WeaponHolder.Kit.SNIPER_SHOTGUN, WeaponHolder.Kit.SWORD]
			and Loadouts.saved_for(FALCON) == Loadouts.default_for(FALCON), Loadouts.saved_for(RIFLE))
	cards.choose(4)
	_check("an Avatar skips it", not screen.visible and Classes.chosen == 4, Classes.chosen)
	Classes.chosen = -1
	AvatarBuild._test_settings.clear()


func _numbers() -> void:
	await _range(8.0)
	_play(RIFLE)
	HealthComponent.take_hits()
	_step(NONE, FIRE, 0.0, _height(1.0, 8.0))
	var hits: Array = HealthComponent.take_hits()
	_check("a body shot is one white number", hits.size() == 1 and hits[0][2] == 18 and not hits[0][3], hits)
	_steps(40, NONE)
	_step(NONE, FIRE, 0.0, _height(1.62, 8.0))
	hits = HealthComponent.take_hits()
	_check("a head shot is a gold one", hits.size() == 1 and hits[0][2] == 23 and hits[0][3], hits)
	_play(RIFLE, [WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.GUN])
	_dummy().health.reset(100.0)
	_step(NONE, FIRE, 0.0, _height(1.0, 8.0))
	hits = HealthComponent.take_hits()
	_check("all pellets add up to one number", hits.size() == 1 and absf(hits[0][2] - (100.0 - _dummy().health.current)) < 0.6, hits)
	_step(NONE, FIRE, 0.0, 1.2)
	_player.health.apply_damage(10.0)
	_check("nothing for a miss, or for being hurt", HealthComponent.take_hits().is_empty(), "")


func _health() -> void:
	_clear()
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	var bar: HealthBar = _world.get_node(^"TestRig/HudLayer/HealthBar")
	await process_frame
	_player.health.apply_damage(60.0)
	bar._process(0.03)
	var early := bar._shown
	for i: int in 60:
		bar._process(0.03)
	_check("drains smoothly", early > 0.5 and early < 1.0 and absf(bar._shown - 0.4) < 0.01, "%.2f, then %.2f" % [early, bar._shown])
	_check("white above 25", bar._redness < 0.01, bar._redness)
	_player.health.apply_damage(20.0)
	for i: int in 60:
		bar._process(0.03)
	_check("soft red below", bar._redness > 0.95, bar._redness)
	_player.respawn()
	for i: int in 60:
		bar._process(0.03)
	_check("full and white again", bar._shown > 0.99 and bar._redness < 0.05, bar._shown)


func _settings() -> void:
	_clear()
	GameSettings._config = null
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	var debug: CanvasLayer = _world.get_node(^"TestRig/DebugOverlay")
	# Without its type: "Net", which it uses, does not exist yet when this script is read.
	var menu: Variant = _world.get_node(^"TestRig/HudLayer/MultiplayerMenu")
	await process_frame
	await process_frame
	_check("debug menu starts off, ability keys on", not debug.visible and GameSettings.is_on(GameSettings.ABILITY_KEYS), debug.visible)
	menu.open()
	_check("the menu opens on playing", menu._alone.visible and not menu._settings.visible, menu._settings.visible)
	menu._tabs[1].pressed.emit()
	_check("the settings have their own tab", menu._settings.visible and not menu._alone.visible and not menu._together.visible, menu._settings.visible)
	var button: Button = menu._general.get_child(0)
	button.pressed.emit()
	await process_frame
	await process_frame
	_check("a click shows the debug menu", debug.visible and (button.get_child(0) as Label).text == "On", (button.get_child(0) as Label).text)
	button.pressed.emit()
	await process_frame
	await process_frame
	_check("and hides it", not debug.visible and (button.get_child(0) as Label).text == "Off", (button.get_child(0) as Label).text)
	var key := InputEventAction.new()
	key.action = &"toggle_debug"
	key.pressed = true
	debug._unhandled_input(key)
	await process_frame
	await process_frame
	_check("its key still works", debug.visible and GameSettings.is_on(GameSettings.DEBUG_MENU), debug.visible)
	GameSettings._config = null


func _siphon() -> void:
	for case: Array in [[20.0, 75.0], [74.0, 75.0], [75.0, 75.0], [90.0, 90.0], [100.0, 100.0]]:
		await _range(8.0)
		_play(RIFLE)
		_dummy().health.reset(100.0)
		_player.health.current = case[0]
		_step(NONE, FIRE, 0.0, _height(1.0, 8.0))
		var after_hit := _player.health.current
		_steps(40, NONE)
		_dummy().health.current = 1.0
		_step(NONE, FIRE, 0.0, _height(1.0, 8.0))
		_check("a kill at %d health leaves %d, a hit changes nothing" % case, after_hit == case[0]
				and not _dummy().health.is_alive() and _player.health.current == case[1], [after_hit, _player.health.current])
	_player.health.current = 20.0
	_player.health.apply_damage(1000.0)
	_check("dying gives nothing", _player.health.current == 0.0, _player.health.current)


func _tally() -> void:
	await _range(8.0)
	# Without its type: it uses "Net", which does not exist yet when this script is read.
	var numbers: Variant = load("res://ui/damage_numbers.gd").new()
	numbers.player = _player
	var shown := func() -> Array: return numbers._numbers.map(func(one: Variant) -> Array: return [one.amount, one.headshot])
	numbers.show_damage(18, false, Vector3.ZERO, 7)
	numbers._process(0.4)
	numbers.show_damage(23, true, Vector3.ONE, 7)
	numbers._process(0.4)
	numbers.show_damage(18, false, Vector3.ONE, 7)
	_check("quick hits add up", shown.call() == [[59, false]], shown.call())
	numbers.show_damage(18, false, Vector3.ONE, 8)
	_check("each enemy has a number", shown.call() == [[59, false], [18, false]], shown.call())
	numbers._process(0.55)
	numbers.show_damage(23, true, Vector3.ONE, 7)
	_check("a new one after half a second", shown.call() == [[59, false], [18, false], [23, true]], shown.call())
	numbers._process(0.5)
	_check("old ones go", shown.call() == [[23, true]], shown.call())
	numbers.free()


## Every style can be drawn, is kept, and goes back with one button.
func _visuals() -> void:
	_clear()
	GameSettings._config = null
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	# Without its type: "Net", which it uses, does not exist yet when this script is read.
	var menu: Variant = _world.get_node(^"TestRig/HudLayer/MultiplayerMenu")
	await process_frame
	menu.open()
	menu.show_settings(true)
	menu.show_section(true)
	_check("visuals have their own section", menu._visuals.visible and not menu._general.visible, menu._visuals.visible)
	var preview: Control = menu._visuals.preview
	for kit: int in WeaponHolder.Kit.values():
		preview.kit = kit
		for style: int in Crosshair.STYLES.size():
			GameSettings.choose_crosshair(kit, style)
			preview.queue_redraw()
			await process_frame
	_check("each weapon keeps its own crosshair", GameSettings.crosshair(WeaponHolder.Kit.GUN) == Crosshair.STYLES.size() - 1, "")
	GameSettings.choose_crosshair(WeaponHolder.Kit.SNIPER, 4)
	_check("changing one leaves the others", GameSettings.crosshair(WeaponHolder.Kit.GUN) == Crosshair.STYLES.size() - 1
			and GameSettings.crosshair(WeaponHolder.Kit.SNIPER) == 4, "")
	for setting: StringName in GameSettings.CHOICES:
		for pick: int in (GameSettings.CHOICES[setting][1] as Array).size():
			GameSettings.choose(setting, pick)
			preview._hit([0.0, 18, pick % 2 == 0])
			await process_frame
	for setting: StringName in GameSettings.SLIDERS:
		GameSettings.slide(setting, 1000.0)
		_check("%s stays in its range" % setting, GameSettings.value(setting) == GameSettings.SLIDERS[setting][2], GameSettings.value(setting))
	var view := _player.get_node(^"PlayerView") as PlayerView
	_check("the field of view follows", view.base_view() == 110.0, view.base_view())
	GameSettings.turn(GameSettings.IMPACTS, false)
	GameSettings._config.set_value("show", "hit_style", 99)
	_check("a strange saved value is ignored", GameSettings.choice(GameSettings.HIT_STYLE) == 0, GameSettings.choice(GameSettings.HIT_STYLE))
	GameSettings.reset_visuals()
	_check("all back to normal", GameSettings.crosshair(WeaponHolder.Kit.GUN) == 0 and GameSettings.is_on(GameSettings.IMPACTS)
			and is_equal_approx(GameSettings.value(GameSettings.DAMAGE_WINDOW), 0.5) and view.base_view() == view.tuning.field_of_view, view.base_view())
	# How long hits add up, and not at all.
	var numbers: Variant = load("res://ui/damage_numbers.gd").new()
	numbers.player = _player
	GameSettings.slide(GameSettings.DAMAGE_WINDOW, 2.0)
	numbers.show_damage(18, false, Vector3.ZERO, 7)
	numbers._process(1.9)
	numbers.show_damage(18, false, Vector3.ZERO, 7)
	_check("adds up for as long as picked", numbers._numbers.size() == 1 and numbers._numbers[0].amount == 36, numbers._numbers.size())
	GameSettings.turn(GameSettings.DAMAGE_ADDS, false)
	numbers.show_damage(18, false, Vector3.ZERO, 7)
	_check("or every hit alone", numbers._numbers.size() == 2, numbers._numbers.size())
	numbers.free()
	GameSettings._config = null


func _feed() -> void:
	await _range(8.0)
	HealthComponent.take_deaths()
	_play(RIFLE)
	_dummy().health.current = 1.0
	_step(NONE, FIRE, 0.0, _height(1.62, 8.0))
	var deaths := HealthComponent.take_deaths()
	_check("a death is noted once, with the head", deaths.size() == 1 and deaths[0][1] == _dummy().health and _dummy().health.killed_by_head, deaths.size())
	HealthComponent.acting = _player.health
	_dummy().health.reset(100.0)
	_dummy().health.apply_damage(200.0)
	_check("with the weapon in hand", _dummy().health.killed_with == &"gun" and not _dummy().health.killed_by_head, _dummy().health.killed_with)
	HealthComponent.cause = &"satchel"
	_dummy().health.reset(100.0)
	_dummy().health.apply_damage(200.0)
	HealthComponent.cause = &""
	_check("or what really did it", _dummy().health.killed_with == &"satchel", _dummy().health.killed_with)
	HealthComponent.acting = null
	_player.health.apply_damage(1000.0)
	_check("a fall has no weapon", _player.health.killed_with == &"", _player.health.killed_with)
	HealthComponent.take_deaths()
	var feed: Variant = load("res://ui/kill_feed.gd").new()
	for i: int in 7:
		feed.add("Ann", "Bo", ["gun", "nonsense"][i % 2], false, false)
	_check("shows the last five, and knows every icon", feed._rows.size() == 5 and feed._rows.all(func(row: Variant) -> bool:
		return feed.ICONS.has(row.icon) or feed.LINES.has(row.icon)), feed._rows.size())
	feed.free()
