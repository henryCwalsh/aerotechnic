class_name AbilityBar
extends Control
## The abilities of the weapon in your hands and how far each has recharged,
## drawn like the health bar, with only the button to press above it. The
## settings tab can hide the buttons. Only reads the simulation.
## To add an ability, add a line in read() and an icon in ICONS.

## Icons as line strips in a square from -1 to 1. Down is positive.
const ICONS: Dictionary[String, Array] = {
	"Blink": [[Vector2(0.1, -0.7), Vector2(-0.6, 0), Vector2(0.1, 0.7)], [Vector2(0.7, -0.7), Vector2(0, 0), Vector2(0.7, 0.7)]],
	"Hover": [[Vector2(-0.6, 0), Vector2(0, -0.6), Vector2(0.6, 0)], [Vector2(-0.35, 0.3), Vector2(-0.35, 0.75)],
		[Vector2(0, 0.15), Vector2(0, 0.75)], [Vector2(0.35, 0.3), Vector2(0.35, 0.75)]],
	"Updraft": [[Vector2(-0.55, -0.2), Vector2(0, -0.75), Vector2(0.55, -0.2)], [Vector2(-0.55, 0.25), Vector2(0, -0.3), Vector2(0.55, 0.25)],
		[Vector2(-0.6, 0.75), Vector2(0.6, 0.75)]],
	"Dash": [[Vector2(0.1, -0.6), Vector2(0.7, 0), Vector2(0.1, 0.6)], [Vector2(-0.7, 0), Vector2(0.6, 0)],
		[Vector2(-0.5, -0.4), Vector2(-0.05, -0.4)], [Vector2(-0.5, 0.4), Vector2(-0.05, 0.4)]],
	"Grapple": [[Vector2(-0.7, 0.7), Vector2(0.6, -0.6)], [Vector2(0.0, -0.65), Vector2(0.65, -0.65), Vector2(0.65, 0.0)],
		[Vector2(-0.15, -0.3), Vector2(0.3, -0.3), Vector2(0.3, 0.15)]],
	"Stab": [[Vector2(-0.8, 0), Vector2(0.8, 0)], [Vector2(0.45, -0.3), Vector2(0.8, 0), Vector2(0.45, 0.3)], [Vector2(-0.4, -0.4), Vector2(-0.4, 0.4)]],
	"Backstab": [[Vector2(-0.8, 0), Vector2(0.8, 0)], [Vector2(0.45, -0.3), Vector2(0.8, 0), Vector2(0.45, 0.3)], [Vector2(-0.4, -0.4), Vector2(-0.4, 0.4)]],
	"Block": [[Vector2(0, -0.75), Vector2(0.6, -0.5), Vector2(0.55, 0.15), Vector2(0, 0.75), Vector2(-0.55, 0.15),
		Vector2(-0.6, -0.5), Vector2(0, -0.75)]],
	"Push shot": [[Vector2(-0.7, 0), Vector2(0.15, 0)], [Vector2(-0.35, -0.35), Vector2(-0.7, 0), Vector2(-0.35, 0.35)],
		[Vector2(0.35, -0.3), Vector2(0.7, -0.55)], [Vector2(0.4, 0), Vector2(0.8, 0)], [Vector2(0.35, 0.3), Vector2(0.7, 0.55)]],
	"Scope": [[Vector2(-0.6, 0), Vector2(-0.42, -0.42), Vector2(0, -0.6), Vector2(0.42, -0.42), Vector2(0.6, 0), Vector2(0.42, 0.42),
		Vector2(0, 0.6), Vector2(-0.42, 0.42), Vector2(-0.6, 0)], [Vector2(-0.85, 0), Vector2(-0.25, 0)], [Vector2(0.25, 0), Vector2(0.85, 0)],
		[Vector2(0, -0.85), Vector2(0, -0.25)], [Vector2(0, 0.25), Vector2(0, 0.85)]],
	"Aim": [[Vector2(-0.75, -0.55), Vector2(-0.75, 0.55), Vector2(0.75, 0.55), Vector2(0.75, -0.55), Vector2(0.3, -0.55), Vector2(0.3, 0.1),
		Vector2(-0.3, 0.1), Vector2(-0.3, -0.55), Vector2(-0.75, -0.55)], [Vector2(0, -0.45), Vector2(0, -0.2)]],
	"Satchel": [[Vector2(-0.7, -0.15), Vector2(0.7, -0.15), Vector2(0.7, 0.65), Vector2(-0.7, 0.65), Vector2(-0.7, -0.15)],
		[Vector2(-0.35, -0.15), Vector2(-0.35, -0.6), Vector2(0.35, -0.6), Vector2(0.35, -0.15)], [Vector2(-0.12, 0.25), Vector2(0.12, 0.25)]],
	"Speed shot": [[Vector2(-0.8, 0.8), Vector2(-0.4, 0.4)], [Vector2(-0.55, 0.25), Vector2(0.15, -0.45), Vector2(0.45, -0.15),
		Vector2(-0.25, 0.55), Vector2(-0.55, 0.25)], [Vector2(0.3, -0.3), Vector2(0.65, -0.65)], [Vector2(0.45, -0.85), Vector2(0.85, -0.45)]],
	"Pound": [[Vector2(0, -0.8), Vector2(0, 0.35)], [Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0.4, 0)],
		[Vector2(-0.8, 0.45), Vector2(-0.45, 0.75), Vector2(0.45, 0.75), Vector2(0.8, 0.45)]],
	"Air jump": [[Vector2(-0.45, -0.25), Vector2(0, -0.7), Vector2(0.45, -0.25)], [Vector2(0, -0.65), Vector2(0, 0.25)],
		[Vector2(-0.7, 0.6), Vector2(-0.25, 0.6)], [Vector2(0.25, 0.6), Vector2(0.7, 0.6)]],
	"Rifle": [[Vector2(-0.85, 0.25), Vector2(-0.8, -0.1), Vector2(0.9, -0.1)], [Vector2(-0.3, -0.05), Vector2(-0.42, 0.45)],
		[Vector2(0.05, 0.0), Vector2(0.15, 0.55)], [Vector2(-0.25, -0.38), Vector2(0.15, -0.38)]],
	"Katana": [[Vector2(-0.7, 0.7), Vector2(0.7, -0.7)], [Vector2(-0.55, 0.15), Vector2(-0.1, 0.6)]],
	"Sniper": [[Vector2(-0.85, 0.4), Vector2(-0.4, 0.1), Vector2(0.9, -0.15)], [Vector2(-0.3, 0.2), Vector2(-0.4, 0.55)],
		[Vector2(-0.35, -0.25), Vector2(0.2, -0.36)], [Vector2(0.1, 0.05), Vector2(0.12, 0.35)]],
	"Shotgun": [[Vector2(-0.8, 0.45), Vector2(-0.35, 0.0), Vector2(0.8, -0.2)], [Vector2(-0.25, 0.15), Vector2(-0.35, 0.5)],
		[Vector2(0.1, 0.1), Vector2(0.55, 0.0)]],
	"Pen": [[Vector2(-0.8, 0.65), Vector2(0.1, -0.05), Vector2(0.3, 0.2), Vector2(-0.6, 0.9), Vector2(-0.8, 0.65)], [Vector2(0.2, 0.07), Vector2(0.5, -0.17)],
		[Vector2(0.55, -0.45), Vector2(0.4, -0.65), Vector2(0.6, -0.85)], [Vector2(0.85, -0.4), Vector2(0.75, -0.6), Vector2(0.95, -0.8)]],
	"Butterfly": [[Vector2(-0.05, 0.1), Vector2(-0.75, 0.35)], [Vector2(-0.05, 0.1), Vector2(-0.3, 0.8)], [Vector2(-0.05, 0.1), Vector2(0.45, -0.35)],
		[Vector2(0.35, -0.5), Vector2(0.6, -0.2)], [Vector2(0.5, -0.4), Vector2(0.8, -0.7)]],
	"Sniper shotgun": [[Vector2(-0.8, 0.45), Vector2(-0.35, 0.0), Vector2(0.8, -0.2)], [Vector2(-0.25, 0.15), Vector2(-0.35, 0.5)],
		[Vector2(0.1, 0.1), Vector2(0.55, 0.0)], [Vector2(-0.4, -0.42), Vector2(0.25, -0.55)]],
}
## The tile for swapping to a weapon.
const WEAPON_NAMES: Dictionary[int, String] = {
	WeaponHolder.Kit.GUN: "Rifle", WeaponHolder.Kit.SWORD: "Katana", WeaponHolder.Kit.SNIPER: "Sniper",
	WeaponHolder.Kit.SHOTGUN: "Shotgun", WeaponHolder.Kit.SNIPER_SHOTGUN: "Sniper shotgun",
}
const BUTTON_NAMES: Dictionary[int, String] = {
	MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click", MOUSE_BUTTON_MIDDLE: "Middle click",
	MOUSE_BUTTON_WHEEL_UP: "Wheel up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel down",
	MOUSE_BUTTON_WHEEL_LEFT: "Wheel left", MOUSE_BUTTON_WHEEL_RIGHT: "Wheel right",
	MOUSE_BUTTON_XBUTTON1: "Side back", MOUSE_BUTTON_XBUTTON2: "Side front",
}
const KEY_NAMES: Dictionary[int, String] = {
	KEY_QUOTELEFT: "`", KEY_MINUS: "-", KEY_EQUAL: "=", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_SEMICOLON: ";",
	KEY_APOSTROPHE: "'", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_BACKSLASH: "\\",
}
const TILE: Vector2 = Vector2(62, 34)
## Above the bottom of the screen, clear of the health bar.
const LIFT: float = 66.0
const GAP: float = 13.0
const FRAME: float = 3.0
const ICON: float = 14.0
const LINE: float = 2.2
const FLASH_TIME: float = 0.3

