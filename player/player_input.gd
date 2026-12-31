class_name PlayerInput
extends Node
## Turns keyboard and mouse into one InputCommand per tick.
## BINDINGS are for the classes, which only the tests still play.

const BINDINGS: Dictionary[StringName, int] = {
	&"jump": InputCommand.Action.JUMP,
	&"crouch": InputCommand.Action.CROUCH,
	&"fire": InputCommand.Action.FIRE,
	&"reload": InputCommand.Action.RELOAD,
	&"block": InputCommand.Action.BLOCK,
	&"dash": InputCommand.Action.DASH,
	&"grapple": InputCommand.Action.GRAPPLE,
	&"lean_left": InputCommand.Action.LEAN_LEFT,
	&"lean_right": InputCommand.Action.LEAN_RIGHT,
	&"speed_shot": InputCommand.Action.SPEED_SHOT,
}
const WHEEL_ACTIONS: int = InputCommand.Action.NEXT_KIT | InputCommand.Action.LAST_KIT
## Classes with satchels: the Q key and the back button on the mouse throw
## one and set it off.
const SATCHEL_BINDINGS: Dictionary[StringName, int] = {
	&"swap_kit": InputCommand.Action.SATCHEL,
	&"satchel": InputCommand.Action.SATCHEL,
}
## Every move has a key of its own. See AvatarKeys for which.
const AVATAR_BINDINGS: Dictionary[StringName, int] = {
	&"jump": InputCommand.Action.JUMP,
	&"crouch": InputCommand.Action.CROUCH,
	&"fire": InputCommand.Action.FIRE,
	&"reload": InputCommand.Action.RELOAD,
	&"block": InputCommand.Action.BLOCK,
	&"avatar_sprint": InputCommand.Action.SPRINT,
	&"avatar_dash": InputCommand.Action.DASH,
	&"avatar_grapple": InputCommand.Action.GRAPPLE,
	&"avatar_blink": InputCommand.Action.BLINK,
	&"avatar_updraft": InputCommand.Action.UPDRAFT,
	&"avatar_pound": InputCommand.Action.POUND,
	&"avatar_satchel": InputCommand.Action.SATCHEL,
	&"avatar_speed_shot": InputCommand.Action.SPEED_SHOT,
	&"avatar_lean_left": InputCommand.Action.LEAN_LEFT,
	&"avatar_lean_right": InputCommand.Action.LEAN_RIGHT,
	&"avatar_next_weapon": InputCommand.Action.NEXT_KIT,
	&"avatar_last_weapon": InputCommand.Action.LAST_KIT,
	&"avatar_swap": InputCommand.Action.SWAP_KIT,
}
const MAX_PITCH: float = deg_to_rad(89.0)

var mouse_degrees_per_count: float = 0.05
var bindings: Dictionary[StringName, int] = BINDINGS
var yaw: float = 0.0
var pitch: float = 0.0
## Remembers presses between ticks so a very quick tap is never lost.
var _tapped: int = 0
var _tapped_again: int = 0
var _last_buttons: int = 0
## Held buttons that do nothing until let go.
var _ignored: int = 0
## True while something else is on the screen, like the final kill.
var is_still: bool = false:
	set(value):
		is_still = value
		_tapped = 0
		_tapped_again = 0
		_ignored = ~0


func _ready() -> void:
	# Added here instead of in the project settings, so an open editor does not
	# need to reload the project. Anything set there under these names wins.
	var back := InputEventMouseButton.new()
	back.button_index = MOUSE_BUTTON_XBUTTON1
	_add_action(&"satchel", back)
	_add_action(&"swap_kit_satchel", _key(KEY_F))
	# Only the rifle leans, and only in classes without a move on Q and E.
	_add_action(&"lean_left", _key(KEY_Q))
	_add_action(&"lean_right", _key(KEY_E))
	# Only the Katana class, which does not lean.
	_add_action(&"speed_shot", _key(KEY_Q))
	AvatarKeys.set_up()


