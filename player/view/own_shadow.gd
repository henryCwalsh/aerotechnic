class_name OwnShadow
extends Node3D
## Your own body, of which you only ever see the shadow. Others see you as a
## RemoteBody, and this stands the same way. Only reads the simulation.

const ARMS: PackedScene = preload("res://models/arms.tscn")
## What can be in the hands, under WeaponView.
const HELD: Array[NodePath] = [^"Gun/Model", ^"Shotgun/Model", ^"Sniper/Model", ^"Sword/Model", ^"Pen/Model"]

var _body: BodyModel = BodyModel.new()
var _arms: Node3D = ARMS.instantiate() as Node3D
## A copy of each weapon, in the order of HELD.
var _copies: Array[Node3D] = []
var _originals: Array[Node3D] = []

@onready var _player: Player = get_parent()
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _weapon: WeaponView = _player.get_node(^"PlayerView/Camera3D/WeaponView")
@onready var _own_arms: ArmView = _player.get_node(^"PlayerView/Camera3D/Arms")
@onready var _right: Skeleton3D = _arms.get_node(^"RightRig/Skeleton3D")
@onready var _left: Skeleton3D = _arms.get_node(^"LeftRig/Skeleton3D")


func _init() -> void:
	name = &"OwnShadow"


func _ready() -> void:
	top_level = true
	process_priority = 10  # After the arms and the weapon, like RemoteBody.
	add_child(_body)
	add_child(_arms)
	for place: NodePath in HELD:
		var model := _weapon.get_node(place) as Node3D
		var copy := model.duplicate(0) as Node3D
		add_child(copy)
		_originals.append(model)
		_copies.append(copy)
	WorldLook.apply(self)
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for arm: Skeleton3D in [_right, _left]:
		BodyModel.rest_fingers(arm, 0.0)


func _process(delta: float) -> void:
	visible = _player.health != null and _player.health.is_alive() and _player.get_node(^"PlayerView").visible
	if not visible or _player.motor == null:
		return
	var kit: int = _player.weapons.data.kit
	var has_gun := kit in BodyModel.STOCKS and not _weapon.core.weapon_hidden
	RemoteBody.follow(self, _body, _player, _view.aim if has_gun else 0.0, has_gun, delta)
	var right := (_own_arms.get_node(^"Model/RightRig/Skeleton3D") as Node3D).global_transform
	var left := (_own_arms.get_node(^"Model/LeftRig/Skeleton3D") as Node3D).global_transform
	var carries := has_gun or kit == WeaponHolder.Kit.SWORD and not _weapon.core.weapon_hidden
	if not carries:
		left = _body.idle_hand(-1)
	var move := RemoteBody.to_shoulder(_player, _view, _own_arms, _body) if has_gun else Vector3.ZERO
	for i: int in 3:
		move += _body.too_far(1, right.origin + move)
		if carries:
			move += _body.too_far(-1, left.origin + move)
	right.origin += move
	if carries:
		left.origin += move
	if _weapon.core.empty > 0.0:
		right = right.interpolate_with(_body.idle_hand(1), _weapon.core.empty)
	_body.hold(_right, 1, right, _body.elbow_way(1))
	_body.hold(_left, -1, left, _body.elbow_way(-1, 0.1 if has_gun else 0.45 if carries else 0.12))
	for i: int in HELD.size():
		_copies[i].visible = _is_held(i, kit)
		if _copies[i].visible:
			_copies[i].global_transform = _originals[i].global_transform.translated(move)


## Not by what is drawn: a scope hides the rifle behind it.
func _is_held(i: int, kit: int) -> bool:
	return not _weapon.core.weapon_hidden and kit == [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SHOTGUN,
			WeaponHolder.Kit.SNIPER, WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN][i]
