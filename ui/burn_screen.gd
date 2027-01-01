class_name BurnScreen
extends Control
## Small flames at the borders of the screen while you burn, and the sound of
## them. They fit with the red glow of LowHealth and leave the middle clear.
## Only reads the simulation, and draws nothing without fire.

## How quickly they come and go.
const COME: float = 10.0
const GO: float = 8.0
## How far they come in at the sides, the top and the bottom, as a share of the
## screen's height.
const REACH: Vector3 = Vector3(0.105, 0.050, 0.155)
const LOUDNESS: float = -13.0
## The last moments of it are weaker.
const FADE_TICKS: float = 30.0

@export var player: Player

var _look: ShaderMaterial = ShaderMaterial.new()
var _strength: float = 0.0
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	_look.shader = preload("res://ui/burn_screen.gdshader")
	_look.set_shader_parameter(&"fire_noise", preload("res://weapons/effects/fire_noise.png"))
	material = _look
	visible = false
	_sound.stream = Sounds.loop(&"burning")
	_sound.bus = Sounds.FEEDBACK
	add_child(_sound)


func _process(delta: float) -> void:
	var burns := player.health.burn_ticks > 0 and player.health.is_alive()
	if not burns and not visible:
		return
	var goal := lerpf(0.55, 1.0, minf(player.health.burn_ticks / FADE_TICKS, 1.0)) if burns else 0.0
	_strength = lerpf(_strength, goal, 1.0 - exp(-(COME if burns else GO) * delta))
	if not player.health.is_alive() or not burns and _strength < 0.02:
		_strength = 0.0
	visible = _strength > 0.0
	_look.set_shader_parameter(&"strength", _strength)
	_sound.volume_db = LOUDNESS + linear_to_db(maxf(_strength, 0.01))
	if _sound.playing != visible:
		_sound.playing = visible


## Only the borders, so the middle costs nothing.
func _draw() -> void:
	var reach := REACH * size.y
	_look.set_shader_parameter(&"screen", size)
	_look.set_shader_parameter(&"reach", reach)
	var high := size.y - reach.y - reach.z
	draw_rect(Rect2(0.0, 0.0, size.x, reach.y), Color.WHITE)
	draw_rect(Rect2(0.0, size.y - reach.z, size.x, reach.z), Color.WHITE)
	draw_rect(Rect2(0.0, reach.y, reach.x, high), Color.WHITE)
	draw_rect(Rect2(size.x - reach.x, reach.y, reach.x, high), Color.WHITE)