func use_keys_of(mobility: MobilityClass) -> void:
	if mobility.free_moves:
		bindings = AVATAR_BINDINGS.duplicate()
		_add_spare_keys(mobility)
		return
	bindings = BINDINGS.duplicate()
	if mobility.kits.size() > 1:
		bindings[&"swap_kit_satchel"] = InputCommand.Action.SWAP_KIT
	if mobility.moves not in [MobilityClass.Moves.BY_WEAPON, MobilityClass.Moves.GUN]:
		bindings.erase(&"lean_left")  # These have a move on the same keys.
		bindings.erase(&"lean_right")
	if mobility.satchels:
		bindings.merge(SATCHEL_BINDINGS, true)
		bindings.erase(&"speed_shot")


## Number keys for the weapons, and keys of moves that are switched off do
## what they did in the classes: Shift dashes, blinks or launches, F swaps
## weapons, and Q and E lean.
func _add_spare_keys(mobility: MobilityClass) -> void:
	for i: int in mini(2, mobility.kits.size()):
		bindings[StringName("avatar_weapon_%d" % (i + 1))] = WeaponHolder.TAKE_ACTIONS.find_key(mobility.kits[i])
	if not mobility.kits.is_empty():
		bindings[&"avatar_weapon_3"] = InputCommand.Action.TAKE_PEN
	if not mobility.sprint:
		if mobility.dash:
			bindings[&"avatar_sprint"] = InputCommand.Action.DASH
		elif mobility.blink:
			bindings[&"avatar_sprint"] = InputCommand.Action.BLINK
		elif mobility.updraft:
			bindings[&"avatar_sprint"] = InputCommand.Action.UPDRAFT
	if not mobility.updraft:
		bindings[&"avatar_updraft"] = InputCommand.Action.SWAP_KIT
	if not mobility.dash:
		if mobility.satchels:
			bindings[&"avatar_dash"] = InputCommand.Action.SATCHEL
		elif mobility.speed_shot:
			bindings[&"avatar_dash"] = InputCommand.Action.SPEED_SHOT
		elif not mobility.grapple:
			bindings[&"avatar_dash"] = InputCommand.Action.LEAN_LEFT
			bindings[&"avatar_grapple"] |= InputCommand.Action.LEAN_RIGHT  # Still stabs.


static func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


static func _add_action(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		event.device = -1  # Any mouse or keyboard.
		InputMap.add_action(action)
		InputMap.action_add_event(action, event)


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or is_still:
		return
	var motion := event as InputEventMouseMotion
	if motion:
		var step := deg_to_rad(mouse_degrees_per_count)
		yaw = wrapf(yaw - motion.screen_relative.x * step, -PI, PI)
		pitch = clampf(pitch - motion.screen_relative.y * step, -MAX_PITCH, MAX_PITCH)
		return
	for action: StringName in bindings:
		if event.is_action_pressed(action):
			if _tapped & bindings[action]:
				_tapped_again |= bindings[action]
			_tapped |= bindings[action]


## Takes control of the mouse. The click that did it must not also fire.
func capture_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_tapped = 0
	_tapped_again = 0
	_ignored = ~0


## Adds recoil that stays to the look angles. Returns the button that tells the
## simulation about it, or 0. See WeaponHolder.settle_recoil().
func take_over_recoil() -> int:
	var weapons := (get_parent() as Player).weapons
	if not weapons.has_settled_recoil():
		return 0
	yaw = wrapf(yaw + weapons.data.recoil_kept.x, -PI, PI)
	pitch = clampf(pitch + weapons.data.recoil_kept.y, -MAX_PITCH, MAX_PITCH)
	return InputCommand.Action.SETTLE


func sample(tick: int) -> InputCommand:
	var command := InputCommand.new()
	command.tick = tick
	var settle := take_over_recoil()
	command.yaw = yaw
	command.pitch = pitch
	var held := 0
	for action: StringName in bindings:
		if Input.is_action_pressed(action):
			held |= bindings[action]
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not is_still:
		_ignored &= held
		command.move = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
		# Two notches of the wheel can come closer together than two ticks. A tick
		# without the button between them makes the second one a new press.
		var waiting := _tapped & _last_buttons & WHEEL_ACTIONS & ~held
		command.buttons = (held | _tapped & ~waiting) & ~_ignored
		_tapped = waiting | _tapped_again & WHEEL_ACTIONS
	else:
		_tapped = 0
	_tapped_again = 0
	_last_buttons = command.buttons
	command.buttons |= settle
	# Pressed every other tick until the chosen class's weapon is in hand.
	if tick % 2 == 0:
		command.buttons |= Classes.button_for((get_parent() as Player).weapons.data)
	return command