@export var player: Player

## Seconds left of the flash each ability gives when it is ready again.
var _flashes: Dictionary[String, float] = {}
## What the grapple key would do right now: "" for the grapple.
var _stab: String = ""
var _was_ready: Dictionary[String, bool] = {}


class Status:
	extends RefCounted
	var name: String
	var action: StringName
	## 1 = fully recharged.
	var share: float
	var ready: bool
	## Being used right now.
	var active: bool
	## 0 for abilities that run on fuel or stamina.
	var seconds_left: float
	## How many are left, if there can be more than one.
	var count: String = ""
	## How many of them there can be, and how far the next one has recharged.
	var most: int = 0
	var next: float = 0.0
	## False for what is ready again with every landing. Lighting up and turning
	## red each time would flicker while bunny hopping.
	var flashes: bool = true

	func _init(ability: String, input_action: StringName, charge: float, is_ready: bool,
			is_active: bool, wait: float = 0.0) -> void:
		name = ability
		action = input_action
		share = clampf(charge, 0.0, 1.0)
		ready = is_ready
		active = is_active
		seconds_left = wait


## The abilities of the current class and weapon. Empty for the bow and the launcher.
func read() -> Array[Status]:
	var abilities := player.abilities
	var data := abilities.data
	var weapon := player.weapons.data
	var state := player.motor.data.state
	var list: Array[Status] = []
	var mobility := abilities.mobility
	if mobility.free_moves:
		return _read_free()
	var moves := mobility.moves
	if moves == MobilityClass.Moves.BY_WEAPON:
		match weapon.kit:
			WeaponHolder.Kit.GUN: moves = MobilityClass.Moves.GUN
			WeaponHolder.Kit.SWORD: moves = MobilityClass.Moves.SWORD
			WeaponHolder.Kit.SNIPER: moves = MobilityClass.Moves.SNIPER
	var with_sword := weapon.kit == WeaponHolder.Kit.SWORD
	if player.weapons.holds_shotgun():
		list.append(_push_shot())
	if moves == MobilityClass.Moves.GUN:
		if mobility.blink:
			list.append(_on_cooldown("Blink", &"dash", data.blink_cooldown_ticks, abilities.gun_tuning.blink_cooldown, false))
		if mobility.hover:
			list.append(_hover())
	elif moves == MobilityClass.Moves.SNIPER and mobility.updraft:
		var updraft := _on_cooldown("Updraft", &"dash", data.updraft_cooldown_ticks, abilities.updraft_tuning.updraft_cooldown, false)
		updraft.ready = updraft.ready and player.motor.data.grounded
		list.append(updraft)
	elif moves == MobilityClass.Moves.SWORD:
		list.append(_on_cooldown("Dash", &"dash", data.dash_cooldown_ticks, abilities.sword_tuning.dash_cooldown,
				state == MovementMotor.StateId.DASH))
	if with_sword and _shows_stab():
		list.append(_stabbing(&"grapple"))
	elif mobility.grapple and moves in [MobilityClass.Moves.SWORD, MobilityClass.Moves.SNIPER]:
		list.append(_grapple())
	if mobility.speed_shot and moves == MobilityClass.Moves.SWORD:
		list.append(_speed_shot())
	if with_sword:
		list.append(_block())
	if mobility.satchels:
		list.append(_satchel())
	if mobility.kits.size() > 1 and weapon.previous_kit != WeaponHolder.Kit.PEN:
		list.append(Status.new(WEAPON_NAMES[weapon.previous_kit], &"swap_kit_satchel", 1.0, weapon.swap_ticks == 0, false))
	return list


