class_name WeaponView
extends Node3D
## Placeholder weapon models and sounds.
## Only reacts to signals and never changes the simulation.

const REST: Vector3 = Vector3(0.24, -0.22, -0.45)
## Sword poses as [position, rotation in degrees].
const SWORD_REST: Array[Vector3] = [Vector3.ZERO, Vector3(-35, 0, 12)]
const SWORD_BLOCK: Array[Vector3] = [Vector3(0.12, 0.02, -0.12), Vector3(-10, 0, 72)]
const SWORD_RAISED: Array[Vector3] = [Vector3(0.12, 0.16, 0.0), Vector3(-15, 0, -40)]
const SWORD_FOLLOW: Array[Vector3] = [Vector3(-0.3, -0.12, -0.2), Vector3(-75, 0, 95)]

var _kick: float = 0.0
var _lowered: float = 0.0

@onready var _player: Player = owner
@onready var _gun: Node3D = $Gun
@onready var _sword: Node3D = $Sword
@onready var _muzzle: Marker3D = $Gun/Muzzle


func _ready() -> void:
	# The player sets up its components after its children are ready.
	await _player.ready
	var weapons := _player.weapons
	weapons.fired.connect(_on_fired)
	weapons.reload_started.connect($ReloadStart.play)
	weapons.reload_finished.connect($ReloadEnd.play)
	weapons.kit_swapped.connect(func(_kit: int) -> void: $Swap.play())
	weapons.swung.connect($Swing.play)
	weapons.melee_hit.connect(_on_melee_hit)
	weapons.bullet_blocked.connect(_on_bullet_blocked)
	weapons.block_broken.connect($BlockBreak.play)
	_player.health.damaged.connect(func(_amount: float) -> void: $Hurt.play())


func _process(delta: float) -> void:
	if _player.weapons.data == null:
		return
	var data := _player.weapons.data
	_gun.visible = data.kit == WeaponHolder.Kit.GUN and _player.weapons.rifle is not Shotgun
	_sword.visible = data.kit == WeaponHolder.Kit.SWORD
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-18.0 * delta))
	var busy := data.reload_ticks > 0 or data.swap_ticks > 0
	_lowered = lerpf(_lowered, 1.0 if busy else 0.0, 1.0 - exp(-14.0 * delta))
	position = REST + Vector3(0.0, -0.14 * _lowered, 0.07 * _kick)
	rotation.x = deg_to_rad(3.0 * _kick - 28.0 * _lowered)
	_pose_sword(data, delta)


func _pose_sword(data: WeaponData, delta: float) -> void:
	var tuning := _player.weapons.sword.tuning
	var pose := SWORD_REST
	var speed := 16.0
	if data.blocking:
		pose = SWORD_BLOCK
		speed = 30.0
	elif data.swing_tick > 0:
		var time := data.swing_tick * Ticks.DELTA
		if time <= tuning.windup_time:
			pose = SWORD_RAISED
			speed = 35.0
		elif time <= tuning.windup_time + tuning.active_time + 0.08:
			pose = SWORD_FOLLOW
			speed = 28.0
	var blend := 1.0 - exp(-speed * delta)
	_sword.position = _sword.position.lerp(pose[0], blend)
	_sword.rotation_degrees = _sword.rotation_degrees.lerp(pose[1], blend)


func _on_fired(shot: ShotResult) -> void:
	_kick = 1.0
	$Shot.pitch_scale = randf_range(0.96, 1.04)
	$Shot.play()
	if shot.damage > 0.0:
		($Kill if shot.killed else $Hit).play()
	BulletEffects.show(self, _muzzle.global_position, shot)


func _on_melee_hit(hit: MeleeHit) -> void:
	$SwordHit.play()
	if hit.killed:
		$Kill.play()


func _on_bullet_blocked() -> void:
	_kick = 1.0
	$Block.pitch_scale = randf_range(0.94, 1.06)
	$Block.play()
