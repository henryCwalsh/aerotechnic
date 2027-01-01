class_name GameSettings
extends RefCounted
## What the settings tab of the menu changes. Kept for next time on this
## computer. To add one, add it to SWITCHES, CHOICES or SLIDERS, show it in
## GeneralPage, VisualsPage or MinimapPage, and ask is_on(), choice() or value() where
## it matters.

const FILE: String = "user://settings.cfg"
const SECTION: String = "show"
const DEBUG_MENU: StringName = &"debug_menu"
const SHOW_FPS: StringName = &"show_fps"
const ABILITY_KEYS: StringName = &"ability_keys"
## The switch there was before the style could be None. See _loaded().
const OLD_DAMAGE_NUMBERS: StringName = &"damage_numbers"
const DAMAGE_STYLE: StringName = &"damage_style"
const DAMAGE_SIZE: StringName = &"damage_size"
const DAMAGE_ADDS: StringName = &"damage_adds"
const DAMAGE_WINDOW: StringName = &"damage_window"
const HIT_STYLE: StringName = &"hit_style"
const HIT_SIZE: StringName = &"hit_size"
const CROSSHAIR_COLOR: StringName = &"crosshair_color"
const CROSSHAIR_SIZE: StringName = &"crosshair_size"
const CROSSHAIR_SPREADS: StringName = &"crosshair_spreads"
const FIELD_OF_VIEW: StringName = &"field_of_view"
const SPEED_LINES: StringName = &"speed_lines"
const SPEED_VIEW: StringName = &"speed_view"
const IMPACTS: StringName = &"impacts"
const BLOOD: StringName = &"blood"
const BULLET_TRAILS: StringName = &"bullet_trails"
const HURT_FLASH: StringName = &"hurt_flash"
const LOW_HEALTH: StringName = &"low_health"
const KILL_FEED: StringName = &"kill_feed"
const BULLET_CAMERA: StringName = &"bullet_camera"
## Where the snitch of Core Run flies. Only for whoever turns it on.
const SNITCH_PATH: StringName = &"snitch_path"
const PEN_STYLE: StringName = &"pen_style"
const QUALITY: StringName = &"quality"
const CAMERA_SHAKE: StringName = &"camera_shake"
const HEAD_BOB: StringName = &"head_bob"
const VOLUME: StringName = &"volume"
const EFFECTS_VOLUME: StringName = &"effects_volume"
const AMBIENCE_VOLUME: StringName = &"ambience_volume"
const MUSIC_VOLUME: StringName = &"music_volume"
## Help with passing in Core Run. The host's count for everyone, see CoreRun.
const AUTO_CATCH: StringName = &"auto_catch"
const CATCH_REACH: StringName = &"catch_reach"
const PASS_LOCK: StringName = &"pass_lock"
const LOCK_ANGLE: StringName = &"lock_angle"
const PASS_CURVE: StringName = &"pass_curve"
const GRAPPLE_SNITCH: StringName = &"grapple_snitch"
const MINIMAP: StringName = &"minimap"
const MINIMAP_SIZE: StringName = &"minimap_size"
const MINIMAP_ZOOM: StringName = &"minimap_zoom"
const MINIMAP_ICONS: StringName = &"minimap_icons"
const MINIMAP_OPACITY: StringName = &"minimap_opacity"
const MINIMAP_CORNER: StringName = &"minimap_corner"
const MINIMAP_SHAPE: StringName = &"minimap_shape"
const MINIMAP_TURNING: StringName = &"minimap_turning"
const MINIMAP_FAST: StringName = &"minimap_fast"
const MINIMAP_NAMES: StringName = &"minimap_names"
## In the order of WeaponHolder.GUNS.
const RECOIL: Array[StringName] = [&"rifle_recoil", &"sniper_recoil", &"shotgun_recoil",
	&"deagle_recoil", &"railgun_recoil", &"uzis_recoil", &"golden_recoil"]
