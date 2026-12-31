class_name PlayerView
extends Node3D
## First-person camera. Reads the simulation and never changes it.

## How far a gun with a scope is up when the picture through the scope takes over.
const SCOPE_FROM: float = 0.6

@export var tuning: ViewTuning

## True for other players, whose view nobody looks through.
var is_remote: bool = false
var _height: float = 1.65
var _height_speed: float = 0.0
var _lean: float = 0.0
var _dash: float = 0.0
## How fast the view turns, in radians per second. Smoothed; only for gliding.
var _turning: float = 0.0
var _last_yaw: float = 0.0
## Field of view without the zoom of the sight.
var _wide: float = 75.0
## Field of view and mouse speed through the sight of the gun that aimed last.
var _sight_view: float = 54.0
var _sight_sensitivity: float = 1.0
## 0 to 1, how far the eye is at the sight right now. Eased.
var aim: float = 0.0

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $Camera3D
@onready var _weapon: WeaponView = $Camera3D/WeaponView
@onready var _sword: SwordView = $Camera3D/WeaponView/Sword


func _ready() -> void:
	top_level = true
	_camera.fov = base_view()
	_wide = _camera.fov


func _process(delta: float) -> void:
	var motor := _player.motor
	var blend := 1.0 - exp(-tuning.smoothing * delta)

	var fraction := Engine.get_physics_interpolation_fraction()
	aim = smoothstep(0.0, 1.0, lerpf(_player.previous_aim, _player.weapons.data.aim, fraction))
	var lean := lerpf(_player.previous_lean, motor.data.lean, fraction)
	var feet := _player.previous_position.lerp(_player.global_position, fraction)
	_follow_height(motor.data.body_height - motor.tuning.eye_offset_from_top, delta)
	_player.view_error *= exp(-12.0 * delta)
	global_position = feet + Vector3.UP * (_height + _weapon.motion.dip * 1.2) + _player.view_error \
			+ motor.lean_offset_at(lean, _player.input.yaw)

	# Look angles come straight from the mouse, so aiming has no added delay.
	# Recoil is part of the simulation: shots go exactly where the camera points.
	var recoil := _player.previous_recoil.lerp(_player.weapons.data.recoil, fraction)
	var pitch := clampf(_player.input.pitch + recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	# Rolling turns the picture around the crosshair, so the aim stays put.
	_follow_turn(delta)
	_lean = lerpf(_lean, _roll(), blend)
	var cut := 0.0 if is_remote else deg_to_rad(tuning.slash_tilt_degrees) * _sword.tilt
	var tip := -deg_to_rad(tuning.lean_roll_degrees) * MovementMotor.eased_lean(lean)
	rotation = Vector3(pitch, _player.input.yaw + recoil.x, _lean + cut + tip)

	var speed := MovementMotor.flatten(motor.data.velocity).length()
	var fast := clampf(inverse_lerp(tuning.run_speed_reference, tuning.fast_speed_reference, speed), 0.0, 1.0)
	var dashing := motor.data.state == MovementMotor.StateId.DASH
	_dash = lerpf(_dash, 1.0 if dashing else 0.0, 1.0 - exp(-(22.0 if dashing else 7.0) * delta))
	var wanted := base_view()
	if GameSettings.is_on(GameSettings.SPEED_VIEW):
		wanted += fast * tuning.speed_fov_bonus + _dash * tuning.dash_fov_bonus \
				+ _weapon.motion.sprint * tuning.sprint_fov_bonus + _weapon.motion.pound * tuning.pound_fov_bonus
	_wide = lerpf(_wide if aim > 0.0 else _camera.fov, wanted, blend)
	_choose_sight()
	_camera.fov = lerpf(_wide, _sight_view, aim)
	# The mouse slows down as much as the picture grows.
	var zoom := tan(deg_to_rad(_sight_view) * 0.5) / tan(deg_to_rad(base_view()) * 0.5)
	_player.input.mouse_degrees_per_count = tuning.mouse_degrees_per_count * lerpf(1.0, zoom * _sight_sensitivity, aim)


## What the player picked in the settings, or else what the tuning file says.
func base_view() -> float:
	return GameSettings.value(GameSettings.FIELD_OF_VIEW) if GameSettings.has(GameSettings.FIELD_OF_VIEW) else tuning.field_of_view


func _choose_sight() -> void:
	var weapons := _player.weapons
	if weapons.data.swap_ticks > 0:
		return  # Zooming out still belongs to the last gun.
	_sight_view = tuning.aim_field_of_view
	_sight_sensitivity = tuning.aim_sensitivity
	if weapons.data.kit == WeaponHolder.Kit.SNIPER:
		_sight_view = weapons.sniper_tuning.scope_field_of_view
		_sight_sensitivity = weapons.sniper_tuning.scope_sensitivity
	elif weapons.data.kit == WeaponHolder.Kit.SNIPER_SHOTGUN:
		_sight_view = weapons.sniper_shotgun_tuning.scope_field_of_view
		_sight_sensitivity = weapons.sniper_shotgun_tuning.scope_sensitivity


## True when the eye is right behind the scope, so the gun itself is not seen.
func in_scope() -> bool:
	return not is_remote and aim > SCOPE_FROM and _weapon.has_scope()


## Moves the eyes up or down with a gentle start and stop, without overshooting.
func _follow_height(goal: float, delta: float) -> void:
	if delta <= 0.0:
		return
	var pull := 2.0 / maxf(tuning.crouch_smooth_time, 0.01)
	var fade := exp(-pull * delta)
	var away := _height - goal
	var push := (_height_speed + pull * away) * delta
	_height_speed = (_height_speed - pull * push) * fade
	_height = goal + (away + push) * fade


## Knocks the view to one side for a moment. It settles by itself and never
## moves where you aim.
func knock(roll: float) -> void:
	_lean += roll


func _follow_turn(delta: float) -> void:
	if delta > 0.0:
		var rate := angle_difference(_last_yaw, _player.input.yaw) / delta
		_turning = lerpf(_turning, rate * 3.0, 1.0 - exp(-7.0 * delta))
	_last_yaw = _player.input.yaw


func _roll() -> float:
	var state := _player.motor.data.state
	# With the gun, sliding keeps the view level so aiming stays steady.
	if state == MovementMotor.StateId.SLIDE and _player.weapons.data.kit == WeaponHolder.Kit.SWORD:
		return deg_to_rad(tuning.slide_roll_degrees)
	var right := Basis(Vector3.UP, _player.input.yaw) * Vector3.RIGHT
	var ramp := _player.motor.data.surf_normal
	if ramp != Vector3.ZERO:
		return -deg_to_rad(tuning.surf_roll_degrees) * right.dot(MovementMotor.flatten(ramp).normalized())
	if state == MovementMotor.StateId.WALL_RUN:
		return -deg_to_rad(tuning.wall_run_roll_degrees) * right.dot(_player.abilities.data.wall_normal)
	if state == MovementMotor.StateId.GLIDE:
		return clampf(_turning * 0.12, -1.0, 1.0) * deg_to_rad(tuning.glide_roll_degrees)
	if state == MovementMotor.StateId.WALL_CLIMB:
		return sin(_weapon.motion.stride) * deg_to_rad(tuning.wall_climb_roll_degrees)
	if state == MovementMotor.StateId.MANTLE:
		return deg_to_rad(tuning.climb_roll_degrees)
	if state == MovementMotor.StateId.DASH:
		return -deg_to_rad(tuning.dash_roll_degrees) * right.dot(_player.abilities.data.dash_direction)
	return 0.0