## Everything of the build that has to recharge, whatever is in hand.
func _read_free() -> Array[Status]:
	var abilities := player.abilities
	var data := abilities.data
	var mobility := abilities.mobility
	var with_sword := player.weapons.data.kit == WeaponHolder.Kit.SWORD
	var state := player.motor.data.state
	var list: Array[Status] = []
	if player.weapons.holds_shotgun():
		list.append(_push_shot())
	elif with_sword:
		list.append(_block())
	if mobility.dash:
		list.append(_on_cooldown("Dash", &"avatar_dash", data.dash_cooldown_ticks, abilities.sword_tuning.dash_cooldown,
				state == MovementMotor.StateId.DASH))
	if with_sword and _shows_stab():
		list.append(_stabbing(&"avatar_grapple"))
	elif mobility.grapple:
		list.append(_with_key(_grapple(), &"avatar_grapple"))
	if mobility.blink:
		list.append(_on_cooldown("Blink", &"avatar_blink", data.blink_cooldown_ticks, abilities.gun_tuning.blink_cooldown, false))
	if mobility.updraft:
		var updraft := _on_cooldown("Updraft", &"avatar_updraft", data.updraft_cooldown_ticks, abilities.updraft_tuning.updraft_cooldown, false)
		updraft.ready = updraft.ready and (player.motor.data.grounded or mobility.air_updraft)
		updraft.flashes = false
		list.append(updraft)
	if mobility.ground_pound:
		list.append(_on_cooldown("Pound", &"avatar_pound", data.pound_cooldown_ticks, abilities.avatar_tuning.pound_cooldown,
				state == MovementMotor.StateId.POUND))
	if mobility.satchels:
		list.append(_with_key(_satchel(), &"avatar_satchel"))
	if mobility.speed_shot:
		list.append(_with_key(_speed_shot(), &"avatar_speed_shot"))
	if mobility.air_jump:
		var most := abilities.avatar_tuning.air_jump_count
		var left := maxi(0, most - data.air_jumps_used)
		var jump := Status.new("Air jump", &"jump", 1.0 if left > 0 else 0.0, left > 0, false)
		jump.flashes = false
		if most > 1:
			jump.count = str(left)
			jump.most = most
		list.append(jump)
	if mobility.hover:
		list.append(_hover())
	if not mobility.kits.is_empty():
		list.append(_pen())
	if mobility.kits.size() > 1 and player.weapons.data.previous_kit != WeaponHolder.Kit.PEN:
		var weapon := player.weapons.data
		list.append(Status.new(WEAPON_NAMES[weapon.previous_kit], &"avatar_swap" if mobility.updraft else &"avatar_updraft",
				1.0, weapon.swap_ticks == 0, false))
	return list


