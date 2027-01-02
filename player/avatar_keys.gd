class_name AvatarKeys
## Which key does what. Players can change them in the keybinds section of
## the settings; the choice is kept in AvatarBuild.FILE on this computer.

## Action, label, the keys it starts with and its group on the page. Mouse
## buttons are negative.
const ALL: Array[Array] = [
	[&"move_forward", "Forward", [KEY_W], "Movement"],
	[&"move_back", "Back", [KEY_S], "Movement"],
	[&"move_left", "Left", [KEY_A], "Movement"],
	[&"move_right", "Right", [KEY_D], "Movement"],
	[&"jump", "Jump", [KEY_SPACE], "Movement"],
	[&"crouch", "Crouch, slide", [KEY_CTRL, KEY_C], "Movement"],
	[&"avatar_ability_1", "Satchel", [KEY_Q], "Abilities"],
	[&"avatar_ability_2", "Grapple", [KEY_E], "Abilities"],
	[&"avatar_ability_3", "Updraft", [KEY_F], "Abilities"],
	[&"avatar_ability_4", "Dash", [KEY_SHIFT], "Abilities"],
	[&"avatar_speed_shot", "Heal", [KEY_G], "Abilities"],  # Named after what it was, so that changed keys stay.
	[&"fire", "Fire, slash", [-MOUSE_BUTTON_LEFT], "Fighting"],
	[&"block", "Aim, block, Flint-Knock", [-MOUSE_BUTTON_RIGHT], "Fighting"],
	[&"reload", "Reload", [KEY_R], "Fighting"],
	[&"avatar_stab", "Melee", [KEY_V], "Fighting"],
	[&"avatar_weapon_1", "First weapon", [KEY_1], "Weapons"],
	[&"avatar_weapon_2", "Second weapon", [KEY_2], "Weapons"],
	[&"avatar_weapon_3", "Pen", [KEY_3], "Weapons"],
	[&"avatar_next_weapon", "Next weapon", [-MOUSE_BUTTON_WHEEL_DOWN], "Weapons"],
	[&"avatar_last_weapon", "Previous weapon", [-MOUSE_BUTTON_WHEEL_UP], "Weapons"],
	[&"avatar_swap", "Last used weapon", [KEY_QUOTELEFT, -MOUSE_BUTTON_XBUTTON2], "Weapons"],
	[&"open_menu", "Menu", [KEY_M], "Screens"],
	[&"open_scores", "Scoreboard", [KEY_TAB], "Screens"],
	[&"open_weapons", "Weapons", [KEY_L], "Screens"],
	[&"open_map", "Map", [KEY_N], "Screens"],
	[&"avatar_builder", "Buy abilities", [KEY_B], "Screens"],
	[&"toggle_fullscreen", "Full screen", [KEY_F11], "Screens"],
	[&"respawn", "Respawn, alone only", [KEY_BACKSPACE], "Screens"],
]
const SECTION: String = "keys"
## Whoever changed keys before the scoreboard had one may use these for something
## else. Then it, the weapons and the map start with the first of the others that is
## free.
const NEW: Array[StringName] = [&"open_scores", &"open_weapons", &"open_map"]
const SPARE: Array[int] = [KEY_TAB, KEY_L, KEY_O, KEY_K, KEY_I, KEY_U, KEY_J, KEY_H, KEY_P, KEY_Y, KEY_T, KEY_N]
## Esc always leaves a screen, and the others are for testing the game.
const TAKEN: Array[int] = [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4]


## The abilities are in the order of AbilityShop.ABILITIES.
static func of_slot(slot: int) -> StringName:
	return StringName("avatar_ability_%d" % (slot + 1))


static func set_up() -> void:
	var saved := AvatarBuild.settings()
	for line: Array in ALL:
		var codes: Variant = saved.get_value(SECTION, line[0], line[2])
		bind(line[0], codes if codes is Array else line[2])
	# Tab was for the weapons and the scores together.
	var moved := not saved.has_section_key(SECTION, &"open_scores") and codes_of(&"open_weapons") == [KEY_TAB]
	if moved:
		bind(&"open_weapons", [KEY_L])
	for action: StringName in NEW:
		if (moved or not saved.has_section_key(SECTION, action)) and not shared_with(action).is_empty():
			bind(action, SPARE.filter(_is_free).slice(0, 1))


## Codes are physical keys, or mouse buttons as negative numbers.
static func bind(action: StringName, codes: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for code: int in codes:
		InputMap.action_add_event(action, _event(code))


static func save(action: StringName, codes: Array) -> void:
	bind(action, codes)
	var saved := AvatarBuild.settings()
	saved.set_value(SECTION, action, codes)
	AvatarBuild.write_settings(saved)


## Gives an action one new key. Whoever had it loses it, and gets the old key of
## this action if that was their only one. Returns the actions that changed too.
static func change(action: StringName, code: int) -> Array[StringName]:
	var before := codes_of(action)
	before.erase(code)
	var others: Array[StringName] = []
	for line: Array in ALL:
		var codes := codes_of(line[0])
		if line[0] == action or code not in codes:
			continue
		codes.erase(code)
		if codes.is_empty() and not before.is_empty():
			codes.append(before.pop_front())
		save(line[0], codes)
		others.append(line[0])
	save(action, [code])
	return others


static func reset_all() -> void:
	var saved := AvatarBuild.settings()
	if saved.has_section(SECTION):
		saved.erase_section(SECTION)
	AvatarBuild.write_settings(saved)
	set_up()


## The codes an action has now.
static func codes_of(action: StringName) -> Array[int]:
	var codes: Array[int] = []
	for event: InputEvent in InputMap.action_get_events(action):
		var code := code_of(event)
		if code != 0:
			codes.append(code)
	return codes


## 0 for anything that is not a key or a mouse button.
static func code_of(event: InputEvent) -> int:
	if event is InputEventMouseButton:
		return -(event as InputEventMouseButton).button_index
	if event is InputEventKey:
		return (event as InputEventKey).physical_keycode
	return 0


## Other actions that share a key with this one.
static func shared_with(action: StringName) -> Array[StringName]:
	var others: Array[StringName] = []
	var mine := codes_of(action)
	for line: Array in ALL:
		if line[0] != action and codes_of(line[0]).any(func(code: int) -> bool: return code in mine):
			others.append(line[0])
	return others


static func _is_free(code: int) -> bool:
	return not ALL.any(func(line: Array) -> bool: return code in codes_of(line[0]))


static func is_taken(code: int) -> bool:
	return code in TAKEN


static func _event(code: int) -> InputEvent:
	if code < 0:
		var button := InputEventMouseButton.new()
		button.button_index = -code as MouseButton
		button.device = -1
		return button
	var key := InputEventKey.new()
	key.physical_keycode = code as Key
	key.device = -1
	return key
