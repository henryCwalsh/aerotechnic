class_name PlayerView
extends Node3D
## First-person camera. Reads the simulation and never changes it.

@export var tuning: ViewTuning

## True for other players, whose view nobody looks through.
var is_remote: bool = false
var _height: float = 1.65
var _lean: float = 0.0

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $Camera3D
@onready var _sword: SwordView = $Camera3D/WeaponView/Sword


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
	_player.view_error *= exp(-12.0 * delta)
	global_position = feet + Vector3.UP * _height + _player.view_error

	# Look angles come straight from the mouse, so aiming has no added delay.
	# Recoil is part of the simulation: shots go exactly where the camera points.
	var recoil := _player.previous_recoil.lerp(_player.weapons.data.recoil, fraction)
	var pitch := clampf(_player.input.pitch + recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	# Rolling turns the picture around the crosshair, so the aim stays put.
	_lean = lerpf(_lean, _roll(), blend)
	var cut := 0.0 if is_remote else deg_to_rad(tuning.slash_tilt_degrees) * _sword.tilt
	rotation = Vector3(pitch, _player.input.yaw + recoil.x, _lean + cut)

	var speed := MovementMotor.flatten(motor.data.velocity).length()
	var fast := clampf(inverse_lerp(tuning.run_speed_reference, tuning.fast_speed_reference, speed), 0.0, 1.0)
	_camera.fov = lerpf(_camera.fov, tuning.field_of_view + fast * tuning.speed_fov_bonus, blend)


## Knocks the view to one side for a moment. It settles by itself and never
## moves where you aim.
func knock(roll: float) -> void:
	_lean += roll


func _roll() -> float:
	var state := _player.motor.data.state
	# With the gun, sliding keeps the view level so aiming stays steady.
	if state == MovementMotor.StateId.SLIDE and _player.weapons.data.kit == WeaponHolder.Kit.SWORD:
		return deg_to_rad(tuning.slide_roll_degrees)
	if state == MovementMotor.StateId.WALL_RUN:
		var right := Basis(Vector3.UP, _player.input.yaw) * Vector3.RIGHT
		return -deg_to_rad(tuning.wall_run_roll_degrees) * right.dot(_player.abilities.data.wall_normal)
	return 0.0
