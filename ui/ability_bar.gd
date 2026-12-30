class_name AbilityBar
extends Control
## The abilities of the weapon in your hands: icon, button and how far each has
## recharged. Only reads the simulation.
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
	"Satchel": [[Vector2(-0.7, -0.15), Vector2(0.7, -0.15), Vector2(0.7, 0.65), Vector2(-0.7, 0.65), Vector2(-0.7, -0.15)],
		[Vector2(-0.35, -0.15), Vector2(-0.35, -0.6), Vector2(0.35, -0.6), Vector2(0.35, -0.15)], [Vector2(-0.12, 0.25), Vector2(0.12, 0.25)]],
	"Speed shot": [[Vector2(-0.8, 0.8), Vector2(-0.4, 0.4)], [Vector2(-0.55, 0.25), Vector2(0.15, -0.45), Vector2(0.45, -0.15),
		Vector2(-0.25, 0.55), Vector2(-0.55, 0.25)], [Vector2(0.3, -0.3), Vector2(0.65, -0.65)], [Vector2(0.45, -0.85), Vector2(0.85, -0.45)]],
	"Sword": [[Vector2(-0.7, 0.7), Vector2(0.7, -0.7)], [Vector2(-0.55, 0.15), Vector2(-0.1, 0.6)]],
	"Sniper": [[Vector2(-0.85, 0.4), Vector2(-0.4, 0.1), Vector2(0.9, -0.15)], [Vector2(-0.3, 0.2), Vector2(-0.4, 0.55)],
		[Vector2(-0.35, -0.25), Vector2(0.2, -0.36)], [Vector2(0.1, 0.05), Vector2(0.12, 0.35)]],
	"Shotgun": [[Vector2(-0.8, 0.45), Vector2(-0.35, 0.0), Vector2(0.8, -0.2)], [Vector2(-0.25, 0.15), Vector2(-0.35, 0.5)],
		[Vector2(0.1, 0.1), Vector2(0.55, 0.0)]],
}
const TILE: float = 58.0
const GAP: float = 26.0
const FLASH_TIME: float = 0.3
## Only waits longer than this show a number. For shorter ones the fill is enough.
const NUMBER_FROM: float = 3.0
const READY: Color = Color(1, 1, 1)
const CHARGING: Color = Color(0.6, 0.88, 1.0)
const ACTIVE: Color = Color(1.0, 0.92, 0.2)
const EMPTY: Color = Color(0.95, 0.4, 0.3)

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
	## Shown in the corner if there can be more than one.
	var count: String = ""
	## How many of them there can be, and how far the next one has recharged.
	var most: int = 0
	var next: float = 0.0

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
	if weapon.kit == WeaponHolder.Kit.GUN and mobility.shotgun:
		var tuning := player.weapons.rifle.tuning
		var pump := maxi(1, roundi(Ticks.RATE / tuning.shots_per_second))
		var loaded := weapon.ammo > 0 and weapon.reload_ticks == 0
		list.append(Status.new("Push shot", &"block", 1.0 - float(weapon.fire_cooldown_ticks) / pump if loaded else 0.0,
				loaded and weapon.fire_cooldown_ticks == 0, false))
		if weapon.push_used:
			var scope := Status.new("Scope", &"block", 1.0, weapon.reload_ticks == 0, weapon.aim > 0.0)
			list[-1] = scope
	elif weapon.kit == WeaponHolder.Kit.GUN:
		list.append(_on_cooldown("Blink", &"dash", data.blink_cooldown_ticks, abilities.gun_tuning.blink_cooldown, false))
		list.append(Status.new("Hover", &"jump", data.fuel / abilities.gun_tuning.fuel_time,
				data.fuel >= AbilityHolder.MIN_HOVER_FUEL, state == MovementMotor.StateId.HOVER))
	elif weapon.kit == WeaponHolder.Kit.SNIPER:
		if mobility.updraft:
			var updraft := _on_cooldown("Updraft", &"dash", data.updraft_cooldown_ticks, abilities.updraft_tuning.updraft_cooldown, false)
			updraft.ready = updraft.ready and player.motor.data.grounded
			list.append(updraft)
		if mobility.grapple:
			list.append(_grapple())
	elif weapon.kit == WeaponHolder.Kit.SWORD:
		list.append(_on_cooldown("Dash", &"dash", data.dash_cooldown_ticks, abilities.sword_tuning.dash_cooldown,
				state == MovementMotor.StateId.DASH))
		if _stab or weapon.stabbing and weapon.swing_tick > 0:
			list.append(Status.new(_stab if _stab else "Stab", &"grapple", 1.0, true, _stab == "Backstab" or weapon.swing_tick > 0 and weapon.stabbing))
		elif mobility.grapple:
			list.append(_grapple())
		if mobility.speed_shot:
			list.append(_speed_shot())
		var stamina := player.stamina
		list.append(Status.new("Block", &"block", stamina.current / stamina.maximum(),
				weapon.blocking or stamina.current >= player.weapons.sword.tuning.stamina_to_raise, weapon.blocking))
	if mobility.satchels:
		list.append(_satchel())
		list.append(Status.new(("Sniper" if mobility.sniper else "Sword") if weapon.kit == WeaponHolder.Kit.GUN else "Shotgun", &"swap_kit_satchel",
				1.0, weapon.swap_ticks == 0, false))
	return list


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
	for event: InputEvent in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode else key.keycode)
		var button := event as InputEventMouseButton
		if button:
			match button.button_index:
				MOUSE_BUTTON_LEFT: return "Left click"
				MOUSE_BUTTON_RIGHT: return "Right click"
			return "Mouse %d" % button.button_index
	return "?"


