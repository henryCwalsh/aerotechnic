class_name ShooterFigure
extends Node3D
## You, as the bullet camera sees you when it looks back: a body that stands
## still and aims. Only for show.

const ARMS: PackedScene = preload("res://models/arms.tscn")

var _body: BodyModel = BodyModel.new()
var _arms: Node3D = ARMS.instantiate() as Node3D


## weapon is what you see in your hands. A copy of it is held here, with the end
## of its stock at the shoulder.
static func stand(parent: Node3D, player: Player, way: Vector3, weapon: Node3D, grip: StringName, kit: int) -> ShooterFigure:
	var figure := ShooterFigure.new()
	figure.top_level = true
	parent.add_child(figure)
	figure._pose(player, way, weapon, grip, kit)
	return figure


func _pose(player: Player, way: Vector3, weapon: Node3D, grip: StringName, kit: int) -> void:
	add_child(_body)
	add_child(_arms)
	WorldLook.apply(_arms)
	_body.wear(_arms)
	var move := player.motor.data
	global_position = move.position
	rotation.y = atan2(-way.x, -way.z)
	_body.stance = 0.0 if kit == WeaponHolder.Kit.UZIS else 1.0
	_body.aiming = 1.0
	# Long enough for every part to be where it belongs.
	for i: int in 30:
		_body.animate(0.05, Vector3.ZERO, move.body_height, true, false, asin(clampf(way.y, -1.0, 1.0)))
	_body.paint(Net.color_of(Net.match_.local_id) if Net.is_online() else Color(0.62, 0.64, 0.68), 0.0)
	var flat := Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
	var held := weapon.duplicate() as Node3D
	add_child(held)
	WorldLook.apply(held)
	held.global_transform = Transform3D(Basis.looking_at(way, flat), _body.pocket())
	held.show()
	# The stock at the shoulder, and close enough for both arms.
	held.global_position += _body.pocket() - held.to_global(BodyModel.stock_of(kit, 1.0))
	var poses: Array[ArmPose] = []
	for side: String in ["right", "left"]:
		poses.append(load("res://models/arm_poses/%s_%s.tres" % [grip, side]) as ArmPose)
	var grips: Array[StringName] = [grip, grip]
	if NewGunsView.has(kit):
		poses[1] = NewGunsView.left_pose(kit)
		grips[1] = NewGunsView.left_shape(kit)
	var left := held
	if kit == WeaponHolder.Kit.UZIS:
		left = held.duplicate() as Node3D
		held.add_child(left)
		left.transform = Transform3D(Basis.IDENTITY, Vector3.LEFT * NewGunsView.PAIR_APART_REMOTE)
	for i: int in 2:
		held.global_position += _body.too_far(1 - 2 * i, (held if i == 0 else left).global_transform * poses[i].hand.origin)
	for i: int in 2:
		var arm := _arms.get_node(^"RightRig/Skeleton3D" if i == 0 else ^"LeftRig/Skeleton3D") as Skeleton3D
		ArmView.close_hand(arm, poses[i], grips[i])
		_body.hold(arm, 1 - 2 * i, (held if i == 0 else left).global_transform * poses[i].hand, _body.elbow_way(1 - 2 * i, 0.45 if i == 0 else 0.1), NewGunsView.has(kit))