static func _with_key(status: Status, action: StringName) -> Status:
	status.action = action
	return status


func _push_shot() -> Status:
	var weapon := player.weapons.data
	if weapon.push_used:
		var scoped := weapon.kit == WeaponHolder.Kit.SNIPER_SHOTGUN
		return Status.new("Scope" if scoped else "Aim", &"block", 1.0, weapon.reload_ticks == 0, weapon.aim > 0.0)
	var pump := maxi(1, roundi(Ticks.RATE / player.weapons.gun().tuning.shots_per_second))
	var loaded := weapon.ammo > 0 and weapon.reload_ticks == 0
	return Status.new("Push shot", &"block", 1.0 - float(weapon.fire_cooldown_ticks) / pump if loaded else 0.0,
			loaded and weapon.fire_cooldown_ticks == 0, false)


## Always there, with the key that takes it out or the click for a hit.
func _pen() -> Status:
	var data := player.weapons.data
	var held := data.kit == WeaponHolder.Kit.PEN
	return _on_cooldown("Butterfly" if player.build.butterfly else "Pen", &"fire" if held else &"avatar_weapon_3",
			data.pen_cooldown_ticks, player.weapons.pen.tuning.cooldown, data.pen_tick > 0)


func _hover() -> Status:
	var fuel := player.abilities.data.fuel
	return Status.new("Hover", &"jump", fuel / player.abilities.gun_tuning.fuel_time,
			fuel >= AbilityHolder.MIN_HOVER_FUEL, player.motor.data.state == MovementMotor.StateId.HOVER)


