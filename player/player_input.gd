class_name PlayerInput
extends Node
## Turns keyboard and mouse into one InputCommand per tick.

const BINDINGS: Dictionary[StringName, int] = {
	&"jump": InputCommand.Action.JUMP,
	&"crouch": InputCommand.Action.CROUCH,
	&"fire": InputCommand.Action.FIRE,
	&"reload": InputCommand.Action.RELOAD,
	&"swap_kit": InputCommand.Action.SWAP_KIT,
	&"block": InputCommand.Action.BLOCK,
	&"dash": InputCommand.Action.DASH,
	&"grapple": InputCommand.Action.GRAPPLE,
	&"take_gun": InputCommand.Action.TAKE_GUN,
	&"take_sword": InputCommand.Action.TAKE_SWORD,
	&"take_bow": InputCommand.Action.TAKE_BOW,
	&"take_launcher": InputCommand.Action.TAKE_LAUNCHER,
}
## Classes with satchels: the swap key and the back button on the mouse throw
## one and set it off, and swapping kits moves to its own key.
const SATCHEL_BINDINGS: Dictionary[StringName, int] = {
	&"swap_kit": InputCommand.Action.SATCHEL,
	&"satchel": InputCommand.Action.SATCHEL,
	&"swap_kit_satchel": InputCommand.Action.SWAP_KIT,
}
const MAX_PITCH: float = deg_to_rad(89.0)

var mouse_degrees_per_count: float = 0.05
var bindings: Dictionary[StringName, int] = BINDINGS
var yaw: float = 0.0
var pitch: float = 0.0
## Remembers presses between ticks so a very quick tap is never lost.
var _tapped: int = 0
## Held buttons that do nothing until let go.
var _ignored: int = 0


func _ready() -> void:
	# Added here instead of in the project settings, so an open editor does not
	# need to reload the project. Anything set there under these names wins.
	var back := InputEventMouseButton.new()
	back.button_index = MOUSE_BUTTON_XBUTTON1
	_add_action(&"satchel", back)
	var swap := InputEventKey.new()
	swap.physical_keycode = KEY_F
	_add_action(&"swap_kit_satchel", swap)


func use_satchel_keys(on: bool) -> void:
	bindings = BINDINGS.duplicate()
	if on:
		bindings.merge(SATCHEL_BINDINGS, true)


static func _add_action(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		event.device = -1  # Any mouse or keyboard.
		InputMap.add_action(action)
		InputMap.action_add_event(action, event)


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var motion := event as InputEventMouseMotion
	if motion:
		var step := deg_to_rad(mouse_degrees_per_count)
		yaw = wrapf(yaw - motion.screen_relative.x * step, -PI, PI)
		pitch = clampf(pitch - motion.screen_relative.y * step, -MAX_PITCH, MAX_PITCH)
		return
	for action: StringName in bindings:
		if event.is_action_pressed(action):
			_tapped |= bindings[action]


## Takes control of the mouse. The click that did it must not also fire.
func capture_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_tapped = 0
	_ignored = ~0


func sample(tick: int) -> InputCommand:
	var command := InputCommand.new()
	command.tick = tick
	command.yaw = yaw
	command.pitch = pitch
	var held := 0
	for action: StringName in bindings:
		if Input.is_action_pressed(action):
			held |= bindings[action]
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_ignored &= held
		command.move = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
		command.buttons = (held | _tapped) & ~_ignored
	_tapped = 0
	return command
