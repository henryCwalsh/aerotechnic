class_name VisualsPage
extends SettingsPage
## The visuals section of the settings: what to pick, next to a preview that
## shows it at once. To add a line, add the setting to GameSettings and a call
## in _fill().

const PREVIEW_HEIGHT: float = 216.0
const NAMES: Dictionary[int, String] = {
	WeaponHolder.Kit.GUN: "Rifle", WeaponHolder.Kit.SHOTGUN: "Shotgun",
	WeaponHolder.Kit.SNIPER: "Sniper rifle", WeaponHolder.Kit.SWORD: "Katana", WeaponHolder.Kit.BOW: "Bow",
	WeaponHolder.Kit.LAUNCHER: "Grenade launcher", WeaponHolder.Kit.PEN: "Pen",
	WeaponHolder.Kit.DEAGLE: "Heavy pistol", WeaponHolder.Kit.UZIS: "Twin SMGs", WeaponHolder.Kit.RAILGUN: "Railgun",
	WeaponHolder.Kit.GOLDEN: "Golden gun", WeaponHolder.Kit.GRIMOIRE: "Grimoire", WeaponHolder.Kit.SHURIKEN: "Shuriken",
	WeaponHolder.Kit.BOLA: "Bola",
}

var preview: VisualPreview = VisualPreview.new()


func _fill() -> void:
	var left := _column()
	preview.custom_minimum_size = Vector2(COLUMN, PREVIEW_HEIGHT)
	left.add_child(preview)
	var numbers := func() -> bool: return GameSettings.choice(GameSettings.DAMAGE_STYLE) != DamageStyle.Style.NONE
	_title(left, "Damage indicators")
	_choice(left, GameSettings.DAMAGE_STYLE)
	_slider(left, GameSettings.DAMAGE_SIZE, numbers)
	_switch(left, GameSettings.DAMAGE_ADDS, numbers)
	_slider(left, GameSettings.DAMAGE_WINDOW, func() -> bool: return numbers.call() and GameSettings.is_on(GameSettings.DAMAGE_ADDS))
	_title(left, "Hit markers")
	_choice(left, GameSettings.HIT_STYLE)
	_slider(left, GameSettings.HIT_SIZE, func() -> bool: return GameSettings.choice(GameSettings.HIT_STYLE) != HitMarker.Style.NONE)
	_title(left, "Graphics")
	_choice(left, GameSettings.QUALITY)
	var right := _column()
	_title(right, "Crosshair")
	var kits := NAMES.keys()
	_stepper(right, "For the", func() -> String: return NAMES[preview.kit], func(step: int) -> void:
		preview.kit = kits[posmod(kits.find(preview.kit) + step, kits.size())])
	_stepper(right, "Style", func() -> String: return Crosshair.STYLES[GameSettings.crosshair(preview.kit)], func(step: int) -> void:
		GameSettings.choose_crosshair(preview.kit, posmod(GameSettings.crosshair(preview.kit) + step, Crosshair.STYLES.size())))
	_choice(right, GameSettings.CROSSHAIR_COLOR)
	_slider(right, GameSettings.CROSSHAIR_SIZE)
	_switch(right, GameSettings.CROSSHAIR_SPREADS)
	_title(right, "Effects")
	_choice(right, GameSettings.BULLET_CAMERA)
	for setting: StringName in [GameSettings.KILL_FEED, GameSettings.IMPACTS, GameSettings.BLOOD, GameSettings.BULLET_TRAILS, GameSettings.SNITCH_PATH,
			GameSettings.SPEED_LINES, GameSettings.SPEED_VIEW, GameSettings.HURT_FLASH, GameSettings.LOW_HEALTH]:
		_switch(right, setting)
	_switch(right, GameSettings.HEAD_BOB)
	_slider(right, GameSettings.CAMERA_SHAKE)
	_slider(right, GameSettings.FIELD_OF_VIEW)
	var reset := MenuStyle.button(right, "Reset", func() -> void:
		GameSettings.reset_visuals()
		refresh())
	reset.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset.custom_minimum_size.x = 120.0
