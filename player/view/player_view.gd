class_name PlayerView
extends Node3D
## First-person camera. Reads the simulation and never changes it.

@export var tuning: ViewTuning

var _height: float = 1.65

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	top_level = true
	_camera.fov = tuning.field_of_view


func _process(delta: float) -> void:
	var motor := _player.motor
	_player.input.mouse_degrees_per_count = tuning.mouse_degrees_per_count
	var blend := 1.0 - exp(-tuning.smoothing * delta)

	var fraction := Engine.get_physics_interpolation_fraction()
	var feet := _player.previous_position.lerp(_player.global_position, fraction)
	_height = lerpf(_height, motor.data.body_height - motor.tuning.eye_offset_from_top, blend)
	global_position = feet + Vector3.UP * _height

	var sliding := motor.data.state == MovementMotor.StateId.SLIDE
	var roll := deg_to_rad(tuning.slide_roll_degrees) if sliding else 0.0
	# Look angles come straight from the mouse, so aiming has no added delay.
	# Recoil is part of the simulation: shots go exactly where the camera points.
	var recoil := _player.previous_recoil.lerp(_player.weapons.data.recoil, fraction)
	var pitch := clampf(_player.input.pitch + recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	rotation = Vector3(pitch, _player.input.yaw + recoil.x, lerpf(rotation.z, roll, blend))

	var speed := MovementMotor.flatten(motor.data.velocity).length()
	var fast := clampf(inverse_lerp(tuning.run_speed_reference, tuning.fast_speed_reference, speed), 0.0, 1.0)
	_camera.fov = lerpf(_camera.fov, tuning.field_of_view + fast * tuning.speed_fov_bonus, blend)
