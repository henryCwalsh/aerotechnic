class_name SniperView
extends Node3D
## The sniper rifle in the hands: recoil, the bolt, the empty case and its
## sounds. The magazine follows ReloadMotion, and the picture through the scope
## is ScopeOverlay. Only reads the simulation and never changes it.

## Middle of the barrel, how high the scope sits and the bolt knob, as in art/sniper.py.
const BORE: Vector3 = Vector3(0.0, 0.082, 0.0)
const SCOPE_BACK: Vector3 = Vector3(0.0, 0.150, 0.090)
const KNOB: Vector3 = Vector3(0.056, 0.050, 0.006)
const PORT: Vector3 = Vector3(0.016, 0.094, -0.085)
## Where the rifle is held, in camera space, with the eye right behind the scope.
const AT_EYE: Vector3 = Vector3(0.0, 0.0, -0.055) - SCOPE_BACK
const BOLT_LIFT: float = deg_to_rad(62.0)
const BOLT_TRAVEL: float = 0.082
## Seconds after a shot before the right hand goes to the bolt, and how long it
## takes. Together they fit in the wait between two shots.
const BOLT_DELAY: float = 0.14
const BOLT_TIME: float = 0.92
const CASE_TIME: float = 0.8
const GRAVITY: float = 9.8

## In the hands right now, even if the scope hides it.
var shown: bool = false
## 0 to 1: the right hand is on the bolt knob.
var bolt_grab: float = 0.0

var _recoil: float = 0.0
var _since_shot: float = 10.0
## 0 to 1, turned up and pulled back.
var _lift: float = 0.0
var _pull: float = 0.0
var _was_open: bool = false
## There is a fired case in the chamber.
var _spent: bool = false
var _case_time: float = CASE_TIME
var _case_speed: Vector3 = Vector3.ZERO

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _weapon: WeaponView = get_parent()
@onready var _sword: SwordView = $"../Sword"
@onready var _bolt: Node3D = $Model/Bolt
@onready var _magazine: Node3D = $Model/Magazine
@onready var _trigger: Node3D = $Model/Trigger
@onready var _case: Node3D = $Model/Case
@onready var _muzzle: Marker3D = $Muzzle


func _ready() -> void:
	_case.top_level = true
	_case.visible = false


func fire(shot: ShotResult) -> void:
	_recoil = 1.0
	_since_shot = 0.0
	_spent = true
	$Shot.pitch_scale = randf_range(0.97, 1.03)
	$Shot.play()
	BulletEffects.show(self, _muzzle.global_position, shot)
	if not _view.in_scope():
		_weapon.effects.flash(_muzzle, 1.5)
	_view.knock(deg_to_rad(0.8) * (1.0 if randf() < 0.5 else -1.0))


## Called by WeaponView every frame, after ReloadMotion.
func pose(delta: float) -> void:
	var data := _player.weapons.data
	shown = data.kit == WeaponHolder.Kit.SNIPER and not _sword.visible and not _weapon.core.weapon_hidden
	visible = shown and not _view.in_scope()
	_since_shot += delta
	_recoil = lerpf(_recoil, 0.0, 1.0 - exp(-9.0 * delta))
	var reload := _weapon.reload
	var work := reload.bolt_work
	if shown and not reload.active:
		work = (_since_shot - BOLT_DELAY) / BOLT_TIME
	_work_bolt(work)
	_magazine.position = reload.magazine
	_trigger.position.z = 0.004 * clampf(1.0 - _since_shot * 6.0, 0.0, 1.0)
	# The rifle rolls towards the hand on the bolt and gives a little.
	var busy := bolt_grab * (1.0 - 0.7 * _view.aim)
	position = Vector3(-0.012 * busy, 0.018 * _recoil + 0.012 * busy, 0.13 * _recoil + 0.012 * _pull * busy)
	rotation = Vector3(deg_to_rad(7.0 * _recoil + 3.0 * busy), deg_to_rad(2.5 * busy), deg_to_rad(9.0 * busy + 3.0 * _lift * busy))
	_move_case(delta)


## share goes from 0 to 1: hand to the knob, up, back, forward, down, hand away.
func _work_bolt(share: float) -> void:
	bolt_grab = 0.0
	_lift = 0.0
	_pull = 0.0
	if share > 0.0 and share < 1.0:
		bolt_grab = smoothstep(0.0, 0.18, share) * (1.0 - smoothstep(0.82, 1.0, share))
		_lift = smoothstep(0.18, 0.31, share) * (1.0 - smoothstep(0.69, 0.81, share))
		_pull = smoothstep(0.31, 0.48, share) * (1.0 - smoothstep(0.54, 0.69, share))
	_bolt.transform = _bolt_place(_lift)
	var open := share > 0.22 and share < 0.60
	if open and not _was_open:
		$BoltOpen.play()
	elif _was_open and not open and shown and share >= 0.60:
		$BoltClose.play()
	_was_open = open
	if _spent and _pull > 0.9:
		_throw_case()


## The bolt's place, turned this far around the barrel.
func _bolt_place(lift: float) -> Transform3D:
	var turn := Basis(Vector3.BACK, BOLT_LIFT * lift)
	return Transform3D(turn, BORE - turn * BORE + Vector3.BACK * BOLT_TRAVEL * _pull)


## Where the right hand is while it holds the knob. It rolls less than the handle.
func on_knob(hand: Transform3D) -> Transform3D:
	var turn := Basis(Vector3.BACK, BOLT_LIFT * 0.4 * _lift)
	return Transform3D(turn, _bolt_place(_lift) * KNOB - turn * KNOB) * hand


func _throw_case() -> void:
	_spent = false
	_case_time = 0.0
	var model := ($Model as Node3D).global_transform
	_case.global_transform = model.translated_local(PORT)
	_case_speed = _player.motor.data.velocity + model.basis * Vector3(randf_range(1.5, 1.9), randf_range(1.3, 1.7), randf_range(0.5, 0.9))


func _move_case(delta: float) -> void:
	_case_time += delta
	_case.visible = visible and _case_time < CASE_TIME
	if not _case.visible:
		return
	_case_speed.y -= GRAVITY * delta
	_case.global_position += _case_speed * delta
	_case.rotate_object_local(Vector3(0.3, 0.9, 0.2).normalized(), 17.0 * delta)