func _shows_stab() -> bool:
	return _stab != "" or _is_stabbing()


func _is_stabbing() -> bool:
	return player.weapons.data.stabbing and player.weapons.data.swing_tick > 0


func _stabbing(action: StringName) -> Status:
	return Status.new(_stab if _stab else "Stab", action, 1.0, true, _stab == "Backstab" or _is_stabbing())


func _block() -> Status:
	var stamina := player.stamina
	var blocking := player.weapons.data.blocking
	return Status.new("Block", &"block", stamina.current / stamina.maximum(),
			blocking or stamina.current >= player.weapons.sword.tuning.stamina_to_raise, blocking)


## Runs down while it works, then recharges.
func _speed_shot() -> Status:
	var data := player.abilities.data
	var tuning := player.abilities.sword_tuning
	if data.inject_ticks > 0 or data.speed_shot_ticks > 0:
		var total := maxi(1, Ticks.from_seconds(tuning.speed_shot_time))
		return Status.new("Speed shot", &"speed_shot", 1.0 if data.inject_ticks > 0 else float(data.speed_shot_ticks) / total, false, true)
	return _on_cooldown("Speed shot", &"speed_shot", data.speed_shot_cooldown_ticks, tuning.speed_shot_cooldown, false)


func _grapple() -> Status:
	var data := player.abilities.data
	return _on_cooldown("Grapple", &"grapple", data.grapple_cooldown_ticks,
			player.abilities.grapple_cooldown(), data.harpoon != AbilityData.Harpoon.STOWED)


func _satchel() -> Status:
	var data := player.abilities.data
	var tuning := player.abilities.blast_tuning
	var out := data.satchel_stage != Satchel.Stage.NONE
	var empty := data.satchel_charges == 0 and not out
	var wait := data.satchel_recharge_ticks if data.satchel_charges < tuning.satchel_charges else 0
	var status := Status.new("Satchel", &"swap_kit",
			1.0 - float(wait) / maxi(1, Ticks.from_seconds(tuning.satchel_recharge)) if empty else 1.0,
			not empty, out, wait * Ticks.DELTA if empty else 0.0)
	status.count = str(data.satchel_charges) if tuning.satchel_recharge > 0.0 else "∞"
	if tuning.satchel_recharge > 0.0:
		status.most = tuning.satchel_charges
		status.next = 1.0 - float(wait) / maxi(1, Ticks.from_seconds(tuning.satchel_recharge)) if wait > 0 else 0.0
	return status