## Up close the grapple key stabs, and lights up when that would kill.
func _physics_process(_delta: float) -> void:
	_stab = ""
	var weapons := player.weapons
	if weapons.data == null or not player.is_node_ready() or player.abilities.data == null or not player.abilities.has_sword_moves():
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
		if status.ready and not _was_ready.get(status.name, true):
			_flashes[status.name] = FLASH_TIME
		_was_ready[status.name] = status.ready
	queue_redraw()


func _draw() -> void:
	if player.weapons.data == null or player.motor == null:
		return
	var list := read()
	# The same size on screen at every resolution.
	var zoom := size.y / 900.0
	draw_set_transform(Vector2(size.x * 0.5, size.y), 0.0, Vector2.ONE * zoom)
	var left := -(list.size() * TILE + (list.size() - 1) * GAP) * 0.5
	for i: int in list.size():
		_draw_ability(list[i], Vector2(left + i * (TILE + GAP), -TILE - 62.0))


func _draw_ability(status: Status, corner: Vector2) -> void:
	var tile := Rect2(corner, Vector2.ONE * TILE)
	var color := READY
	if status.active:
		color = ACTIVE
	elif not status.ready:
		color = CHARGING if status.seconds_left > 0.0 else EMPTY
	var full := status.share >= 1.0
	var share := status.share
	var total := 0.0
	if status.seconds_left > 0.0:
		# The simulation moves in steps. Frames in between keep it smooth.
		total = status.seconds_left / maxf(1.0 - share, 0.001)
		share = minf(1.0, share + Engine.get_physics_interpolation_fraction() * Ticks.DELTA / total)
	draw_style_box(_box(Color(0.06, 0.07, 0.09, 0.68), Color(color, 0.95 if status.ready else 0.45)), tile)
	if not full:
		# Rises from the bottom as it recharges, or falls as it is used up.
		var fill := tile.grow(-3.0)
		var height := fill.size.y * share
		fill.position.y += fill.size.y - height
		fill.size.y = height
		draw_rect(fill, Color(color, 0.3))
	var middle := tile.get_center()
	var icon_color := Color(color, 1.0 if status.ready else 0.35)
	for strip: Array in ICONS[status.name]:
		var points := PackedVector2Array()
		for point: Vector2 in strip:
			points.append(middle + point * TILE * 0.27)
		draw_polyline(points, icon_color, 3.0, true)
	if status.count:
		_text(status.count, Vector2(tile.end.x - 9.0, tile.position.y + 18.0), 16, Color.WHITE)
	for i: int in status.most:
		_draw_charge(tile, i, status)
	if total > NUMBER_FROM:
		_text(str(ceili(status.seconds_left)), middle + Vector2(0, 9), 25, Color.WHITE)
	var flash: float = _flashes.get(status.name, 0.0) / FLASH_TIME
	if flash > 0.0:
		draw_style_box(_box(Color(1, 1, 1, 0.5 * flash * flash), Color(1, 1, 1, flash)), tile.grow(4.0 * (1.0 - flash)))

	_text(status.name, Vector2(middle.x, corner.y - 8.0), 14, Color(1, 1, 1, 0.9))
	var key := key_name(status.action)
	var width := maxf(26.0, get_theme_default_font().get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14.0)
	var cap := Rect2(middle.x - width * 0.5, tile.end.y + 8.0, width, 24.0)
	draw_style_box(_box(Color(0.92, 0.93, 0.95, 0.92), Color(0.5, 0.52, 0.56)), cap)
	_text(key, cap.get_center() + Vector2(0, 5), 14, Color(0.08, 0.09, 0.1), false)


## A short bar for each one you can hold. The next to come back fills up.
func _draw_charge(tile: Rect2, index: int, status: Status) -> void:
	var held := int(status.count)
	var width := (tile.size.x - 12.0 - (status.most - 1) * 3.0) / status.most
	var slot := Rect2(tile.position.x + 6.0 + index * (width + 3.0), tile.end.y - 10.0, width, 4.0)
	draw_rect(slot, Color(1, 1, 1, 0.22))
	slot.size.x *= 1.0 if index < held else status.next if index == held else 0.0
	draw_rect(slot, Color.WHITE if index < held else CHARGING)


## Centered on at.x, with at.y on the baseline.
func _text(text: String, at: Vector2, font_size: int, color: Color, outlined: bool = true) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var start := at - Vector2(width * 0.5, 0)
	if outlined:
		draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0, 0, 0, 0.75))
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(7)
	return box
