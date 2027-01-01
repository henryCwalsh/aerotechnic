class_name ShooterFigure
extends Node3D
## You, as the bullet camera sees you when it looks back: a body that stands
## still, aims and fires. Only for show.

const ARMS: PackedScene = preload("res://models/arms.tscn")

var _body: BodyModel = BodyModel.new()
var _arms: Node3D = ARMS.instantiate() as Node3D
var _held: Node3D
var _effects: GunEffects = GunEffects.new()
var _grip: StringName
var _poses: Array[ArmPose] = []
## Where the weapon is before it kicks.
var _rest: Transform3D


## weapon is what you see in your hands. A copy of it is held here, with the end
## of its stock at the shoulder.
static func stand(parent: Node3D, player: Player, way: Vector3, weapon: Node3D, grip: StringName, stock: Vector3) -> ShooterFigure:
	var figure := ShooterFigure.new()
	figure.top_level = true
	parent.add_child(figure)
	figure._pose(player, way, weapon, grip, stock)
	return figure


func _pose(player: Player, way: Vector3, weapon: Node3D, grip: StringName, stock: Vector3) -> void:
	add_child(_body)
	add_child(_arms)
	WorldLook.apply(_arms)
	_body.wear(_arms)
	var move := player.motor.data
	global_position = move.position
	rotation.y = atan2(-way.x, -way.z)
	_body.stance = 1.0
	_body.aiming = 1.0
	# Long enough for every part to be where it belongs.
	for i: int in 30:
		_body.animate(0.05, Vector3.ZERO, move.body_height, true, false, asin(clampf(way.y, -1.0, 1.0)))
	_body.paint(Net.color_of(Net.match_.local_id) if Net.is_online() else Color(0.62, 0.64, 0.68), 0.0)
	var flat := Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
	_held = weapon.duplicate() as Node3D
	add_child(_held)
	WorldLook.apply(_held)
	_held.global_transform = Transform3D(Basis.looking_at(way, flat), _body.pocket())
	_held.show()
	# The stock at the shoulder, and close enough for both arms.
	_held.global_position += _body.pocket() - _held.to_global(stock)
	_grip = grip
	for side: String in ["right", "left"]:
		_poses.append(load("res://models/arm_poses/%s_%s.tres" % [grip, side]) as ArmPose)
	for i: int in 2:
		_held.global_position += _body.too_far(1 - 2 * i, _held.global_transform * _poses[i].hand.origin)
		ArmView.close_hand(_arm(i), _poses[i], grip)
	_rest = _held.global_transform
	kick(0.0)


func _arm(i: int) -> Skeleton3D:
	return _arms.get_node(^"RightRig/Skeleton3D" if i == 0 else ^"LeftRig/Skeleton3D") as Skeleton3D


## The weapon jumps back and up by this much, from 0 to 1, and both hands with it.
func kick(strength: float) -> void:
	_held.global_transform = _rest * Transform3D(Basis(Vector3.RIGHT, 0.10 * strength), Vector3(0.0, 0.012, 0.06) * strength)
	for i: int in 2:
		_body.hold(_arm(i), 1 - 2 * i, _held.global_transform * _poses[i].hand, _body.elbow_way(1 - 2 * i, 0.45 if i == 0 else 0.1))


## Fire at the muzzle, for so many seconds.
func flash(muzzle: Vector3, seconds: float) -> void:
	var place := Marker3D.new()
	_held.add_child(place)
	place.position = muzzle
	add_child(_effects)
	_effects.flash(place, 1.9, seconds)


## A point of the weapon at rest, in the world.
func on_weapon(place: Vector3) -> Vector3:
	return _rest * place