func _on_cooldown(ability: String, action: StringName, ticks: int, cooldown: float, active: bool) -> Status:
	var total := maxi(1, Ticks.from_seconds(cooldown))
	return Status.new(ability, action, 1.0 - float(ticks) / total, ticks == 0, active, ticks * Ticks.DELTA)


## What the action is bound to, so it stays right if keys change.
static func key_name(action: StringName) -> String:
	if InputMap.has_action(action):
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey or event is InputEventMouseButton:
				return event_name(event)
	return "?"


static func event_name(event: InputEvent) -> String:
	var button := event as InputEventMouseButton
	if button:
		return BUTTON_NAMES.get(button.button_index, "Mouse %d" % button.button_index)
	var key := event as InputEventKey
	var code := key.physical_keycode if key.physical_keycode else key.keycode
	return KEY_NAMES.get(code, OS.get_keycode_string(code))


## Up close the grapple key stabs, and lights up when that would kill.
func _physics_process(_delta: float) -> void:
	_stab = ""
	var weapons := player.weapons
	if weapons.data == null or not player.is_node_ready() or player.abilities.data == null or not player.abilities.sword_ready():
		return
	var target := weapons.sword.stab_target(weapons, player.input.yaw, player.input.pitch)
	if target:
		_stab = "Backstab" if weapons.sword.is_behind(weapons, target) else "Stab"


func _process(delta: float) -> void:
	if player.weapons.data == null or player.motor == null:
		return
	for ability: String in _flashes:
		_flashes[ability] = maxf(0.0, _flashes[ability] - delta)
	for status: Status in read():
		if status.flashes and status.ready and not _was_ready.get(status.name, true):
			_flashes[status.name] = FLASH_TIME
		_was_ready[status.name] = status.ready
	queue_redraw()


func _draw() -> void:
	if player.weapons.data == null or player.motor == null:
		return
	var list := read()
	# The same size on screen at every resolution.
	draw_set_transform(Vector2(size.x * 0.5, size.y), 0.0, Vector2.ONE * size.y / 900.0)
	var left := -(list.size() * TILE.x + (list.size() - 1) * GAP) * 0.5
	for i: int in list.size():
		_draw_ability(list[i], Vector2(left + i * (TILE.x + GAP), -TILE.y - LIFT))


## Works like the health bar: white as far as it is charged, on black. All white
## means ready. The icon is dark where the white is behind it.
func _draw_ability(status: Status, corner: Vector2) -> void:
	var tile := Rect2(corner, TILE)
	var share := status.share
	if status.seconds_left > 0.0:
		# The simulation moves in steps. Frames in between keep it smooth.
		var total := status.seconds_left / maxf(1.0 - share, 0.001)
		share = minf(1.0, share + Engine.get_physics_interpolation_fraction() * Ticks.DELTA / total)
	var usable := status.ready or status.active
	var tired := not usable and status.seconds_left <= 0.0 and status.flashes
	var color := HealthBar.LOW if tired else HealthBar.FULL
	draw_colored_polygon(slanted(tile, 0.0, 1.0, FRAME), HealthBar.BACK)
	var charged := slanted(tile, 0.0, share)
	if share > 0.01:
		draw_colored_polygon(charged, Color(color, 1.0 if usable else 0.26))
	var middle := tile.get_center()
	for strip: Array in ICONS[status.name]:
		var points := PackedVector2Array()
		for point: Vector2 in strip:
			points.append(middle + point * ICON)
		if not usable or share <= 0.01:
			draw_polyline(points, Color(color, 0.6), LINE, true)
			continue
		for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(points, charged):
			draw_polyline(part, HealthBar.BACK, LINE, true)
		for part: PackedVector2Array in Geometry2D.clip_polyline_with_polygon(points, charged):
			draw_polyline(part, color, LINE, true)
	_outline(slanted(tile, 0.0, 1.0, FRAME), Color(color, 0.22), 1.2)
	if status.active:
		_outline(slanted(tile, 0.0, 1.0, FRAME + 3.0), Color.WHITE, 1.8)
	for i: int in status.most:
		_draw_charge(tile, i, status)
	var flash: float = _flashes.get(status.name, 0.0) / FLASH_TIME
	if flash > 0.0:
		_outline(slanted(tile, 0.0, 1.0, FRAME + 7.0 * (1.0 - flash)), Color(1, 1, 1, flash), 1.8)
	if GameSettings.is_on(GameSettings.ABILITY_KEYS):
		_key(status.action, Vector2(middle.x + _lean(TILE.y), corner.y - 11.0))


## A short piece below the tile for each one you can hold. The next to come back
## fills up.
func _draw_charge(tile: Rect2, index: int, status: Status) -> void:
	var held := int(status.count)
	var width := (tile.size.x - (status.most - 1) * 4.0) / status.most
	var slot := Rect2(tile.position.x + index * (width + 4.0) - _lean(TILE.y + 14.0), tile.end.y + 7.0, width, 3.5)
	draw_colored_polygon(slanted(slot, 0.0, 1.0, 1.5), HealthBar.BACK)
	var share := 1.0 if index < held else status.next if index == held else 0.0
	if share > 0.01:
		draw_colored_polygon(slanted(slot, 0.0, share), Color(1, 1, 1, 1.0 if index < held else 0.45))


## Half of how far something this high leans, at the angle of the health bar.
static func _lean(height: float) -> float:
	return height * HealthBar.SLANT / HealthBar.BAR.y * 0.5


## A slanted piece of a box between two shares, or a little around it.
static func slanted(box: Rect2, from: float, to: float, more: float = 0.0) -> PackedVector2Array:
	var top := box.position.y - more
	var bottom := box.end.y + more
	var left := box.position.x + box.size.x * from - more * 1.3
	var right := box.position.x + box.size.x * to + more * 1.3
	var lean := _lean(bottom - top)
	return PackedVector2Array([Vector2(left - lean, bottom), Vector2(right - lean, bottom),
			Vector2(right + lean, top), Vector2(left + lean, top)])


func _outline(corners: PackedVector2Array, color: Color, width: float) -> void:
	corners.append(corners[0])
	draw_polyline(corners, color, width, true)


## Centered on at.x, with at.y on the baseline. The usual mouse buttons are a
## small mouse with that button filled in.
func _key(action: StringName, at: Vector2) -> void:
	var text := key_name(action)
	var button := [BUTTON_NAMES[MOUSE_BUTTON_LEFT], BUTTON_NAMES[MOUSE_BUTTON_RIGHT]].find(text)
	if button >= 0:
		_mouse(at + Vector2(0.0, -4.5), button)
		return
	var font := get_theme_default_font()
	var start := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5, 0)
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.6))
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.9))


func _mouse(middle: Vector2, button: int) -> void:
	var shape := StyleBoxFlat.new()
	shape.set_corner_radius_all(5)
	shape.bg_color = Color(0, 0, 0, 0.6)
	draw_style_box(shape, Rect2(middle - Vector2(6.0, 8.0), Vector2(12.0, 16.0)))
	shape.bg_color = Color.TRANSPARENT
	shape.border_color = Color(1, 1, 1, 0.9)
	shape.set_border_width_all(1)
	draw_style_box(shape, Rect2(middle - Vector2(5.0, 7.0), Vector2(10.0, 14.0)))
	var filled := StyleBoxFlat.new()
	filled.bg_color = Color(1, 1, 1, 0.9)
	filled.corner_radius_top_left = 5 if button == 0 else 0
	filled.corner_radius_top_right = 5 if button == 1 else 0
	draw_style_box(filled, Rect2(middle + Vector2(-5.0 if button == 0 else 0.0, -7.0), Vector2(5.0, 7.0)))
