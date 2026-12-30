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
	[&"avatar_builder", "Avatar screen", [KEY_B]],
]
const SECTION: String = "keys"


static func set_up() -> void:
	var saved := ConfigFile.new()
	saved.load(AvatarBuild.FILE)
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
	var saved := ConfigFile.new()
	saved.load(AvatarBuild.FILE)
	saved.set_value(SECTION, action, codes)
	saved.save(AvatarBuild.FILE)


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
