class_name GeneralPage
extends SettingsPage
## The settings that are not about how things look.


func _fill() -> void:
	var column := _column()
	_switch(column, GameSettings.ABILITY_KEYS)
	_choice(column, GameSettings.PEN_STYLE, "Everyone carries it. You run faster with it out.")
	_switch(column, GameSettings.SHOW_FPS)
	_switch(column, GameSettings.DEBUG_MENU)
	_title(column, "Volume")
	for setting: StringName in [GameSettings.VOLUME, GameSettings.EFFECTS_VOLUME, GameSettings.AMBIENCE_VOLUME]:
		_slider(column, setting)
	_title(column, "Recoil")
	for setting: StringName in GameSettings.RECOIL:
		_slider(column, setting)
