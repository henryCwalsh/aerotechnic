class_name GameSettings
extends RefCounted
## What the settings tab of the menu changes. Kept for next time on this
## computer. To add a switch, add it to SWITCHES and ask is_on() where it matters.

const FILE: String = "user://settings.cfg"
const SECTION: String = "show"
const DEBUG_MENU: StringName = &"debug_menu"
const ABILITY_KEYS: StringName = &"ability_keys"
## Title and what it does. Everything is off until it is turned on.
const SWITCHES: Dictionary[StringName, Array] = {
	DEBUG_MENU: ["Debug menu", "Live numbers in the corner, for testing."],
	ABILITY_KEYS: ["Ability keys", "Shows the button above each ability."],
}

static var _config: ConfigFile


static func is_on(setting: StringName) -> bool:
	return _loaded().get_value(SECTION, setting, false) == true


static func turn(setting: StringName, on: bool) -> void:
	_loaded().set_value(SECTION, setting, on)
	# Automatic tests should not change what the player picked.
	if DisplayServer.get_name() != "headless":
		_config.save(FILE)


static func _loaded() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		if DisplayServer.get_name() != "headless":
			_config.load(FILE)
	return _config
