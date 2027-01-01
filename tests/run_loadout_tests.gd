extends GameTest
## Checks the shotgun, picking weapons, the damage numbers, the health bar,
## the settings tab and the health a kill gives.
## Groups: iron classes picks screen numbers health low settings siphon tally visuals feed camera pen holes blood

const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const SWAP: int = InputCommand.Action.SWAP_KIT
const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE

const RIFLE: int = 4  # Places in Classes.LOADOUTS.
const KATANA: int = 5
const JUNKRAT: int = 1
const FALCON: int = 2


func _groups() -> Dictionary[String, Callable]:
	return {"iron": _iron, "classes": _classes, "picks": _picks, "screen": _screen, "numbers": _numbers, "health": _health, "low": _low, "settings": _settings, "siphon": _siphon, "tally": _tally, "visuals": _visuals, "feed": _feed, "camera": _camera, "pen": _pen, "holes": _holes, "blood": _blood, "recoil": _recoil}


## Plays a class with these weapons, the first of them up and the push shot used.
func _play(card: int, kits: Array[int] = []) -> void:
	var build := AvatarBuild.new()
	build.kits = kits
	_player.use_build(build)
	_step(NONE, Classes.LOADOUT_ACTIONS[card])
	_steps(25, NONE)


func _data() -> WeaponData:
	return _player.weapons.data


func _height(aim: float, distance: float) -> float:
	return atan2(aim - _player.motor.eye_position().y, distance)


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
			_dummy().health.reset(5.0)
			_data().ammo = 6
			_steps(70 + i, NONE, aim)
			_step(NONE, FIRE | aim, 0.0, _height(1.0, 8.0))
			total += 5.0 - _dummy().health.current
		totals.append(total / 6.0)
	_check("aiming puts more pellets in the middle", totals[1] > totals[0] * 1.2, "%.1f from the hip, %.1f aimed" % totals)
	_check("still a shotgun when aiming", _data().aim == 1.0 and volleys[-1].size() == 14, volleys[-1].size())
	var view: PlayerView = _player.get_node(^"PlayerView")
	for i: int in 3:
		await process_frame
	_check("down the iron sight, not through a scope", view.aim > 0.9 and not view.in_scope(), view.aim)
	var model := _player.get_node(^"PlayerView/Camera3D/WeaponView/Shotgun/Model")
	_check("with the iron sight on it", model.get_node(^"Sight").visible and not model.get_node(^"Scope").visible, "")


## The moves of a class do not depend on the weapon that was picked.
func _classes() -> void:
	for pair: Array in [[0, 5], [5, 1], [4, 5]]:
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
	_check("anyone can stab with the katana", _dummy().health.current < 5.0 and _player.abilities.data.harpoon == AbilityData.Harpoon.STOWED, _dummy().health.current)
	_step(NONE, SWAP)
	_steps(25, NONE)
	_check("swap goes to the other weapon", _data().kit == WeaponHolder.Kit.GUN, _player.weapons.kit_name())
	_step(NONE, SWAP)
	_check("and back", _data().kit == WeaponHolder.Kit.SWORD, _player.weapons.kit_name())


func _picks() -> void:
	var build := AvatarBuild.new()
	for case: Array in [[[5, 4], [5, 4]], [[5, 6], []], [[], []], [[5, 5], []], [[2, 0], []], [[0, 99], []], [[0], []]]:
		build.kits.assign(case[0])
		_check("sending %s gives %s" % case, AvatarBuild.from_wire(build.to_wire()).kits == case[1], AvatarBuild.from_wire(build.to_wire()).kits)
	for case: Array in [[[6, 1], [5, 1]], [[0, 6], [0, 5]], [[6, 5], [0, 5]], [[4, 1], [4, 1]]]:
		AvatarBuild._test_settings.set_value(Loadouts.SECTION, Loadouts.KEY, case[0])
		_check("saved %s is now %s" % case, Loadouts.saved() == case[1], Loadouts.saved())
	AvatarBuild._test_settings.clear()
	_check("the start weapons can be picked", Loadouts.is_valid(Loadouts.DEFAULT), Loadouts.DEFAULT)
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
	_check("builds from before keep their choice", not loaded.switches[&"shotgun"], "")


func _press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	await process_frame


func _with_weapons(build: AvatarBuild) -> AvatarBuild:
	build.kits = _player.build.kits.duplicate()
	return build


