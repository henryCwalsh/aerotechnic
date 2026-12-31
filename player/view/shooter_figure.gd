class_name ShooterFigure
extends Node3D
## You, as the bullet camera sees you when it looks back: a body that stands
## still and aims. Only for show.

const ARMS: PackedScene = preload("res://models/arms.tscn")
## Where the weapon is, seen from the eye.
const HELD: Vector3 = Vector3(0.2, -0.22, -0.42)

var _body: BodyModel = BodyModel.new()
var _arms: Node3D = ARMS.instantiate() as Node3D


## weapon is what you see in your hands. A copy of it is held here.
static func stand(parent: Node3D, player: Player, way: Vector3, weapon: Node3D, grip: StringName) -> ShooterFigure:
	var figure := ShooterFigure.new()
	figure.top_level = true
	parent.add_child(figure)
	figure._pose(player, way, weapon, grip)
	return figure


func _pose(player: Player, way: Vector3, weapon: Node3D, grip: StringName) -> void:
	add_child(_body)
	add_child(_arms)
	WorldLook.apply(_arms)
	_body.wear(_arms)
	var move := player.motor.data
	global_position = move.position
	rotation.y = atan2(-way.x, -way.z)
	# Long enough for every part to be where it belongs.
	for i: int in 30:
		_body.animate(0.05, Vector3.ZERO, move.body_height, true, false, asin(clampf(way.y, -1.0, 1.0)))
	_body.paint(Net.color_of(Net.match_.local_id) if Net.is_online() else Color(0.62, 0.64, 0.68), 0.0)
	var flat := Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
	var eye := Transform3D(Basis.looking_at(way, flat), global_position + Vector3.UP * (_body.height - 0.17))
	var held := weapon.duplicate() as Node3D
	add_child(held)
	WorldLook.apply(held)
	held.global_transform = eye * Transform3D(Basis.IDENTITY, HELD)
	held.show()
	var ends: Array[Vector3] = []
	for side: String in ["right", "left"]:
		var arm := _arms.get_node("%sRig/Skeleton3D" % side.capitalize()) as Skeleton3D
		var pose := load("res://models/arm_poses/%s_%s.tres" % [grip, side]) as ArmPose
		ArmView.close_hand(arm, pose, grip)
		var elbow := eye * Vector3(0.32 if side == "right" else -0.18, -0.55, 0.02)
		ends.append(ArmView.forearm_end(arm, ArmView.place_arm(arm, held.global_transform * pose.hand, elbow)))
	_body.reach(ends[0], ends[1])
