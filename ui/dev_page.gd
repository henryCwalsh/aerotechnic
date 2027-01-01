class_name DevPage
extends SettingsPage
## The dev tools section of the settings: the passive moves, and the numbers
## behind every move. Everything shown comes from AvatarBuild. Changes work at
## once and are kept for the next games.

const PASSIVES_WIDE: float = 300.0
const NUMBERS_WIDE: float = 530.0
## Switches that do nothing without another one.
const NEEDS: Dictionary[StringName, StringName] = {&"auto_hop": &"bunny_hop"}

var build: AvatarBuild = AvatarBuild.starting()
## The switch of each passive move.
var toggles: Dictionary[StringName, MenuStyle.Toggle] = {}
## Slider key to {line, slider, number}.
var rows: Dictionary[StringName, Dictionary] = {}
## The numbers by what they are about. One group is shown at a time.
var _groups: Dictionary[String, Control] = {}
var _shown: String = AvatarBuild.SLIDERS[0][2]


func _fill() -> void:
	var left := _column()
	left.custom_minimum_size.x = PASSIVES_WIDE
	_title(left, "Passives")
	for line: Array in AvatarBuild.SWITCHES:
		if line[0] in AvatarBuild.passives():
			var property: StringName = line[0]
			toggles[property] = _toggle(left, line[2], line[3], func() -> bool: return build.switches[property],
					turn.bind(property), func() -> bool: return property not in NEEDS or build.switches[NEEDS[property]])
	_reset(left, "Reset passives", func(one: AvatarBuild) -> void: one.reset_passives())

	var right := _column()
	right.custom_minimum_size.x = NUMBERS_WIDE
	_title(right, "Fine tuning")
	_stepper(right, "For", func() -> String: return _shown, func(step: int) -> void:
		var all := _groups.keys()
		_shown = all[posmod(all.find(_shown) + step, all.size())])
	for line: Array in AvatarBuild.SLIDERS:
		var group: String = line[2]
		if not _groups.has(group):
			_groups[group] = VBoxContainer.new()
			right.add_child(_groups[group])
		_add_number(_groups[group], line)
	_reset(right, "Reset all numbers", func(one: AvatarBuild) -> void:
		for line: Array in AvatarBuild.SLIDERS:
			one.set_number(line, line[7]))


## Only while it is seen: the player is not there yet when the menu is made.
func refresh() -> void:
	var player := _player()
	if not is_visible_in_tree() or player == null:
		return
	build = player.build.copy()
	for group: String in _groups:
		_groups[group].visible = group == _shown
	super()


func turn(property: StringName) -> void:
	var on := not build.switches[property]
	change(func(one: AvatarBuild) -> void: one.switches[property] = on)


## Changes what the player has now and what is kept. Those can differ, because a
## saved build may be in use.
func change(how: Callable) -> void:
	how.call(build)
	_player().use_build(build.copy())
	var kept := AvatarBuild.load_saved()
	how.call(kept)
	kept.save()
	refresh()


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"local_player") as Player


func _reset(parent: Node, words: String, how: Callable) -> void:
	var button := MenuStyle.button(parent, words, change.bind(how))
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _add_number(parent: Node, line: Array) -> void:
	var key := AvatarBuild.key_of(line)
	var row := _row(parent, line[3])
	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.scrollable = false
	slider.min_value = line[4]
	slider.max_value = line[5]
	slider.step = line[6]
	slider.custom_minimum_size.x = 160.0
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var number := MenuStyle.text(row, "")
	number.custom_minimum_size.x = 52.0
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rows[key] = {"line": line, "slider": slider, "number": number}
	var tell := func(value: float) -> void:
		number.text = ("%.2f" if line[6] < 0.1 else "%.1f" if line[6] < 1.0 else "%.0f") % value
		number.modulate.a = 1.0 if absf(value - line[7]) > line[6] * 0.25 else MenuStyle.QUIET
	slider.value_changed.connect(tell)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		var value := slider.value
		change(func(one: AvatarBuild) -> void: one.set_number(line, value)))
	_refreshers.append(func() -> void:
		slider.set_value_no_signal(build.numbers[key])
		tell.call(build.numbers[key]))
