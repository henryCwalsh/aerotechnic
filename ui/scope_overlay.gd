class_name ScopeOverlay
extends ColorRect
## The picture through the sniper rifle's scope: a round window with a fine
## cross. Its middle is exactly where bullets go. Only reads the simulation.

var player: Player

var _view: PlayerView
var _look: ShaderMaterial = ShaderMaterial.new()
## The dark rim trails behind a turn a little. The cross never moves.
var _drift: Vector2 = Vector2.ZERO
var _last: Vector2 = Vector2.ZERO


func _ready() -> void:
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_look.shader = preload("res://ui/scope.gdshader")
	material = _look
	visible = false
	_view = player.get_node(^"PlayerView")
	process_priority = 5  # After the view.


func _process(delta: float) -> void:
	var look := Vector2(player.input.yaw, player.input.pitch)
	var turn := Vector2(angle_difference(_last.x, look.x), _last.y - look.y) / maxf(delta, 0.001)
	_last = look
	_drift = _drift.lerp((turn * 0.02).limit_length(0.05), 1.0 - exp(-14.0 * delta))
	visible = _view.in_scope()
	if not visible:
		return
	_look.set_shader_parameter(&"drift", _drift)
	_look.set_shader_parameter(&"screen", size)
	_look.set_shader_parameter(&"open", smoothstep(PlayerView.SCOPE_FROM, 1.0, _view.aim))
