class_name AbilityView
extends Node3D
## Placeholder harpoon, launcher and cable, and ability sounds.
## Only reads the simulation and never changes it.

## The harpoon flies along the crosshair, so its drawn path starts at the
## launcher and joins the real one over this distance.
const JOIN_DISTANCE: float = 9.0
## Keeps the shaft visible when the hook is in the middle of an enemy.
const ENEMY_DEPTH: float = 0.3

## Moves the launcher clear of the blade during a cut.
const DIP: Vector3 = Vector3(-0.08, -0.34, 0.1)

var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO

@onready var _player: Player = owner
@onready var _rope: MeshInstance3D = $Rope
@onready var _launcher: Node3D = $Launcher
@onready var _launcher_rest: Vector3 = _launcher.position
@onready var _weapon: WeaponView = $"../WeaponView"
@onready var _sword: SwordView = $"../WeaponView/Sword"
@onready var _muzzle: Marker3D = $Launcher/Muzzle
@onready var _mouth: Marker3D = $Launcher/Mouth
@onready var _harpoon: Node3D = $Harpoon
@onready var _tail: Marker3D = $Harpoon/Tail


func _ready() -> void:
	await _player.ready
	_player.abilities.dashed.connect($Dash.play)
	_player.abilities.grapple_fired.connect($Grapple.play)
	_player.abilities.grapple_hit.connect($HarpoonHit.play)
	_player.abilities.grapple_missed.connect($GrappleMiss.play)
	_player.abilities.grapple_ready.connect(_on_grapple_ready)
	_player.abilities.blinked.connect($Blink.play)
	_player.abilities.blink_failed.connect($GrappleMiss.play)
	# The jet sound is made to repeat without a gap.
	var jet := $Hover.stream as AudioStreamWAV
	jet.loop_mode = AudioStreamWAV.LOOP_FORWARD
	jet.loop_end = roundi(jet.get_length() * jet.mix_rate)


func _on_grapple_ready() -> void:
	if _player.weapons.data.kit == WeaponHolder.Kit.SWORD:
		$GrappleReady.play()


## The harpoon only moves in the fixed tick, so frames blend between two ticks.
func _physics_process(_delta: float) -> void:
	if _player.motor == null:
		return
	var data := _player.abilities.data
	_from = _to
	_to = data.harpoon_position
	if data.harpoon == AbilityData.Harpoon.STOWED or data.harpoon_ticks <= 1:
		_from = _player.motor.eye_position()
	if data.harpoon in [AbilityData.Harpoon.STUCK, AbilityData.Harpoon.PULLING]:
		_to = data.grapple_point
		if data.grapple_enemy != 0:
			_to -= data.harpoon_direction * ENEMY_DEPTH


func _process(_delta: float) -> void:
	if _player.motor == null:
		return
	var hovering := _player.motor.data.state == MovementMotor.StateId.HOVER
	if hovering != $Hover.playing:
		$Hover.playing = hovering
	var data := _player.abilities.data
	_launcher.visible = _player.weapons.data.kit == WeaponHolder.Kit.SWORD and _player.abilities.mobility.grapple
	_launcher.position = _launcher_rest + DIP * _sword.left_arm_busy + _weapon.motion.offset
	_rope.visible = data.harpoon != AbilityData.Harpoon.STOWED
	_harpoon.visible = _launcher.visible or _rope.visible
	if not _rope.visible:
		_harpoon.global_transform = _muzzle.global_transform
		return
	var tip := _from.lerp(_to, Engine.get_physics_interpolation_fraction())
	if data.harpoon in [AbilityData.Harpoon.FLYING, AbilityData.Harpoon.REELING]:
		var share := clampf(tip.distance_to(global_position) / JOIN_DISTANCE, 0.0, 1.0)
		tip += (_muzzle.global_position - global_position) * (1.0 - share)
	_harpoon.look_at_from_position(tip, tip + data.harpoon_direction, _up_for(data.harpoon_direction))
	var hand := _mouth.global_position
	var end := _tail.global_position
	var length := maxf(hand.distance_to(end), 0.01)
	if length > 0.02:
		_rope.look_at_from_position((hand + end) * 0.5, end, _up_for((end - hand) / length))
	_rope.scale = Vector3(1.0, 1.0, length)


func _up_for(direction: Vector3) -> Vector3:
	return Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP
