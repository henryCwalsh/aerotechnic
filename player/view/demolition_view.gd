class_name DemolitionView
extends Node3D
## Shotgun, satchel, wall kick and explosion effects.
## Only reads the simulation and never changes it.

## Seconds after a shot before the pump is worked, and how long that takes.
const PUMP_DELAY: float = 0.32
const PUMP_TIME: float = 0.26
const PUMP_TRAVEL: float = 0.09
## The pump model sits where the hand was fitted; it rests further forward.
const PUMP_REST: float = -0.045
const SHELL_TIME: float = 0.7
const KICK_TIME: float = 0.28
const BLAST_TIME: float = 0.35

var _recoil: float = 0.0
var _wind: float = 0.0
var _since_shot: float = 10.0
var _pumped: bool = true
var _shell_time: float = SHELL_TIME
var _reload_pumped: bool = false
var _kick_time_left: float = 0.0
var _kick_normal: Vector3 = Vector3.BACK

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _camera: Camera3D = get_parent()
@onready var _shotgun: Node3D = $"../WeaponView/Shotgun"
@onready var _sword: SwordView = $"../WeaponView/Sword"
@onready var _reload: ReloadMotion = ($"../WeaponView" as WeaponView).reload
@onready var _pump: Node3D = $"../WeaponView/Shotgun/Model/Pump"
@onready var _shell: Node3D = $"../WeaponView/Shotgun/Model/Shell"
@onready var _trigger: Node3D = $"../WeaponView/Shotgun/Model/Trigger"
@onready var _muzzle: Marker3D = $"../WeaponView/Shotgun/Muzzle"
@onready var _satchel: Node3D = $Satchel
@onready var _light: MeshInstance3D = $Satchel/Light
@onready var _boot: Node3D = $Boot


func _ready() -> void:
	WorldLook.apply(_satchel)
	_boot.add_child(_kicking_leg())
	await _player.ready
	var wind := $Wind.stream as AudioStreamWAV
	wind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wind.loop_end = roundi(wind.get_length() * wind.mix_rate)
	_player.weapons.volley_fired.connect(_on_volley_fired)
	_player.weapons.push_fired.connect(_shake.bind(1.5, 5.0))
	var abilities := _player.abilities
	abilities.satchel_thrown.connect($Throw.play)
	abilities.satchel_stuck.connect($Stick.play)
	abilities.satchel_exploded.connect(_on_satchel_exploded)
	abilities.hopped.connect(_on_hopped)
	abilities.wall_kicked.connect(_on_wall_kicked)


func _process(delta: float) -> void:
	if _player.weapons.data == null:
		return
	_pose_shotgun(delta)
	_pose_boot(delta)
	_pose_satchel()
	if not _view.is_remote:
		_blow_wind(delta)


## Rushing air that gets louder and higher the faster you go.
func _blow_wind(delta: float) -> void:
	var speed := _player.motor.data.velocity.length() if _player.abilities.mobility.satchels else 0.0
	var wanted := clampf(inverse_lerp(9.0, _player.abilities.blast_tuning.speed_cap(), speed), 0.0, 1.0)
	_wind = lerpf(_wind, wanted, 1.0 - exp(-8.0 * delta))
	if (_wind > 0.02) != $Wind.playing:
		$Wind.playing = _wind > 0.02
	$Wind.volume_db = linear_to_db(maxf(0.001, _wind * 0.45))
	$Wind.pitch_scale = 0.8 + 0.6 * _wind


func _pose_shotgun(delta: float) -> void:
	_shotgun.visible = (_player.weapons.data.kit == WeaponHolder.Kit.GUN
			and _player.weapons.rifle is Shotgun and not _sword.visible)
	_since_shot += delta
	# Comes back slower than the rifle does, which is most of what makes it heavy.
	_recoil = lerpf(_recoil, 0.0, 1.0 - exp(-7.0 * delta))
	var pumping := clampf((_since_shot - PUMP_DELAY) / PUMP_TIME, 0.0, 1.0)
	var pull := sin(pumping * PI)
	if pumping > 0.0 and not _pumped:
		_pumped = true
		$Pump.play()
	_pump.position.z = PUMP_REST + PUMP_TRAVEL * maxf(pull, _reload.pump)
	if _reload.pump > 0.0 and not _reload_pumped:
		$Pump.play()
	_reload_pumped = _reload.pump > 0.0
	_trigger.position.z = 0.004 * clampf(1.0 - _since_shot * 6.0, 0.0, 1.0)
	_throw_shell(pumping, delta)
	_shotgun.position = Vector3(0.0, 0.03 * _recoil - 0.02 * pull, 0.2 * _recoil)
	_shotgun.rotation = Vector3(deg_to_rad(16.0 * _recoil), 0.0, deg_to_rad(-9.0 * pull))


