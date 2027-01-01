class_name WrapView
extends Node3D
## The bola around somebody's legs, as everybody else sees it. A child of their
## BodyModel, which holds the legs together meanwhile. Only looks at whether they
## are caught, so nothing is left after death or a new life.

const WRAPPED: PackedScene = preload("res://models/bola_wrapped.tscn")
const WRAP_TIME: float = 0.12

var body: BodyModel
var abilities: AbilityHolder
var health: HealthComponent

var _model: Node3D
var _caught: bool = false
var _time: float = 0.0


func is_shown() -> bool:
	return _model != null and _model.visible


## Call before the body is animated.
func follow(delta: float) -> void:
	var now := abilities.data != null and abilities.is_wrapped() and health.is_alive()
	if now != _caught:
		_caught = now
		_time = 0.0
		if now:
			WorldSounds.at(Sounds.of(&"bola_wrap"), global_position + Vector3.UP * 0.3, -2.0, 7.0)
		elif health.is_alive():
			WorldSounds.at(Sounds.of(&"bola_free"), global_position + Vector3.UP * 0.2, -5.0, 6.0)
	body.tied = 1.0 if now else 0.0
	_time += delta
	if not now:
		if _model:
			_model.hide()
		return
	if _model == null:
		_model = WRAPPED.instantiate() as Node3D
		WorldLook.apply(_model)
		for part: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
			part.lod_bias = 0.3  # Thin cords, hardly seen from far.
		add_child(_model)
	_model.show()


## Call after the body is animated: the cords go where the shins are.
func place() -> void:
	if not is_shown():
		return
	# It comes flying around the legs and pulls tight.
	var tight := smoothstep(0.0, WRAP_TIME, _time)
	_model.transform = body.tie_place() * Transform3D(Basis(Vector3.UP, (1.0 - tight) * 2.5).scaled(Vector3.ONE * lerpf(1.5, 1.0, tight)), Vector3.ZERO)