## The sliders from when 100% was this many times weaker. See _loaded().
## In the order of RECOIL, for the first ones.
const OLD_RECOIL: Dictionary[StringName, float] = {&"recoil_rifle": 2.15, &"recoil_sniper": 2.5, &"recoil_shotgun": 2.0}
const MOST_RECOIL: float = 300.0

## Title, what it does and whether it starts turned on.
const SWITCHES: Dictionary[StringName, Array] = {
	DEBUG_MENU: ["Debug menu", "Live numbers in the corner, for testing.", false],
	SHOW_FPS: ["Show FPS", "Frames per second in the top left corner.", false],
	ABILITY_KEYS: ["Ability keys", "Shows the button above each ability.", true],
	DAMAGE_ADDS: ["Add up hits", "Quick hits on one enemy share a number.", true],
	CROSSHAIR_SPREADS: ["Moves with spread", "Opens up as far as your bullets can stray.", true],
	KILL_FEED: ["Kill feed", "Who killed whom, and with what.", true],
	IMPACTS: ["Impact effects", "Sparks, dust and marks where bullets land.", true],
	BLOOD: ["Blood", "Sprays the way the shot went, and splats on walls and floors.", true],
	BULLET_TRAILS: ["Bullet trails", "A faint line behind each bullet.", true],
	SPEED_LINES: ["Speed lines", "Streaks at the edge when you are fast.", true],
	SPEED_VIEW: ["Wider view at speed", "The view opens up as you go faster.", true],
	HEAD_BOB: ["Head bob", "The view moves a little with every step.", true],
	AUTO_CATCH: ["Auto-catch", "A teammate catches a pass that comes close enough.", true],
	PASS_LOCK: ["Pass lock-on", "Look near a teammate to lock on. The throw curves a little to them.", true],
	GRAPPLE_SNITCH: ["Grapple the snitch", "Your grapple pulls a loose snitch to you.", true],
	SNITCH_PATH: ["Snitch path", "Where a loose snitch is flying in gold, and where it goes next in white.", false],
	HURT_FLASH: ["Red edge when hurt", "The edge of the screen flashes.", true],
	LOW_HEALTH: ["Red edge at low health", "Glows until you heal.", true],
	MINIMAP: ["Show the minimap", "The key for the large map works either way.", true],
	MINIMAP_FAST: ["Zoom out when fast", "Shows more of the map while you move fast.", true],
	MINIMAP_NAMES: ["Names of teammates", "Below their arrows. The large map always has them.", false],
}
## Title and what can be picked. The first is what it starts with.
const CHOICES: Dictionary[StringName, Array] = {
	DAMAGE_STYLE: ["Style", DamageStyle.STYLES],
	HIT_STYLE: ["Style", HitMarker.STYLES],
	CROSSHAIR_COLOR: ["Color", Crosshair.COLOR_NAMES],
	BULLET_CAMERA: ["Bullet camera", ["Final kill", "Every kill", "Every shot", "Off"]],
	PEN_STYLE: ["Third weapon", ["Pen", "Butterfly knife"]],
	QUALITY: ["Quality", ["High", "Medium", "Low"]],
	MINIMAP_CORNER: ["Corner", ["Top left", "Top right", "Bottom left", "Bottom right"]],
	MINIMAP_SHAPE: ["Shape", ["Round", "Square"]],
	MINIMAP_TURNING: ["Direction", ["Turns with you", "North is up"]],
}
## Title, least, most, step, what it starts with and how it is written.
const SLIDERS: Dictionary[StringName, Array] = {
	DAMAGE_SIZE: ["Size", 0.5, 2.0, 0.1, 1.0, "%.1fx"],
	DAMAGE_WINDOW: ["Time to add up", 0.1, 3.0, 0.1, 0.5, "%.1f s"],
	HIT_SIZE: ["Size", 0.5, 2.0, 0.1, 1.0, "%.1fx"],
	CROSSHAIR_SIZE: ["Size", 0.5, 2.0, 0.1, 1.0, "%.1fx"],
	FIELD_OF_VIEW: ["Field of view", 60.0, 110.0, 1.0, 75.0, "%.0f°"],
	CAMERA_SHAKE: ["Camera shake", 0.0, 100.0, 5.0, 100.0, "%.0f%%"],
	VOLUME: ["Master", 0.0, 100.0, 5.0, 100.0, "%.0f%%"],
	EFFECTS_VOLUME: ["Effects", 0.0, 100.0, 5.0, 100.0, "%.0f%%"],
	AMBIENCE_VOLUME: ["Ambience", 0.0, 100.0, 5.0, 100.0, "%.0f%%"],
	MUSIC_VOLUME: ["Menu music", 0.0, 100.0, 5.0, 70.0, "%.0f%%"],
	# Pixels on a screen 900 high, and the meters from one side to the other.
	MINIMAP_SIZE: ["Size", 120.0, 320.0, 10.0, 200.0, "%.0f"],
	MINIMAP_ZOOM: ["Zoom", 20.0, 120.0, 5.0, 50.0, "%.0f m"],
	MINIMAP_ICONS: ["Icon size", 0.6, 2.0, 0.1, 1.0, "%.1fx"],
	MINIMAP_OPACITY: ["Background", 0.0, 100.0, 5.0, 75.0, "%.0f%%"],
	CATCH_REACH: ["Catch distance", 1.5, 10.0, 0.5, 3.0, "%.1f m"],
	LOCK_ANGLE: ["Lock-on angle", 2.0, 30.0, 1.0, 12.0, "%.0f°"],
	PASS_CURVE: ["Curve strength", 0.0, 100.0, 5.0, 40.0, "%.0f%%"],
	RECOIL[0]: ["Rifle", 0.0, MOST_RECOIL, 5.0, 100.0, "%.0f%%"],
	RECOIL[1]: ["Sniper rifle", 0.0, MOST_RECOIL, 5.0, 100.0, "%.0f%%"],
	RECOIL[2]: ["Shotgun", 0.0, MOST_RECOIL, 5.0, 100.0, "%.0f%%"],
	RECOIL[3]: ["Heavy pistol", 0.0, MOST_RECOIL, 5.0, 100.0, "%.0f%%"],
	RECOIL[4]: ["Railgun", 0.0, MOST_RECOIL, 5.0, 100.0, "%.0f%%"],
	RECOIL[5]: ["Twin SMGs", 0.0, MOST_RECOIL, 5.0, 100.0, "%.0f%%"],
	RECOIL[6]: ["Golden gun", 0.0, MOST_RECOIL, 5.0, 100.0, "%.0f%%"],
}
## Everything "Reset visuals" puts back, besides the crosshairs of the weapons.
const VISUALS: Array[StringName] = [DAMAGE_STYLE, DAMAGE_SIZE, DAMAGE_ADDS, DAMAGE_WINDOW, HIT_STYLE, HIT_SIZE,
	CROSSHAIR_COLOR, CROSSHAIR_SIZE, CROSSHAIR_SPREADS, FIELD_OF_VIEW, KILL_FEED, BULLET_CAMERA, IMPACTS, BLOOD, BULLET_TRAILS, SNITCH_PATH, SPEED_LINES,
	SPEED_VIEW, HURT_FLASH, LOW_HEALTH, QUALITY, CAMERA_SHAKE, HEAD_BOB]

