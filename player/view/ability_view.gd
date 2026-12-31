class_name AbilityView
extends Node3D
## Harpoon, launcher and cable, and ability sounds.
## Only reads the simulation and never changes it.

## The harpoon flies along the crosshair, so its drawn path starts at the
## launcher and joins the real one over this distance.
const JOIN_DISTANCE: float = 9.0
## Keeps the shaft visible when the hook is in the middle of an enemy.
const ENEMY_DEPTH: float = 0.3

var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO

@onready var _player: Player = owner
@onready var _rope: MeshInstance3D = $Rope
@onready var _launcher: Node3D = $Launcher
@onready var _loaded: Node3D = $Launcher/Muzzle/Loaded
@onready var _arms: ArmView = $"../Arms"
@onready var _sword: SwordView = $"../WeaponView/Sword"
@onready var _climb: ClimbMotion = ($"../WeaponView" as WeaponView).climb
@onready var _sniper: SniperView = $"../WeaponView/Sniper"
@onready var _muzzle: Marker3D = $Launcher/Muzzle
@onready var _mouth: Marker3D = $Launcher/Mouth
@onready var _harpoon: Node3D = $Harpoon
@onready var _tail: Marker3D = $Harpoon/Tail


func _ready() -> void:
	process_priority = 11  # After the arms, which carry the launcher.
	WorldLook.apply($Harpoon)
	await _player.ready
	_player.abilities.dashed.connect($Dash.play)
	_player.abilities.grapple_fired.connect($Grapple.play)
	_player.abilities.grapple_hit.connect($HarpoonHit.play)
	_player.abilities.grapple_missed.connect($GrappleMiss.play)
	_player.abilities.grapple_ready.connect(_on_grapple_ready)
	_player.abilities.blinked.connect($Blink.play)
	_player.abilities.injecting.connect($Inject.play)
	_player.abilities.speed_shot_started.connect($SpeedShotOn.play)
	_player.abilities.speed_shot_ended.connect($SpeedShotOff.play)
	_player.abilities.bunny_hopped.connect(_on_bunny_hopped)
	_player.abilities.blink_failed.connect($GrappleMiss.play)
	_player.abilities.updrafted.connect(_on_updrafted)
	# The jet sound is made to repeat without a gap.
	var jet := $Hover.stream as AudioStreamWAV
	jet.loop_mode = AudioStreamWAV.LOOP_FORWARD
	jet.loop_end = roundi(jet.get_length() * jet.mix_rate)


## Rises with speed, so a good chain can be heard.
func _on_bunny_hopped() -> void:
	var tuning := _player.motor.tuning
	var speed := MovementMotor.flatten(_player.motor.data.velocity).length()
	$BunnyHop.pitch_scale = lerpf(1.15, 1.5, clampf(inverse_lerp(tuning.run_speed, tuning.bunny_hop_speed_cap, speed), 0.0, 1.0))
	$BunnyHop.play()


func _on_updrafted() -> void:
	BulletEffects.updraft(self, _player.global_position)


func _on_grapple_ready() -> void:
	if _player.abilities.can_grapple():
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
	if _climb.started:
		$Climb.pitch_scale = randf_range(0.94, 1.06)
		$Climb.play()
	var hovering := _player.motor.data.state == MovementMotor.StateId.HOVER
	if hovering != $Hover.playing:
		$Hover.playing = hovering
	var data := _player.abilities.data
	_launcher.visible = _player.abilities.mobility.grapple and _arms.visible and (_sword.visible or _sniper.visible
			or _player.abilities.moves_with_any_weapon())
	_launcher.global_transform = _arms.launcher_place
	_rope.visible = data.harpoon != AbilityData.Harpoon.STOWED
	_harpoon.visible = _rope.visible
	_loaded.visible = not _rope.visible
	if not _rope.visible:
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
