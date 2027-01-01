class_name GeneralPage
extends SettingsPage
## The settings that are not about how things look.


func _fill() -> void:
	_fill_general(_column())
	_fill_snitch(_column())


## Help with passing in Core Run.
func _fill_snitch(column: Node) -> void:
	_title(column, "Snitch")
	# Online the host decides for everyone.
	var usable := func() -> bool: return not Net.is_online() or Net.is_host()
	_switch(column, GameSettings.AUTO_CATCH, usable)
	_slider(column, GameSettings.CATCH_REACH, func() -> bool: return usable.call() and GameSettings.is_on(GameSettings.AUTO_CATCH))
	_switch(column, GameSettings.PASS_LOCK, usable)
	for setting: StringName in [GameSettings.LOCK_ANGLE, GameSettings.PASS_CURVE]:
		_slider(column, setting, func() -> bool: return usable.call() and GameSettings.is_on(GameSettings.PASS_LOCK))
	_switch(column, GameSettings.GRAPPLE_SNITCH, usable)
	MenuStyle.text(column, "Online, the host's choices count for everyone.", 15, MenuStyle.QUIET)


func _fill_general(column: Node) -> void:
	_switch(column, GameSettings.ABILITY_KEYS)
	_choice(column, GameSettings.PEN_STYLE, "Everyone carries it. You run faster with it out.")
	_switch(column, GameSettings.SHOW_FPS)
	_switch(column, GameSettings.DEBUG_MENU)
	_toggle(column, "Speed", "Your speed in the top left corner", func() -> bool: return Hud.speedometer, func() -> void:
		Hud.speedometer = not Hud.speedometer
		var saved := AvatarBuild.settings()
		saved.set_value("hud", "speedometer", Hud.speedometer)
		AvatarBuild.write_settings(saved))
	_title(column, "Volume")
	for setting: StringName in [GameSettings.VOLUME, GameSettings.EFFECTS_VOLUME, GameSettings.AMBIENCE_VOLUME, GameSettings.MUSIC_VOLUME]:
		_slider(column, setting)
	_title(column, "Recoil")
	for setting: StringName in GameSettings.RECOIL:
		_slider(column, setting)