## Everything "Reset minimap" puts back.
const MINIMAPS: Array[StringName] = [MINIMAP, MINIMAP_SIZE, MINIMAP_ZOOM, MINIMAP_ICONS, MINIMAP_OPACITY, MINIMAP_CORNER, MINIMAP_SHAPE,
	MINIMAP_TURNING, MINIMAP_FAST, MINIMAP_NAMES]

## The places in BULLET_CAMERA's list.
enum BulletCamera { FINAL_KILL, EVERY_KILL, EVERY_SHOT, OFF }
## The same for PEN_STYLE.
enum PenStyle { PEN, BUTTERFLY }
## The same for QUALITY.
enum Quality { HIGH, MEDIUM, LOW }

static var _config: ConfigFile


static func is_on(setting: StringName) -> bool:
	return _loaded().get_value(SECTION, setting, SWITCHES[setting][2]) == true


static func turn(setting: StringName, on: bool) -> void:
	_store(setting, on)


## The place of what was picked in its list.
static func choice(setting: StringName) -> int:
	return _pick(setting, (CHOICES[setting][1] as Array).size())


static func choose(setting: StringName, index: int) -> void:
	_store(setting, index)


static func value(setting: StringName) -> float:
	var line: Array = SLIDERS[setting]
	var saved: Variant = _loaded().get_value(SECTION, setting, line[4])
	return clampf(saved, line[1], line[2]) if saved is float or saved is int else line[4]


