class_name AvatarKeys
## Which key does what for an Avatar. Players can change them on the Avatar
## screen; the choice is kept in AvatarBuild.FILE on this computer.

## Action, label and the keys it starts with. Mouse buttons are negative.
const ALL: Array[Array] = [
	[&"avatar_sprint", "Sprint", [KEY_SHIFT]],
	[&"avatar_dash", "Dash", [KEY_Q]],
	[&"avatar_grapple", "Grapple, stab", [KEY_E]],
	[&"avatar_updraft", "Updraft", [KEY_F]],
	[&"avatar_pound", "Ground pound", [KEY_V]],
	[&"avatar_blink", "Blink", [KEY_H, -MOUSE_BUTTON_MIDDLE]],
	[&"avatar_satchel", "Satchel", [KEY_T, -MOUSE_BUTTON_XBUTTON1]],
	[&"avatar_speed_shot", "Speed shot", [KEY_G]],
	[&"avatar_lean_left", "Lean left", [KEY_Z]],
	[&"avatar_lean_right", "Lean right", [KEY_X]],
	[&"avatar_next_weapon", "Next weapon", [-MOUSE_BUTTON_WHEEL_DOWN]],
	[&"avatar_last_weapon", "Previous weapon", [-MOUSE_BUTTON_WHEEL_UP]],
	[&"avatar_swap", "Last used weapon", [KEY_QUOTELEFT, -MOUSE_BUTTON_XBUTTON2]],
	[&"avatar_rifle", "Rifle", [KEY_1]],
	[&"avatar_katana", "Katana", [KEY_2]],
	[&"avatar_bow", "Bow", [KEY_3]],
	[&"avatar_launcher", "Grenade launcher", [KEY_4]],
	[&"avatar_shotgun", "Shotgun", [KEY_5]],
	[&"avatar_sniper", "Sniper rifle", [KEY_6]],
	[&"avatar_sniper_shotgun", "Sniper shotgun", [KEY_7]],
	[&"avatar_builder", "Avatar screen", [KEY_B]],
]
const SECTION: String = "keys"
## Moving, shooting and the menus keep theirs.
const TAKEN: Array[int] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_CTRL, KEY_C, KEY_R, KEY_TAB, KEY_M, KEY_ESCAPE, KEY_BACKSPACE,
	-MOUSE_BUTTON_LEFT, -MOUSE_BUTTON_RIGHT]


static func set_up() -> void:
	var saved := AvatarBuild.settings()
	for line: Array in ALL:
		var codes: Variant = saved.get_value(SECTION, line[0], line[2])
		bind(line[0], codes if codes is Array else line[2])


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


static func is_taken(code: int) -> bool:
	return code in TAKEN or (code >= KEY_F1 and code <= KEY_F12)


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