func _screen() -> void:
	_clear()
	root.get_node(^"Net").started = true
	AvatarBuild._test_settings.clear()
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	# No types: these need "Net", which does not exist yet when this is read.
	var screen: Node = _world.get_node(^"TestRig/HudLayer/LoadoutScreen")
	var abilities: Node = _world.get_node(^"TestRig/HudLayer/BuyScreen")
	var begun := [0]
	await process_frame
	screen.open_before(func() -> void: begun[0] += 1)
	_check("one model at a time", screen._models.values().filter(func(one: Node3D) -> bool: return one.visible).size() == 1, "")
	var seen: Array[int] = []
	await _press(KEY_2)
	var others := Loadouts.WEAPONS.size() - 1
	for i: int in others:
		seen.append(screen.picks[1])
		await _press(KEY_RIGHT)
	_check("scrolling shows all but the other pick", seen.size() == others and not seen.has(WeaponHolder.Kit.GUN) and screen.picks[1] == seen[0], seen)
	screen._look = Vector2.ONE
	await process_frame
	_check("the model only tilts a little", absf(screen._pivot.rotation_degrees.y) <= 20.0 and absf(screen._pivot.rotation_degrees.x) <= 12.0, screen._pivot.rotation_degrees)
	screen._pick(WeaponHolder.Kit.SWORD, 1)
	await _press(KEY_ESCAPE)
	_check("Esc changes nothing", not screen.visible and begun[0] == 0 and Loadouts.saved() == Loadouts.DEFAULT and not Classes.picked, Loadouts.saved())
	screen.open()
	screen._pick(WeaponHolder.Kit.SNIPER, 1)
	screen.choose_slot(1)
	screen._pick(WeaponHolder.Kit.SWORD, 1)
	await _press(KEY_ENTER)
	for i: int in 50:
		await physics_frame
	_check("then the game has the picked weapons, the pen and nothing else", not screen.visible and begun[0] == 1
			and _player.weapons.allowed_kits() == [WeaponHolder.Kit.SNIPER, WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN]
			and _data().kit == WeaponHolder.Kit.SNIPER and _data().previous_kit == WeaponHolder.Kit.SWORD and _player.is_avatar(), _player.weapons.allowed_kits())
	_check("the abilities open once", abilities.visible, "")
	_check("remembered for next time", Loadouts.saved() == [WeaponHolder.Kit.SNIPER, WeaponHolder.Kit.SWORD], Loadouts.saved())

	# From one screen to the other, with the keys.
	abilities.build = _with_weapons(AvatarPresets.make("Falcon"))
	abilities._apply()
	_check("abilities leave the weapons alone", _player.weapons.allowed_kits() == [WeaponHolder.Kit.SNIPER, WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN]
			and _player.abilities.mobility.updraft and not _player.abilities.mobility.dash, _player.weapons.allowed_kits())
	await _press(KEY_TAB)
	_check("Tab does nothing on the abilities screen", abilities.visible and not screen.visible and not _world.get_node(^"TestRig/HudLayer/Scoreboard").visible, "")
	await _press(KEY_L)
	_check("L goes to the weapons", screen.visible and not abilities.visible, "")
	screen._pick(WeaponHolder.Kit.GUN, 1)
	await _press(KEY_L)
	_check("and L again keeps the new pick", not screen.visible and _player.weapons.allowed_kits() == [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN]
			and _data().kit == WeaponHolder.Kit.GUN and _data().ammo == _player.weapons.gun().tuning.magazine_size and _player.abilities.mobility.updraft, _player.weapons.allowed_kits())
	await _press(KEY_L)
	await _press(KEY_B)
	_check("B goes to the abilities", abilities.visible and not screen.visible, "")
	abilities.close()
	var keys: Dictionary = _player.input.bindings
	_check("3 takes the pen", keys[&"avatar_weapon_3"] == InputCommand.Action.TAKE_PEN, "")
	_check("1 and 2 take the picked weapons", keys[&"avatar_weapon_1"] == InputCommand.Action.TAKE_GUN and keys[&"avatar_weapon_2"] == InputCommand.Action.TAKE_SWORD, "")
	abilities.open()
	abilities.build = _with_weapons(AvatarPresets.make("Rifle"))
	abilities._apply()
	abilities.close()
	keys = _player.input.bindings
	_check("the first slot's key does what is in it", keys[&"avatar_ability_1"] == InputCommand.Action.BLINK and not keys.has(&"avatar_ability_2"), keys)
	var bar: Node = _world.get_node(^"TestRig/HudLayer/AbilityBar")
	_check("weapons have no place on the abilities bar", bar.read().map(func(status: AbilityBar.Status) -> String: return status.name) == ["Blink"], bar.read().size())
	Classes.picked = false
	AvatarBuild._test_settings.clear()


func _numbers() -> void:
	await _range(8.0)
	_play(RIFLE)
	HealthComponent.take_hits()
	_step(NONE, FIRE, 0.0, _height(1.0, 8.0))
	var hits: Array = HealthComponent.take_hits()
	_check("a body shot is one white number", hits.size() == 1 and hits[0][2] == 1.0 and not hits[0][3], hits)
	_steps(40, NONE)
	_step(NONE, FIRE, 0.0, _height(1.62, 8.0))
	hits = HealthComponent.take_hits()
	_check("a head shot is a gold one", hits.size() == 1 and hits[0][2] == 2.0 and hits[0][3], hits)
	_play(RIFLE, [WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.GUN])
	_dummy().health.reset(5.0)
	_step(NONE, FIRE, 0.0, _height(1.0, 8.0))
	hits = HealthComponent.take_hits()
	_check("all pellets add up to one number", hits.size() == 1 and absf(hits[0][2] - (5.0 - _dummy().health.current)) < 0.01, hits)
	_step(NONE, FIRE, 0.0, 1.2)
	_player.health.apply_damage(0.5)
	_check("nothing for a miss, or for being hurt", HealthComponent.take_hits().is_empty(), "")


