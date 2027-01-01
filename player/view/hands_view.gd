class_name HandsView
extends Node3D
## A weapon that says by itself where both hands go and what the fingers do. The
## arms only follow it, see ArmView. Everything here is in the space of this
## node, which is a child of WeaponView, so the hands stay with the weapon
## wherever the body's movement takes it.

## The middle of the palm in the space of the hand model.
const PALM: Vector3 = Vector3(0.0, -0.012, -0.075)
const FIST: ArmPose = preload("res://models/arm_poses/fist_left.tres")

var right: Transform3D
var left: Transform3D
var right_elbow: Vector3
var left_elbow: Vector3
## 0 to 1: how far the right hand is open, and how hard it holds on.
var let_go: float = 0.0
var tight: float = 0.0
## The left hand only hangs there, out of sight, or swings along on a body.
var left_hangs: bool = true


## Puts the fingers of both hands around it. Called by ArmView every frame.
func close_fingers(_right: HandFingers, left_fingers: HandFingers) -> void:
	left_fingers.start(FIST, &"fist")


## Ready for the left hand hanging beside the body.
func _hang_left() -> void:
	left = ArmView.HANGING
	left.origin -= WeaponView.REST
	left_elbow = ArmView.HANGING_ELBOW - WeaponView.REST


## A hand from [wrist, way out of the palm, way of the fingers, elbow], all in
## camera space.
static func hand_at(key: Array) -> Transform3D:
	var up := -(key[1] as Vector3).normalized()
	var fingers: Vector3 = key[2]
	var back := -(fingers - up * fingers.dot(up)).normalized()
	return Transform3D(Basis(up.cross(back), up, back), (key[0] as Vector3) - WeaponView.REST)


static func elbow_at(key: Array) -> Vector3:
	return (key[3] as Vector3) - WeaponView.REST


## Somewhere between two of them.
func _between(from: Array, to: Array, share: float) -> void:
	right = hand_at(from).interpolate_with(hand_at(to), share)
	right_elbow = elbow_at(from).lerp(elbow_at(to), share)


static func _play(sound: Node, pitch: float = 1.0) -> void:
	sound.set(&"pitch_scale", pitch * randf_range(0.96, 1.04))
	sound.call(&"play")
