class_name LowHealth
extends Control
## The borders of the screen glow red when little health is left, so you think of
## healing. Stronger with less, and with very little it breathes slowly. The
## middle always stays clear. The numbers are in ViewTuning. Only reads the
## simulation, and draws nothing with enough health.

## How quickly it comes, and how much quicker it goes.
const COME: float = 5.0
const GO: float = 14.0

@export var player: Player

var _view: PlayerView
var _look: ShaderMaterial = ShaderMaterial.new()
## How strong it is now, before the breathing.
var _strength: float = 0.0
## 0 to 1, how much of the breathing there is.
var _breath: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_look.shader = preload("res://ui/low_health.gdshader")
	material = _look
	visible = false
	_view = player.get_node(^"PlayerView")


func _process(delta: float) -> void:
	var goal := _wanted()
	if goal == 0.0 and not visible:
		return
	if not player.health.is_alive():
		_strength = 0.0
	_strength = lerpf(_strength, goal, 1.0 - exp(-(COME if goal > _strength else GO) * delta))
	if goal == 0.0 and _strength < 0.01:
		_strength = 0.0
		_breath = 0.0
		_time = 0.0
		visible = false
		return
	visible = true
	var tuning := _view.tuning
	_breath = move_toward(_breath, 1.0 if player.health.current <= tuning.low_health_breath_from else 0.0, delta)
	_time = fmod(_time + delta / tuning.low_health_breath_time, 1.0)
	self_modulate.a = _strength * (1.0 - tuning.low_health_breath * _breath * (0.5 - 0.5 * cos(TAU * _time)))


## How strong it should be with the health there is, 0 for not at all.
func _wanted() -> float:
	var health := player.health.current
	var tuning := _view.tuning
	if health <= 0.0 or health > tuning.low_health_from or HealthComponent.peace or not GameSettings.is_on(GameSettings.LOW_HEALTH):
		return 0.0
	return remap(maxf(health, HealthComponent.STEP), tuning.low_health_from, HealthComponent.STEP, tuning.low_health_faint, tuning.low_health_strong)


## Only the borders, so the middle costs nothing. Drawn again when it appears or
## the window changes.
func _draw() -> void:
	var tuning := _view.tuning
	var reach := size.y * tuning.low_health_reach
	_look.set_shader_parameter(&"screen", size)
	_look.set_shader_parameter(&"reach", reach)
	var color := tuning.low_health_color
	draw_rect(Rect2(0.0, 0.0, size.x, reach), color)
	draw_rect(Rect2(0.0, size.y - reach, size.x, reach), color)
	draw_rect(Rect2(0.0, reach, reach, size.y - reach * 2.0), color)
	draw_rect(Rect2(size.x - reach, reach, reach, size.y - reach * 2.0), color)
