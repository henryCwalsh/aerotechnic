class_name GeneralPage
extends SettingsPage
## The settings that are not about how things look.


func _fill() -> void:
	var column := _column()
	_switch(column, GameSettings.ABILITY_KEYS)
	_choice(column, GameSettings.PEN_STYLE, "Everyone carries it on 3. A hit gives you half your health back.")
	_switch(column, GameSettings.DEBUG_MENU)
	_title(column, "Recoil")
	for setting: StringName in GameSettings.RECOIL:
		_slider(column, setting)
