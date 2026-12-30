class_name ArmView
extends Node3D
## Both arms. The hands stay on the weapon wherever its own animation takes it,
## and the forearms reach back to the elbows.
## Only reads the other views and never changes the simulation.

## In camera space. art/grips.py uses the same places to choose the grips.
const RIGHT_ELBOW: Vector3 = Vector3(0.30, -0.52, 0.02)
const LEFT_ELBOW: Vector3 = Vector3(-0.20, -0.55, -0.02)
## At the bottom of a cut.
const RIGHT_ELBOW_UP: Vector3 = Vector3(0.34, -0.24, -0.02)
const LEFT_ELBOW_UP: Vector3 = Vector3(-0.14, -0.34, 0.04)
const FOREARM: float = 0.43
## A wrist does not bend further than this.
const MOST_BEND: float = deg_to_rad(75.0)

## Grip name to pose. The mesh has a shape with the same name.
@export var right_poses: Dictionary[StringName, ArmPose]
@export var left_poses: Dictionary[StringName, ArmPose]

## Where the forearms end, in the world. The body of other players starts here.
var right_elbow: Vector3 = Vector3.ZERO
var left_elbow: Vector3 = Vector3.ZERO

var _grip: StringName = &""

@onready var _right: Skeleton3D = $Model/RightRig/Skeleton3D
@onready var _left: Skeleton3D = $Model/LeftRig/Skeleton3D
@onready var _sword: SwordView = $"../WeaponView/Sword"
@onready var _katana_model: Node3D = $"../WeaponView/Sword/Model"
@onready var _gun: Node3D = $"../WeaponView/Gun"
@onready var _rifle_model: Node3D = $"../WeaponView/Gun/Model"
@onready var _shotgun: Node3D = $"../WeaponView/Shotgun"
@onready var _pump: Node3D = $"../WeaponView/Shotgun/Model/Pump"


func _ready() -> void:
	# After the weapons have moved this frame.
	process_priority = 10


func _process(_delta: float) -> void:
	var grip := &""
	var weapon: Node3D = null
	var left_weapon: Node3D = null
	if _sword.visible:
		grip = &"katana"
		weapon = _katana_model
	elif _gun.visible:
		grip = &"rifle"
		weapon = _rifle_model
	elif _shotgun.visible:
		# Same grip and the same shape under the left hand, which works the pump.
		grip = &"rifle"
		weapon = _pump.get_parent()
		left_weapon = _pump
	visible = weapon != null
	if not visible:
		return
	if grip != _grip:
		_grip = grip
		_close_hand(_right, right_poses[grip])
		_close_hand(_left, left_poses[grip])
	right_elbow = _place(_right, weapon, right_poses[grip], RIGHT_ELBOW.lerp(RIGHT_ELBOW_UP, _sword.elbows_up))
	left_elbow = _place(_left, left_weapon if left_weapon else weapon, left_poses[grip], LEFT_ELBOW.lerp(LEFT_ELBOW_UP, _sword.elbows_up))


func _close_hand(arm: Skeleton3D, pose: ArmPose) -> void:
	# Parents come before their children, so each one is ready when needed.
	var turned: Dictionary[int, Basis] = {}
	for bone: int in arm.get_bone_count():
		var rest := arm.get_bone_global_rest(bone).basis
		turned[bone] = Basis(pose.turns.get(arm.get_bone_name(bone), Quaternion.IDENTITY)) * rest
		var parent := arm.get_bone_parent(bone)
		if parent >= 0:
			arm.set_bone_pose_rotation(bone, (turned[parent].inverse() * turned[bone]).get_rotation_quaternion())
	var mesh := arm.get_child(0) as MeshInstance3D
	for shape: int in mesh.get_blend_shape_count():
		mesh.set_blend_shape_value(shape, 1.0 if mesh.mesh.get_blend_shape_name(shape) == _grip else 0.0)


## Returns where the forearm ends.
func _place(arm: Skeleton3D, weapon: Node3D, pose: ArmPose, elbow: Vector3) -> Vector3:
	arm.global_transform = weapon.global_transform * pose.hand
	# The arm model has its forearm along +Z, with the wrist at the origin.
	var way := (arm.global_transform.affine_inverse() * (global_transform * elbow)).normalized()
	var bend := Quaternion(Vector3.BACK, way)
	if bend.get_angle() > MOST_BEND:
		bend = Quaternion(bend.get_axis(), MOST_BEND)
	var bone := arm.find_bone("wrist")
	var parent := arm.get_bone_global_rest(arm.get_bone_parent(bone)).basis
	var rest := arm.get_bone_global_rest(bone).basis
	arm.set_bone_pose_rotation(bone, (parent.inverse() * Basis(bend) * rest).get_rotation_quaternion())
	return arm.global_transform * (bend * Vector3.BACK * FOREARM)