func _health() -> void:
	await _range(8.0)
	var body := _dummy().health
	var left := []
	for amount: float in [0.01, 0.6, 0.8]:
		body.apply_damage(amount)
		left.append(body.current)
	_check("every hit takes whole or half ticks", left == [4.5, 4.0, 3.0], left)
	# Pellets count together, and the one that ends it is marked.
	var pellets: Array[ShotResult] = []
	HealthComponent.start_volley()
	for i: int in 14:
		var pellet := ShotResult.new()
		pellet.victim = _dummy()
		pellet.damage = body.apply_damage(4.0 / 14.0)
		pellets.append(pellet)
	_check("pellets wait for each other", body.current == 3.0, body.current)
	HealthComponent.end_volley(pellets)
	_check("and then kill once", body.current == 0.0 and pellets[-1].killed and not pellets[0].killed, body.current)
	HealthComponent.take_deaths()
	HealthComponent.take_hits()
	_check("shown out of 100", [0.5, 1.0, 2.5, 5.0].map(DamageStyle.out_of_100) == [10, 20, 50, 100], "")
	var old := ConfigFile.new()
	old.set_value("build", "avatar/pound_damage", 40.0)
	_check("builds from before keep their ground pound", AvatarBuild.load_from(old, "build").numbers[&"avatar/pound_damage"] == 2.0, "")
	_clear()
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	var bar: HealthBar = _world.get_node(^"TestRig/HudLayer/HealthBar")
	await process_frame
	_player.health.apply_damage(3.0)
	bar._process(0.03)
	var early := bar._shown
	for i: int in 60:
		bar._process(0.03)
	_check("drains smoothly", early > 2.0 and early < 5.0 and absf(bar._shown - 2.0) < 0.01, "%.2f, then %.2f" % [early, bar._shown])
	_check("white with 2 ticks", bar._redness < 0.01, bar._redness)
	_player.health.apply_damage(1.0)
	for i: int in 60:
		bar._process(0.03)
	_check("soft red with 1", bar._redness > 0.95, bar._redness)
	_player.respawn()
	for i: int in 60:
		bar._process(0.03)
	_check("full and white again", bar._shown > 4.99 and bar._redness < 0.05, bar._shown)


## The red borders with little health left.
func _low() -> void:
	_clear()
	GameSettings._config = null
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	await process_frame
	var glow: LowHealth = _world.get_node(^"TestRig/HudLayer/LowHealth")
	glow.set_process(false)
	# Health, and how strong it gets. The strongest and weakest of a whole breath.
	var seen: Array[Vector2] = []
	for health: float in [5.0, 2.5, 2.0, 1.0, 0.5]:
		_player.health.follow(health)
		_glow_for(glow, 2.0)
		var range_seen := Vector2(INF, 0.0)
		for i: int in 120:
			glow._process(1.0 / 60.0)
			var now := glow.self_modulate.a if glow.visible else 0.0
			range_seen = Vector2(minf(range_seen.x, now), maxf(range_seen.y, now))
		seen.append(range_seen)
	_check("nothing with enough health", seen[0].y == 0.0 and seen[1].y == 0.0, seen)
	_check("steady with 2 ticks", seen[2].x > 0.1 and seen[2].y - seen[2].x < 0.01, seen[2])
	_check("stronger with less", seen[3].y > seen[2].y * 1.4 and seen[4].y > seen[3].y, seen)
	_check("breathes with 1, but never goes out", seen[3].x < seen[3].y * 0.9 and seen[3].x > seen[2].y, seen[3])
	_player.health.follow(5.0)
	_glow_for(glow, 0.05)
	_check("fades after healing", glow.visible and glow._strength < seen[4].y * 0.7, glow._strength)
	_glow_for(glow, 0.4)
	_check("and is gone soon", not glow.visible, glow._strength)
	_player.health.follow(1.0)
	glow._process(1.0 / 60.0)
	_check("comes in smoothly", glow.visible and glow.self_modulate.a < 0.1, glow.self_modulate.a)
	_glow_for(glow, 1.0)
	GameSettings.turn(GameSettings.LOW_HEALTH, false)
	_glow_for(glow, 0.5)
	_check("the setting turns it off", not glow.visible, glow._strength)
	GameSettings.turn(GameSettings.LOW_HEALTH, true)
	_glow_for(glow, 1.0)
	_check("and on again", glow.visible, glow._strength)
	HealthComponent.peace = true
	_glow_for(glow, 0.5)
	_check("nothing once the match is over", not glow.visible, glow._strength)
	HealthComponent.peace = false
	_glow_for(glow, 1.0)
	_player.health.follow(0.0)
	glow._process(1.0 / 60.0)
	_check("gone at once when dead", not glow.visible, glow._strength)
	_player.health.follow(0.5)
	_glow_for(glow, 1.0)
	_player.respawn()
	_glow_for(glow, 0.5)
	_check("and after a respawn", not glow.visible, glow._strength)
	GameSettings._config = null


