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
const MAX_PITCH: float = deg_to_rad(89.0)

var mouse_degrees_per_count: float = 0.05
var yaw: float = 0.0
var pitch: float = 0.0
## Remembers presses between ticks so a very quick tap is never lost.
var _tapped: int = 0
## Held buttons that do nothing until let go.
var _ignored: int = 0


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var motion := event as InputEventMouseMotion
	if motion:
		var step := deg_to_rad(mouse_degrees_per_count)
		yaw = wrapf(yaw - motion.screen_relative.x * step, -PI, PI)
		pitch = clampf(pitch - motion.screen_relative.y * step, -MAX_PITCH, MAX_PITCH)
		return
	for action: StringName in BINDINGS:
		if event.is_action_pressed(action):
			_tapped |= BINDINGS[action]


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
	for action: StringName in BINDINGS:
		if Input.is_action_pressed(action):
			held |= BINDINGS[action]
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_ignored &= held
		command.move = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
		command.buttons = (held | _tapped) & ~_ignored
	_tapped = 0
	return command