static func slide(setting: StringName, to: float) -> void:
	_store(setting, to)


## How hard each gun kicks, 1 is as it was made. See AvatarBuild.recoil.
static func recoil() -> PackedFloat32Array:
	var shares := PackedFloat32Array()
	for setting: StringName in RECOIL:
		shares.append(value(setting) / 100.0)
	return shares


## Whether the player ever changed it.
static func has(setting: StringName) -> bool:
	return _loaded().has_section_key(SECTION, setting)


## The place in Crosshair.STYLES for a weapon.
static func crosshair(kit: WeaponHolder.Kit) -> int:
	return _pick(_crosshair_key(kit), Crosshair.STYLES.size())


static func choose_crosshair(kit: WeaponHolder.Kit, style: int) -> void:
	_store(_crosshair_key(kit), style)


static func reset_visuals() -> void:
	var settings := VISUALS.duplicate()
	for kit: int in WeaponHolder.Kit.values():
		settings.append(_crosshair_key(kit))
	_put_back(settings)


static func reset_minimap() -> void:
	_put_back(MINIMAPS)


static func _put_back(settings: Array[StringName]) -> void:
	for setting: StringName in settings:
		if has(setting):
			_loaded().erase_section_key(SECTION, setting)
	_save()


static func _crosshair_key(kit: WeaponHolder.Kit) -> StringName:
	return StringName("crosshair_" + (WeaponHolder.Kit.find_key(kit) as String).to_lower())


static func _pick(setting: StringName, count: int) -> int:
	var saved: Variant = _loaded().get_value(SECTION, setting, 0)
	return saved if saved is int and saved >= 0 and saved < count else 0


static func _store(setting: StringName, to: Variant) -> void:
	_loaded().set_value(SECTION, setting, to)
	_save()


static func _save() -> void:
	# Automatic tests should not change what the player picked.
	if DisplayServer.get_name() != "headless":
		_config.save(FILE)


## What was picked on the old sliders still feels the same.
static func _keep_recoil() -> void:
	for i: int in OLD_RECOIL.size():
		var key: StringName = OLD_RECOIL.keys()[i]
		if not _config.has_section_key(SECTION, key):
			continue
		var old: Variant = _config.get_value(SECTION, key)
		if (old is float or old is int) and not _config.has_section_key(SECTION, RECOIL[i]):
			_config.set_value(SECTION, RECOIL[i], snappedf(old / OLD_RECOIL[key], SLIDERS[RECOIL[i]][3]))
		_config.erase_section_key(SECTION, key)


static func _loaded() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		if DisplayServer.get_name() != "headless":
			_config.load(FILE)
		if _config.get_value(SECTION, OLD_DAMAGE_NUMBERS, true) == false:
			_config.set_value(SECTION, DAMAGE_STYLE, DamageStyle.Style.NONE)
		if _config.has_section_key(SECTION, OLD_DAMAGE_NUMBERS):
			_config.erase_section_key(SECTION, OLD_DAMAGE_NUMBERS)
		_keep_recoil()
	return _config