func _glow_for(glow: LowHealth, seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		glow._process(1.0 / 60.0)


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
	_check("the menu opens as only the list", menu._page == &"" and menu._pages.values().all(func(page: Control) -> bool: return not page.visible), menu._page)
	menu._entries[&"settings"].pressed.emit()
	_check("the settings have their own page", menu._settings.visible and not menu._pages[&"host"].visible and menu._entries[&"settings"].on, menu._page)
	var toggles: Array = menu._sections["General"][0].find_children("*", "BaseButton", true, false).filter(func(one: Node) -> bool: return one is MenuStyle.Toggle)
	var counter: FpsCounter = _world.get_node(^"TestRig/HudLayer/FpsCounter")
	_check("the FPS counter starts off", not counter.visible, "")
	(toggles[1] as MenuStyle.Toggle).pressed.emit()
	for i: int in 60:
		await process_frame
	_check("a click shows it, and it counts", counter.visible and counter.shown > 0, counter.shown)
	(toggles[1] as MenuStyle.Toggle).pressed.emit()
	await process_frame
	await process_frame
	_check("and another hides it", not counter.visible, "")
	var toggle: MenuStyle.Toggle = toggles[2]
	toggle.pressed.emit()
	await process_frame
	await process_frame
	_check("a click shows the debug menu", debug.visible and toggle.on, toggle.on)
	toggle.pressed.emit()
	await process_frame
	await process_frame
	_check("and hides it", not debug.visible and not toggle.on, toggle.on)
	var key := InputEventAction.new()
	key.action = &"toggle_debug"
	key.pressed = true
	debug._unhandled_input(key)
	await process_frame
	await process_frame
	_check("its key still works", debug.visible and GameSettings.is_on(GameSettings.DEBUG_MENU), debug.visible)
	GameSettings._config = null


func _siphon() -> void:
	for case: Array in [[1.0, 4.0], [3.5, 4.0], [4.0, 4.0], [4.5, 4.5], [5.0, 5.0]]:
		await _range(8.0)
		_play(RIFLE)
		_dummy().health.reset(5.0)
		_player.health.current = case[0]
		_step(NONE, FIRE, 0.0, _height(1.0, 8.0))
		var after_hit := _player.health.current
		_steps(40, NONE)
		_dummy().health.current = 0.05
		_step(NONE, FIRE, 0.0, _height(1.0, 8.0))
		_check("a kill at %.1f ticks leaves %.1f, a hit changes nothing" % case, after_hit == case[0]
				and not _dummy().health.is_alive() and _player.health.current == case[1], [after_hit, _player.health.current])
	_player.health.current = 1.0
	_player.health.apply_damage(50.0)
	_check("dying gives nothing", _player.health.current == 0.0, _player.health.current)


func _tally() -> void:
	await _range(8.0)
	# Without its type: it uses "Net", which does not exist yet when this script is read.
	var numbers: Variant = load("res://ui/damage_numbers.gd").new()
	numbers.player = _player
	var shown := func() -> Array: return numbers._numbers.map(func(one: Variant) -> Array: return [one.amount, one.headshot])
	numbers.show_damage(0.5, false, Vector3.ZERO, 7)
	numbers._process(0.4)
	numbers.show_damage(1.0, true, Vector3.ONE, 7)
	numbers._process(0.4)
	numbers.show_damage(0.5, false, Vector3.ONE, 7)
	_check("quick hits add up", shown.call() == [[2.0, false]], shown.call())
	numbers.show_damage(0.5, false, Vector3.ONE, 8)
	_check("each enemy has a number", shown.call() == [[2.0, false], [0.5, false]], shown.call())
	numbers._process(0.55)
	numbers.show_damage(1.0, true, Vector3.ONE, 7)
	_check("a new one after half a second", shown.call() == [[2.0, false], [0.5, false], [1.0, true]], shown.call())
	numbers._process(0.5)
	_check("old ones go", shown.call() == [[1.0, true]], shown.call())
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
	menu.show_section("Visuals")
	_check("visuals have their own section", menu._sections["Visuals"][0].visible and not menu._sections["General"][0].visible, menu._sections.keys())
	var preview: Control = menu._sections["Visuals"][0].preview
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
			preview._hit([0.0, 1.0, pick % 2 == 0])
			await process_frame
	for setting: StringName in GameSettings.SLIDERS:
		GameSettings.slide(setting, 1000.0)
		_check("%s stays in its range" % setting, GameSettings.value(setting) == GameSettings.SLIDERS[setting][2], GameSettings.value(setting))
	var view := _player.get_node(^"PlayerView") as PlayerView
	_check("the field of view follows", view.base_view() == 110.0, view.base_view())
	GameSettings.turn(GameSettings.IMPACTS, false)
	GameSettings.choose(GameSettings.DAMAGE_STYLE, DamageStyle.Style.NONE)
	preview._hit([0.0, 1.0, false])
	await process_frame
	GameSettings._config.set_value("show", "hit_style", 99)
	_check("a strange saved value is ignored", GameSettings.choice(GameSettings.HIT_STYLE) == 0, GameSettings.choice(GameSettings.HIT_STYLE))
	GameSettings.reset_visuals()
	_check("all back to normal", GameSettings.crosshair(WeaponHolder.Kit.GUN) == 0 and GameSettings.is_on(GameSettings.IMPACTS)
			and GameSettings.choice(GameSettings.DAMAGE_STYLE) == DamageStyle.Style.CLASSIC
			and is_equal_approx(GameSettings.value(GameSettings.DAMAGE_WINDOW), 0.5) and view.base_view() == view.tuning.field_of_view, view.base_view())
	# How long hits add up, and not at all.
	var numbers: Variant = load("res://ui/damage_numbers.gd").new()
	numbers.player = _player
	GameSettings.slide(GameSettings.DAMAGE_WINDOW, 2.0)
	numbers.show_damage(0.5, false, Vector3.ZERO, 7)
	numbers._process(1.9)
	numbers.show_damage(0.5, false, Vector3.ZERO, 7)
	_check("adds up for as long as picked", numbers._numbers.size() == 1 and numbers._numbers[0].amount == 1.0, numbers._numbers.size())
	GameSettings.turn(GameSettings.DAMAGE_ADDS, false)
	numbers.show_damage(0.5, false, Vector3.ZERO, 7)
	_check("or every hit alone", numbers._numbers.size() == 2, numbers._numbers.size())
	numbers.free()
	GameSettings._config = null


func _feed() -> void:
	await _range(8.0)
	HealthComponent.take_deaths()
	_play(RIFLE)
	_dummy().health.current = 0.05
	_step(NONE, FIRE, 0.0, _height(1.62, 8.0))
	var deaths := HealthComponent.take_deaths()
	_check("a death is noted once, with the head", deaths.size() == 1 and deaths[0][1] == _dummy().health and _dummy().health.killed_by_head, deaths.size())
	HealthComponent.acting = _player.health
	_dummy().health.reset(5.0)
	_dummy().health.apply_damage(10.0)
	_check("with the weapon in hand", _dummy().health.killed_with == &"gun" and not _dummy().health.killed_by_head, _dummy().health.killed_with)
	HealthComponent.cause = &"satchel"
	_dummy().health.reset(5.0)
	_dummy().health.apply_damage(10.0)
	HealthComponent.cause = &""
	_check("or what really did it", _dummy().health.killed_with == &"satchel", _dummy().health.killed_with)
	HealthComponent.acting = null
	_player.health.apply_damage(50.0)
	_check("a fall has no weapon", _player.health.killed_with == &"", _player.health.killed_with)
	HealthComponent.take_deaths()
	var feed: Variant = load("res://ui/kill_feed.gd").new()
	for i: int in 7:
		feed.add("Ann", "Bo", ["gun", "nonsense"][i % 2], false, false)
	_check("shows the last five, and knows every icon", feed._rows.size() == 5 and feed._rows.all(func(row: Variant) -> bool:
		return feed.ICONS.has(row.icon) or feed.LINES.has(row.icon)), feed._rows.size())
	feed.free()


## The bullet camera alone on a map: every kill, every shot and off.
func _camera() -> void:
	_clear()
	root.get_node(^"Net").started = true
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	await process_frame
	await physics_frame
	var camera: Node = _world.get_node(^"TestRig/KillCamera")
	var target: TargetDummy = get_nodes_in_group(&"dummies").filter(func(one: Node) -> bool: return one is TargetDummy)[0]
	# Setting, health of the target, whether it is aimed at, and whether it plays.
	for case: Array in [[0, 0.25, true, false], [1, 5.0, true, false], [1, 0.25, true, true], [2, 5.0, true, true], [2, 0.25, true, true], [2, 5.0, false, true], [3, 5.0, true, false]]:
		GameSettings.choose(GameSettings.BULLET_CAMERA, case[0])
		target._respawn()
		target.health.current = case[1]
		_player.motor.teleport(target.global_position + Vector3(0, 0.02, 4))
		_player.input.yaw = 0.0
		_player.input.pitch = -0.1 if case[2] else 0.8
		_player.set_physics_process(false)
		_step(NONE, 0, 0.0, _player.input.pitch)
		_steps(40, NONE)
		_step(NONE, FIRE, 0.0, _player.input.pitch)
		for i: int in 6:
			await process_frame
		var title := "setting %d, health %.2f, %s" % [case[0], case[1], "aimed at" if case[2] else "past them"]
		_check("%s: %s" % [title, "plays" if case[3] else "nothing"], camera.is_playing() == case[3], [camera.is_playing(), target.health.current])
		if case[3] and case[1] < 1.0:
			await _ride(camera, title)
		var waited := 0
		while camera.is_playing() and waited < 2000:
			waited += 1
			await process_frame
		_check("%s: all goes on after" % title, waited < 2000 and target.process_mode == Node.PROCESS_MODE_INHERIT and target.visible == target.health.is_alive()
				and _player.process_mode == Node.PROCESS_MODE_INHERIT and not _player.input.is_still, waited)
		_player.set_physics_process(true)
	# The same spot with a shotgun, which has no camera at any setting.
	_player.set_physics_process(false)
	_play(FALCON, [WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.GUN])
	for setting: int in [1, 2]:
		GameSettings.choose(GameSettings.BULLET_CAMERA, setting)
		target._respawn()
		target.health.current = 0.5
		_player.motor.teleport(target.global_position + Vector3(0, 0.02, 4))
		_step(NONE, 0, 0.0, -0.1)
		_steps(60, NONE)
		_step(NONE, FIRE, 0.0, -0.1)
		for i: int in 6:
			await process_frame
		_check("setting %d: nothing for a shotgun" % setting, _data().kit == WeaponHolder.Kit.SHOTGUN and not target.health.is_alive() and not camera.is_playing(), [_data().kit, target.health.current])
	GameSettings.choose(GameSettings.BULLET_CAMERA, 0)


## What the bullet camera shows of a kill.
func _ride(camera: Node, title: String) -> void:
	_check("%s: the bullet is on its way at once" % title, camera._bullet.global_position.distance_to(camera._from + camera._aside) > 0.9 * minf(camera.OPENING_WAY, camera.OPENING_SHARE * camera._from.distance_to(camera._to)) * camera._time / camera._opening, camera._time)
	while camera._time < camera._opening * 0.7:
		await process_frame
	var figure: Node3D = camera._shooter
	var seen: Vector2 = camera._camera.unproject_position(figure.global_position + Vector3.UP * 1.3) / root.get_visible_rect().size
	_check("%s: whoever fired is in the picture" % title, figure.visible and not camera._camera.is_position_behind(figure.global_position) and Rect2(0, 0, 1, 1).has_point(seen), seen)
	_check("%s: without a sound of its own" % title, camera.find_children("*", "AudioStreamPlayer", true, false).is_empty(), "")
	var most := 0.0
	while not camera._landed and camera.is_playing():
		var view: Camera3D = camera._camera
		if camera._time > camera._opening + 0.35:
			most = maxf(most, rad_to_deg((-view.global_basis.z).angle_to(camera._bullet.global_position - view.global_position)))
		await process_frame
	_check("%s: the bullet stays in the middle" % title, most < 6.0, most)
	var ahead: Vector3 = -camera._camera.global_basis.z
	_check("%s: looks back when it hits" % title, ahead.dot(camera._way) < -0.3 or absf(camera._around) < 2.0, [ahead.dot(camera._way), camera._around])
	var fallen: FallenBody = camera._fallen
	var from := fallen.middle()
	while camera.is_playing():
		await process_frame
	var thrown: float = (fallen.middle() - from).dot(camera._way)
	_check("%s: the body is thrown back" % title, thrown > 1.0 and fallen.pace == 1.0, thrown)


## The third weapon: always there, faster on foot, hits only for show, and two looks.
func _pen() -> void:
	const TAKE: int = InputCommand.Action.TAKE_PEN
	await _range(4.0)
	_play(FALCON, [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SHOTGUN])
	var weapons := _player.weapons
	var tuning: PenTuning = weapons.pen.tuning
	_check("everyone carries it as the third weapon", weapons.allowed_kits() == [0, 5, WeaponHolder.Kit.PEN] and _data().kit == WeaponHolder.Kit.GUN, weapons.allowed_kits())
	_step(NONE, InputCommand.Action.LAST_KIT)
	_steps(25, NONE)
	_check("the wheel gets to it", _data().kit == WeaponHolder.Kit.PEN, weapons.kit_name())
	_player.health.current = 1.0
	_step(NONE, FIRE)
	_steps(10, NONE)
	_check("a click takes a hit", _data().pen_tick > 5, _data().pen_tick)
	_steps(tuning.hit_ticks(), NONE)
	_check("which gives nothing back and is over by itself", _player.health.current == 1.0 and _data().pen_tick == 0, [_player.health.current, _data().pen_tick])
	_step(NONE, FIRE)
	_steps(5, NONE)
	_check("and can be done again at once", _data().pen_tick > 0, _data().pen_tick)
	_steps(tuning.hit_ticks(), NONE)
	_steps(60, Vector2(0, -1))
	_check("20% faster on foot with it out", absf(_speed() - 9.6) < 0.05, "%.2f" % _speed())
	_step(NONE, SWAP)
	_steps(30, NONE)
	_steps(60, Vector2(0, -1))
	_check("not with a gun", absf(_speed() - 8.0) < 0.05 and _data().kit == WeaponHolder.Kit.GUN, "%.2f" % _speed())
	_player.motor.teleport(Vector3(0, 0.02, 0))
	_step(NONE, TAKE)
	_steps(25, NONE)
	_step(NONE, AIM)
	_steps(10, NONE)
	_check("a right click twirls it", _data().flip_tick > 5 and _data().pen_tick == 0, _data().flip_tick)
	_steps(Ticks.from_seconds(tuning.flip_time), NONE)
	_check("and it hurts nobody", _data().flip_tick == 0 and _dummy().health.current == 5.0, _dummy().health.current)

	# What is drawn.
	var view: Node3D = _player.get_node(^"PlayerView/Camera3D/WeaponView/Pen")
	# The core of Core Run takes its place in the hand.
	_player.health.current = 1.0
	_step(NONE, FIRE)
	_steps(5, NONE)
	weapons.take_core()
	_steps(tuning.breathes_out_at() + 5, NONE)
	for i: int in 30:
		await process_frame
	_check("the core puts it down before the hit is over", _data().pen_tick == 0 and _player.health.current == 1.0 and not view.visible
			and (_player.get_node(^"PlayerView/Camera3D/Arms/HeldCore") as Node3D).visible, [_data().pen_tick, _player.health.current, view.visible])
	weapons.lose_core()
	_steps(40, NONE)
	for i: int in 30:
		await process_frame
	_check("and it comes back after", view.visible and _data().kit == WeaponHolder.Kit.PEN, view.visible)
	_player.health.current = 5.0
	for butterfly: bool in [false, true]:
		var build := _player.build.copy()
		build.butterfly = butterfly
		_check("the look goes over the network", AvatarBuild.from_wire(build.to_wire()).butterfly == butterfly, "")
		_player.use_build(build)
		for i: int in 2:
			await process_frame
		_check("shows the %s" % ("butterfly knife" if butterfly else "pen"), view.visible and view.get_node(^"Model/Butterfly").visible == butterfly
				and view.get_node(^"Model/Plain").visible != butterfly and _data().kit == WeaponHolder.Kit.PEN, _data().kit)
		# However the body moves, the hand stays where it holds on.
		var arms: ArmView = _player.get_node(^"PlayerView/Camera3D/Arms")
		var rig: Node3D = arms.get_node(^"Model/RightRig/Skeleton3D")
		var model: Node3D = view.get_node(^"Model")
		var hold := (model.global_transform.affine_inverse() * rig.global_transform).origin
		var off := 0.0
		var bend := 0.0
		for i: int in 50:
			_step(Vector2(0, 1), 0 if i < 30 else InputCommand.Action.JUMP, i * 0.05)
			_player.input.yaw = i * 0.05
			await process_frame
			off = maxf(off, (model.global_transform.affine_inverse() * rig.global_transform).origin.distance_to(hold))
			bend = maxf(bend, rig.global_basis.z.angle_to(arms.right_elbow - rig.global_position))
		_check("the hand stays on it while running, turning and jumping", off < 0.001, off)
		_check("and the wrist is nearly straight", bend < deg_to_rad(30.0), rad_to_deg(bend))
	await _knife_trick(view, tuning)
	_step(NONE, FIRE)
	for i: int in tuning.breathes_out_at() + 40:
		_step(NONE)
		await process_frame
	_check("smoke comes out", view._since_hit < 5.0, view._since_hit)
	_step(NONE, InputCommand.Action.TAKE_GUN)
	for i: int in 2:
		await process_frame
	_check("then it is out of sight", not view.visible, "")
	GameSettings.choose(GameSettings.PEN_STYLE, GameSettings.PenStyle.PEN)


## The butterfly knife: its parts never jump or turn through each other, and the
## trick can be cut short.
func _knife_trick(view: PenView, tuning: PenTuning) -> void:
	for row: Array[Array] in [KnifeMotion.OPENING, KnifeMotion.TRICK]:
		var motion := KnifeMotion.new()
		var before := KnifeMotion.new()
		var steps := roundi(KnifeMotion.length(row) * 240.0)
		var turned := 0.0
		var moved := 0.0
		var apart := true
		for i: int in steps + 1:
			motion.follow(row, float(i) / steps)
			if i > 0:
				turned = maxf(turned, maxf(absf(motion.blade - before.blade), maxf(absf(motion.handle - before.handle), absf(motion.spin - before.spin))))
				moved = maxf(moved, motion.fist.distance_to(before.fist))
			var folded := motion.blade - motion.handle
			apart = apart and folded > -0.001 and folded < PI + 0.001 and motion.blade <= 0.0 and motion.blade > -PI - 0.001
			before = motion.copy()
		_check("the knife never jumps", turned < deg_to_rad(12.0) and moved < 0.01, [rad_to_deg(turned), moved])
		_check("its handles stop at the blade", apart, "")
		_check("it ends open in the fist", is_zero_approx(motion.blade) and is_zero_approx(motion.handle) and motion.fist.is_equal_approx(KnifeMotion.REST[0]), motion.fist)
	_check("the trick lasts as long as its moments", absf(KnifeMotion.length(KnifeMotion.TRICK) - tuning.knife_flip_time) < 0.001, tuning.knife_flip_time)
	for i: int in 60:
		_step(NONE)
		await process_frame
	_step(NONE, AIM)
	for i: int in Ticks.from_seconds(tuning.flip_time) + 20:
		_step(NONE)
		await process_frame
	_check("its trick is longer than the pen's", _data().flip_tick > 0, _data().flip_tick)
	_check("the knife turns over the open hand", view.lifted[HandFingers.Finger.MIDDLE] > 0.5, view.lifted)
	_step(NONE, FIRE)
	await process_frame
	_check("a hit cuts it short", _data().flip_tick == 0 and _data().pen_tick > 0, _data().flip_tick)
	for i: int in tuning.hit_ticks() + 20:
		_step(NONE)
		await process_frame
	_check("and it is open in the fist again", view._motion.blade == 0.0 and view.lifted[HandFingers.Finger.MIDDLE] == 0.0, view.lifted)


## The sliders reach the guns, alone and as the host hears about them.
func _recoil() -> void:
	_clear()
	GameSettings._config = null
	_world = (load("res://world/arena.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	var menu: Variant = _world.get_node(^"TestRig/HudLayer/MultiplayerMenu")
	await process_frame
	menu.open()
	menu.show_settings(true)
	# The volume sliders stand above them, the three for the snitch come after.
	var sliders: Array[Node] = menu._sections["General"][0].find_children("*", "HSlider", true, false).slice(-WeaponHolder.GUNS.size() - 3, -3)
	_check("a slider for each gun, at 100", sliders.size() == WeaponHolder.GUNS.size() and sliders.all(func(one: HSlider) -> bool: return one.value == 100.0), sliders.size())
	var plain := _kicks()
	_check("every gun kicks", plain.min() > 0.0, plain)
	for i: int in sliders.size():
		(sliders[i] as HSlider).value = [0.0, 50.0, 300.0][i] if i < 3 else 200.0
	for i: int in 3:
		await physics_frame
	var shares: PackedFloat32Array = [0.0, 0.5, 3.0, 2.0, 2.0, 2.0, 2.0]
	_check("the player follows the sliders", _player.build.recoil == shares, _player.build.recoil)
	_check("the host hears the same", AvatarBuild.from_wire(_player.build.to_wire()).recoil == shares, "")
	var kicks := _kicks()
	for i: int in kicks.size():
		_check("gun %d kicks %d%%" % [i, shares[i] * 100], absf(kicks[i] - plain[i] * shares[i]) < 0.01, "%.2f -> %.2f degrees" % [plain[i], kicks[i]])
	var wire := _player.build.to_wire()
	for i: int in 3:
		wire[-1 - i] = [NAN, -5.0, 1e30][i]
	for case: Array in [[0, 215.0, 100.0], [1, 250.0, 100.0], [2, 200.0, 100.0], [2, 0.0, 0.0], [1, 100.0, 40.0]]:
		GameSettings._config = ConfigFile.new()
		GameSettings._config.set_value(GameSettings.SECTION, GameSettings.OLD_RECOIL.keys()[case[0]], case[1])
		GameSettings._keep_recoil()
		_check("gun %d's old %d%% is now %d%%" % case, GameSettings.value(GameSettings.RECOIL[case[0]]) == case[2], GameSettings.value(GameSettings.RECOIL[case[0]]))
	_check("nonsense stays within the sliders", AvatarBuild.from_wire(wire).recoil == PackedFloat32Array([0.0, 0.5, 3.0, 2.0, 3.0, 0.0, 1.0]), AvatarBuild.from_wire(wire).recoil)
	GameSettings._config = null


## Degrees up after one shot from the hip, for each gun.
func _kicks() -> Array[float]:
	var up: Array[float] = []
	for kit: int in WeaponHolder.GUNS:
		_player.weapons.fill_guns()
		_player.weapons.data.kit = kit
		_player.weapons.data.aim = 0.0
		_player.weapons.gun()._fire(_player.weapons, InputCommand.new())
		up.append(rad_to_deg(_player.weapons.data.recoil.y))
	_player.weapons.fill_guns()
	return up


## Every gun leaves holes, also with the nose at the wall.
func _holes() -> void:
	for kit: int in WeaponHolder.GUNS.filter(func(one: int) -> bool: return one != WeaponHolder.Kit.RAILGUN):  # It has to charge first.
		for gap: float in [0.0, 0.5, 6.0]:
			await _new_world([_box(Vector3(0, -1, 0), Vector3(100, 1, 100)), _box(Vector3(0, 0, -1.5 - gap), Vector3(40, 20, 1))], Vector3(0, 0.02, 0))
			_play(RIFLE, [kit, WeaponHolder.Kit.GUN if kit != WeaponHolder.Kit.GUN else WeaponHolder.Kit.SNIPER])
			_steps(120, FORWARD if gap == 0.0 else NONE)
			for mark: Variant in BulletEffects._marks:
				if is_instance_valid(mark):
					mark.free()
			BulletEffects._marks.clear()
			_step(NONE, FIRE)
			_steps(5, NONE)
			_check("%s leaves a hole %.1f m from the wall" % [WeaponHolder.Kit.find_key(kit), gap], _data().kit == kit and not BulletEffects._marks.is_empty(),
					"%d holes, eye %.2f m away" % [BulletEffects._marks.size(), _player.motor.eye_position().z + 1.0 + gap])


## Blood lands behind whoever is hit, on the side the shot was going to.
func _blood() -> void:
	for side: float in [-1.0, 1.0]:
		await _new_world([_box(Vector3(0, -1, 0), Vector3(100, 1, 100)), _box(Vector3(0, 0, -9.5), Vector3(40, 20, 1))], Vector3(0, 0.02, 0))
		var target := (load("res://world/target_dummy.tscn") as PackedScene).instantiate() as Node3D
		target.position = Vector3(side * 4.0, 0.02, -7.0)
		_world.add_child(target)
		await physics_frame
		_play(RIFLE, [WeaponHolder.Kit.SNIPER, WeaponHolder.Kit.GUN])
		_steps(120, NONE)
		for on: bool in [false, true]:
			GameSettings.turn(GameSettings.BLOOD, on)
			BloodEffects._splats.clear()
			var middle := target.global_position + Vector3.UP * 1.2 - _player.motor.eye_position()
			var before: float = HealthComponent.of(target).current
			_data().ammo = 5
			_step(NONE, FIRE, atan2(-middle.x, -middle.z), atan2(middle.y, Vector2(middle.x, middle.z).length()))
			_steps(100, NONE)
			var splats := BloodEffects._splats
			if not on:
				_check("switched off there is none", splats.is_empty(), splats.size())
				HealthComponent.of(target).current = before
				continue
			var further := splats.filter(func(one: MeshInstance3D) -> bool: return one.global_position.z < target.global_position.z and one.global_position.x * side > 3.5)
			_check("blood lands behind, where the shot went", not splats.is_empty() and further.size() >= splats.size() - 1,
					splats.map(func(one: MeshInstance3D) -> Vector3: return one.global_position.snapped(Vector3.ONE * 0.1)))
	GameSettings._config = null
