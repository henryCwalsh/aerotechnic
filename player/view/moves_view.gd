class_name MovesView
extends Node3D
## Effects and sounds of the moves only the Avatar has. How the weapon moves
## along is in WeaponMotion. Only reads the simulation and never changes it.

## People this far from a ground pound do not feel it any more, in meters.
const SHAKE_REACH: float = 16.0
const STEP_SOUND_TIME: float = 0.17
## Degrees per second.
const WIDEN_SPEED: float = 90.0

var _step: float = 0.0
var _widening: float = 0.0
## Charged all the way, and said so.
var _full: bool = false

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _camera: Camera3D = get_parent()


func _ready() -> void:
	await _player.ready
	var abilities := _player.abilities
	abilities.air_jumped.connect(_on_air_jumped)
	abilities.charge_jumped.connect(_on_charge_jumped)
	abilities.slide_jumped.connect(func() -> void: _hop(1.15, -15.0))
	abilities.power_slid.connect(_on_power_slid)
	abilities.pound_started.connect(func() -> void: _hop(0.7, -14.0))
	abilities.pounded.connect(_on_pounded)
	abilities.pound_bounced.connect(_on_pound_bounced)


func _process(delta: float) -> void:
	if _player.motor == null:
		return
	_keep_widening(delta)
	var move := _player.motor.data
	if move.state == MovementMotor.StateId.WALL_CLIMB:
		_step -= delta
		if _step <= 0.0:
			_step = STEP_SOUND_TIME
			$Step.pitch_scale = randf_range(1.35, 1.6)
			$Step.play()
	else:
		_step = 0.0
	var full := (_player.abilities.data.charge_ticks > 0 and _player.abilities.data.charge_ticks
			>= Ticks.from_seconds(_player.abilities.avatar_tuning.charge_jump_time))
	if full and not _full:
		$Charged.play()
	_full = full


func _hop(pitch: float, volume: float) -> void:
	$Hop.pitch_scale = pitch * randf_range(0.97, 1.03)
	$Hop.volume_db = volume + _louder()
	$Hop.play()


## Sounds with a place start louder, see RemotePlayer.
func _louder() -> float:
	return 6.0 if _view.is_remote else 0.0


func _feet() -> Vector3:
	return _player.global_position


func _on_air_jumped() -> void:
	_hop(1.35, -15.0)
	_view.knock(deg_to_rad(0.8))
	BulletEffects.shockwave(self, _feet(), 0.9, 0.45)


func _on_charge_jumped() -> void:
	_hop(0.85, -11.0)
	_widen(6.0)
	BulletEffects.shockwave(self, _feet(), 1.8, 0.6)


func _on_power_slid() -> void:
	$Slide.pitch_scale = randf_range(0.95, 1.05)
	$Slide.play()
	_view.knock(deg_to_rad(1.5))
	_widen(3.0)


func _on_pound_bounced() -> void:
	_hop(0.95, -11.0)
	_widen(5.0)
	BulletEffects.shockwave(self, _feet(), 1.4, 0.45)


func _on_pounded(center: Vector3, hurt: bool, killed: bool) -> void:
	$Pound.pitch_scale = randf_range(0.96, 1.04)
	$Pound.play()
	if killed:
		$"../WeaponView/Kill".play()
	elif hurt:
		$"../WeaponView/Hit".play()
	BulletEffects.shockwave(self, center, _player.abilities.avatar_tuning.pound_radius, 1.0)
	_shake_everyone(center)


## Whoever looks at this screen feels it, more the nearer they are.
func _shake_everyone(center: Vector3) -> void:
	var here := get_tree().get_first_node_in_group(&"local_player") as Player
	if here == null:
		here = _player
	var near := 1.0 - clampf(center.distance_to(here.global_position) / SHAKE_REACH, 0.0, 1.0)
	if near <= 0.0:
		return
	var view := here.get_node(^"PlayerView") as PlayerView
	view.knock(deg_to_rad(4.0 * near) * (1.0 if randf() < 0.5 else -1.0))
	(view.get_node(^"Camera3D/WeaponView") as WeaponView).motion.bump(0.9 * near)


## Opens the view over a few frames, because all at once looks like a cut.
func _widen(degrees: float) -> void:
	if GameSettings.is_on(GameSettings.SPEED_VIEW):
		_widening = maxf(_widening, degrees)


func _keep_widening(delta: float) -> void:
	var step := minf(_widening, WIDEN_SPEED * delta)
	_widening -= step
	if step > 0.0:
		_camera.fov = minf(_camera.fov + step, _view.base_view() + _view.tuning.speed_fov_bonus + 12.0)
