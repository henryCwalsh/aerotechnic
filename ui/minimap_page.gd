class_name MinimapPage
extends SettingsPage
## The minimap section of the settings, next to a preview of the map as big as it is
## in the game. To add a line, add the setting to GameSettings and a call in _fill().

var preview: MinimapPreview = MinimapPreview.new()
var _about: Label


func _fill() -> void:
	var left := _column()
	preview.custom_minimum_size = Vector2(COLUMN, MinimapPreview.HIGH)
	left.add_child(preview)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8.0
	left.add_child(gap)
	_about = MenuStyle.text(left, "", 15, 0.7)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var right := _column()
	var shown := GameSettings.is_on.bind(GameSettings.MINIMAP)
	_title(right, "Minimap")
	_switch(right, GameSettings.MINIMAP)
	_choice(right, GameSettings.MINIMAP_CORNER)
	_slider(right, GameSettings.MINIMAP_SIZE, shown)
	_choice(right, GameSettings.MINIMAP_SHAPE)
	_slider(right, GameSettings.MINIMAP_OPACITY, shown)
	_title(right, "What it shows")
	_slider(right, GameSettings.MINIMAP_ZOOM, shown)
	_switch(right, GameSettings.MINIMAP_FAST, shown)
	_choice(right, GameSettings.MINIMAP_TURNING)
	_slider(right, GameSettings.MINIMAP_ICONS)
	_switch(right, GameSettings.MINIMAP_NAMES, shown)
	var below := Control.new()
	below.custom_minimum_size.y = 14.0
	right.add_child(below)
	MenuStyle.button(right, "Reset minimap", func() -> void:
		GameSettings.reset_minimap()
		refresh()).size_flags_horizontal = Control.SIZE_SHRINK_END


func refresh() -> void:
	super()
	_about.text = "Here it is as big as in the game. %s opens the large map." % AbilityBar.key_name(&"open_map")