## The empty shell leaves the port when the pump is all the way back.
func _throw_shell(pumping: float, delta: float) -> void:
	if pumping >= 0.5 and _shell_time < 0.0:
		_shell_time = 0.0
	if _shell_time >= 0.0:
		_shell_time += delta
	if _reload.active:
		_shell.visible = _reload.shell_shown
		_shell.transform = _reload.shell
		_shell_time = SHELL_TIME
		return
	_shell.visible = _shell_time >= 0.0 and _shell_time < SHELL_TIME
	if _shell.visible:
		var t := _shell_time
		_shell.position = Vector3(0.03 + 1.5 * t, 0.077 + 1.1 * t - 4.9 * t * t, -0.09 + 0.5 * t)
		_shell.rotation = Vector3(9.0 * t, -14.0 * t, 3.0 * t)


## A boot swings out at the wall and back.
func _pose_boot(delta: float) -> void:
	_kick_time_left = maxf(0.0, _kick_time_left - delta)
	_boot.visible = _kick_time_left > 0.0
	if not _boot.visible:
		return
	var reach := sin((1.0 - _kick_time_left / KICK_TIME) * PI)
	var hip := _view.global_position + Vector3.DOWN * 0.75
	var foot := hip - _kick_normal * (0.25 + 0.6 * reach)
	_boot.look_at_from_position(foot, foot - _kick_normal, Vector3.UP)


## The lower leg of the body that others see, sole first.
func _kicking_leg() -> Node3D:
	var leg := BodyModel.MODEL.instantiate() as Node3D
	for part: Node3D in leg.get_children():
		part.visible = part.name in [&"Shin", &"Foot"]
	(leg.get_node(^"Shin") as Node3D).position.y = BodyModel.SHIN
	leg.rotation.x = PI / 2
	return leg


func _pose_satchel() -> void:
	var data := _player.abilities.data
	_satchel.visible = data.satchel_stage != Satchel.Stage.NONE
	if not _satchel.visible:
		return
	var at := data.satchel_position
	if data.satchel_stage == Satchel.Stage.FLYING:
		# Physics runs 60 times a second, so guess the part in between.
		at += data.satchel_velocity * Ticks.DELTA * (Engine.get_physics_interpolation_fraction() - 1.0)
		_satchel.global_basis = Basis.from_euler(Vector3(data.satchel_ticks * 0.3, data.satchel_ticks * 0.17, 0.0))
	else:
		_satchel.global_basis = Basis(Quaternion(Vector3.UP, data.satchel_normal))
	_satchel.global_position = at
	_light.visible = fmod(data.satchel_ticks * Ticks.DELTA, 0.4) < 0.2


func _on_volley_fired(shots: Array[ShotResult]) -> void:
	_recoil = 1.0
	_since_shot = 0.0
	_pumped = false
	_shell_time = -1.0
	$Shotgun.pitch_scale = randf_range(0.95, 1.03)
	$Shotgun.play()
	_shake(1.2, 3.0)
	($"../WeaponView" as WeaponView).effects.flash(_muzzle, 1.7)
	for shot: ShotResult in shots:
		BulletEffects.show(self, _muzzle.global_position, shot)
	if shots.any(func(shot: ShotResult) -> bool: return shot.damage > 0.0):
		($"../WeaponView" as WeaponView).play_hit(shots.any(func(shot: ShotResult) -> bool: return shot.killed),
				shots.any(func(shot: ShotResult) -> bool: return shot.headshot))


func _on_hopped() -> void:
	$Hop.play()
	_shake(0.0, 6.0)


func _on_wall_kicked(normal: Vector3) -> void:
	_kick_normal = normal
	_kick_time_left = KICK_TIME
	$Kick.pitch_scale = randf_range(0.94, 1.06)
	$Kick.play()
	# The view tips away from the wall, then settles.
	_view.knock(-deg_to_rad(7.0) * _view.global_basis.x.dot(normal))
	_widen(5.0)


func _on_satchel_exploded(center: Vector3, hurt: bool, killed: bool) -> void:
	$Blast.pitch_scale = randf_range(0.95, 1.05)
	$Blast.play()
	if killed:
		$"../WeaponView/Kill".play()
	elif hurt:
		$"../WeaponView/Hit".play()
	var near := 1.0 - clampf(center.distance_to(_view.global_position) / 15.0, 0.0, 1.0)
	_shake(5.0 * near, 9.0 * near)
	_show_blast(center)


## Rolls and widens the view for a moment; the player view settles it again.
## It never moves where you aim.
func _shake(roll_degrees: float, widen: float) -> void:
	_view.knock(deg_to_rad(roll_degrees) * (1.0 if randf() < 0.5 else -1.0))
	_widen(widen)


func _widen(degrees: float) -> void:
	_camera.fov = minf(_camera.fov + degrees, _view.tuning.field_of_view + _view.tuning.speed_fov_bonus + 12.0)


func _show_blast(center: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.62, 0.2, 0.55)
	var ball := SphereMesh.new()
	ball.material = material
	var blast := MeshInstance3D.new()
	blast.mesh = ball
	blast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blast.top_level = true
	add_child(blast)
	blast.global_position = center
	blast.scale = Vector3.ONE * 0.5
	var full := Vector3.ONE * _player.abilities.blast_tuning.blast_radius * 2.0
	var tween := blast.create_tween().set_parallel()
	tween.tween_property(blast, ^"scale", full, BLAST_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(material, ^"albedo_color", Color(0.5, 0.2, 0.1, 0.0), BLAST_TIME)
	tween.chain().tween_callback(blast.queue_free)
