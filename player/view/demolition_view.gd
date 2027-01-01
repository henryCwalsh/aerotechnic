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
## Pulls a second the pump can do at most, just above its usual pace.
const PUMP_PACE: float = 14.0
const SHELL_TIME: float = 0.7
## How much harder the gun jumps with a Flint-Knock, and its flash.
const FLINT_RECOIL: float = 1.4
const FLINT_FLASH: float = 3.0
const FLINT_FLASH_TIME: float = 0.09
const KICK_TIME: float = 0.28
const BLAST_TIME: float = 0.55

var _recoil: float = 0.0
var _wind: float = 0.0
var _since_shot: float = 10.0
var _pumped: bool = true
## 0 to 1, how far back the pump is.
var _pull: float = 0.0
var _shell_time: float = SHELL_TIME
## The shell in hand when a shot cut the reload short falls down.
var _dropped: bool = false
var _drop_speed: Vector3 = Vector3.ZERO
var _was_loading: bool = false
## The next blast is a Flint-Knock.
var _is_flint: bool = false
var _kick_time_left: float = 0.0
var _kick_normal: Vector3 = Vector3.BACK

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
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
	_player.weapons.flint_fired.connect(func() -> void: _is_flint = true)
	_player.weapons.volley_fired.connect(_on_volley_fired)
	# That one went in, so there is nothing to fall.
	_player.weapons.reload_finished.connect(func() -> void: _was_loading = false)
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
	var mobility := _player.abilities.mobility
	var speed := _player.motor.data.velocity.length() if mobility.satchels or mobility.free_moves else 0.0
	var wanted := clampf(inverse_lerp(9.0, _player.abilities.blast_tuning.speed_cap(), speed), 0.0, 1.0)
	if mobility.free_moves:
		# Fast is normal here, so it starts later and stays quieter.
		wanted = clampf(inverse_lerp(14.0, 34.0, speed), 0.0, 1.0) * 0.6
		if _player.motor.data.state == MovementMotor.StateId.GLIDE:
			wanted = maxf(wanted, 0.22)
	_wind = lerpf(_wind, wanted, 1.0 - exp(-8.0 * delta))
	if (_wind > 0.02) != $Wind.playing:
		$Wind.playing = _wind > 0.02
	$Wind.volume_db = linear_to_db(maxf(0.001, _wind * 0.45))
	$Wind.pitch_scale = 0.8 + 0.6 * _wind


func _pose_shotgun(delta: float) -> void:
	_shotgun.visible = ($"../WeaponView" as WeaponView).holds_shotgun() and not _view.in_scope()
	if _reload.grab == 0.0:
		_since_shot += delta
	elif _since_shot < PUMP_DELAY + PUMP_TIME:
		# The hand is away with the shells. It pumps once it is back, unless the
		# empty one is out already.
		if _shell_time < 0.0:
			_since_shot = minf(_since_shot + delta, PUMP_DELAY)
			_pumped = false
		else:
			_since_shot = PUMP_DELAY + PUMP_TIME
	# Comes back slower than the rifle does, which is most of what makes it heavy.
	_recoil = lerpf(_recoil, 0.0, 1.0 - exp(-7.0 * delta))
	var pumping := clampf((_since_shot - PUMP_DELAY) / PUMP_TIME, 0.0, 1.0)
	_pull = move_toward(_pull, sin(pumping * PI), PUMP_PACE * delta)
	if pumping > 0.0 and not _pumped:
		_pumped = true
		$Pump.play()
	_pump.position.z = PUMP_REST + PUMP_TRAVEL * _pull
	_trigger.position.z = 0.004 * clampf(1.0 - _since_shot * 6.0, 0.0, 1.0)
	_throw_shell(pumping, delta)
	_shotgun.position = Vector3(0.0, 0.03 * _recoil - 0.02 * _pull, 0.2 * minf(_recoil, 1.0))
	_shotgun.rotation = Vector3(deg_to_rad(16.0 * _recoil), 0.0, deg_to_rad(-9.0 * _pull))


## The empty shell leaves the port when the pump is all the way back.
func _throw_shell(pumping: float, delta: float) -> void:
	if pumping >= 0.5 and _shell_time < 0.0:
		_shell_time = 0.0
	if _shell_time >= 0.0:
		_shell_time += delta
	if _reload.active:
		_shell.visible = _reload.shell_shown
		_shell.transform = _reload.shell
		_was_loading = _reload.shell_shown
		_dropped = false
		if _shell_time >= 0.0:
			_shell_time = SHELL_TIME
		return
	if _was_loading:
		_was_loading = false
		_dropped = true
		_drop_speed = _player.motor.data.velocity + Vector3.DOWN * 0.6
	if _shell_time >= 0.0 and _shell_time < SHELL_TIME:
		_dropped = false
	if _dropped:
		_drop_speed += Vector3.DOWN * 9.8 * delta
		_dropped = _drop_speed.y > -8.0  # Out of sight by then.
		_shell.visible = _dropped
		_shell.global_position += _drop_speed * delta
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
	var flint := _is_flint
	_is_flint = false
	_recoil = FLINT_RECOIL if flint else 1.0
	_since_shot = 0.0
	_pumped = false
	_shell_time = -1.0
	var sound := $Flint if flint else $Shotgun
	sound.pitch_scale = randf_range(0.95, 1.03)
	sound.play()
	if not _view.in_scope():
		($"../WeaponView" as WeaponView).effects.flash(_muzzle, FLINT_FLASH if flint else 1.7, FLINT_FLASH_TIME if flint else GunEffects.FLASH_TIME)
	for shot: ShotResult in shots:
		BulletEffects.show(self, _muzzle.global_position, shot)
	if shots.any(func(shot: ShotResult) -> bool: return shot.damage > 0.0):
		($"../WeaponView" as WeaponView).play_hit(shots.any(func(shot: ShotResult) -> bool: return shot.killed),
				shots.any(func(shot: ShotResult) -> bool: return shot.headshot))


func _on_hopped() -> void:
	$Hop.play()
	_view.open(6.0)


func _on_wall_kicked(normal: Vector3) -> void:
	_kick_normal = normal
	_kick_time_left = KICK_TIME
	$Kick.pitch_scale = randf_range(0.94, 1.06)
	$Kick.play()
	# The view tips away from the wall, then settles.
	_view.knock(-deg_to_rad(4.0) * _view.global_basis.x.dot(normal))
	_view.open(5.0)


func _on_satchel_exploded(center: Vector3, hurt: bool, killed: bool) -> void:
	$Blast.pitch_scale = randf_range(0.95, 1.05)
	$Blast.play()
	if killed:
		$"../WeaponView/Kill".play()
	elif hurt:
		$"../WeaponView/Hit".play()
	_show_blast(center)


func _show_blast(center: Vector3) -> void:
	BulletEffects.explode(self, center, _player.abilities.blast_tuning.blast_radius, BLAST_TIME)
