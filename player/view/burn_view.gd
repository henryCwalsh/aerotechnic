class_name BurnView
extends Node3D
## The flames on somebody who burns, as everybody else sees and hears them. Put
## it where their feet are. It only looks at whether they burn, so it ends with
## the burning, with death and with a new life. Costs nothing without fire.

const FLAMES: PackedScene = preload("res://weapons/effects/burning.tscn")
const CATCH: float = 9.0
const GO_OUT: float = 7.0
const LOUDNESS: float = -5.0

var health: HealthComponent
## Of the body, set every frame by its owner.
var velocity: Vector3 = Vector3.ZERO
var height: float = BodyModel.STAND_HEIGHT

var _flame: Flame
var _sound: AudioStreamPlayer3D
var _strength: float = 0.0


func is_lit() -> bool:
	return _strength > 0.0


func _process(delta: float) -> void:
	var burns := health != null and health.burn_ticks > 0 and health.is_alive()
	if not burns and _strength == 0.0:
		return
	if _flame == null:
		_build()
	if not health.is_alive():
		_strength = 0.0
	else:
		var goal := 1.0 if burns else 0.0
		_strength = move_toward(lerpf(_strength, goal, 1.0 - exp(-(CATCH if burns else GO_OUT) * delta)), goal, 0.15 * delta)
		if not burns and _strength < 0.02:
			_strength = 0.0
	_flame.strength = _strength
	_flame.wind = _flame.wind.lerp(velocity * -0.08, 1.0 - exp(-10.0 * delta))
	_flame.scale = Vector3(1.0, clampf(height / BodyModel.STAND_HEIGHT, 0.5, 1.0), 1.0)
	_sound.volume_db = LOUDNESS + linear_to_db(maxf(_strength, 0.01))
	if _sound.playing != (_strength > 0.0):
		_sound.playing = _strength > 0.0


func _build() -> void:
	_flame = FLAMES.instantiate() as Flame
	add_child(_flame)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = Sounds.loop(&"burning")
	_sound.unit_size = 5.0
	_sound.max_distance = 45.0
	_sound.bus = Sounds.ENEMIES
	_sound.position.y = 1.0
	_sound.pitch_scale = randf_range(0.94, 1.06)
	add_child(_sound)
