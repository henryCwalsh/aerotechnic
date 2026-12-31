class_name ArmView
extends Node3D
## Both arms. The hands stay on the weapon wherever its own animation takes it,
## and the forearms reach back to the elbows.
## Only reads the other views and never changes the simulation.

## In camera space. art/grips.py uses the same places to choose the grips.
const RIGHT_ELBOW: Vector3 = Vector3(0.30, -0.52, 0.02)
const LEFT_ELBOW: Vector3 = Vector3(-0.20, -0.55, -0.02)
## While the right hand works a bolt.
const RIGHT_ELBOW_BOLT: Vector3 = Vector3(0.36, -0.42, 0.10)
const FOREARM: float = 0.43
## Tucked in while looking through the rifle's sight.
const RIGHT_ELBOW_AIM: Vector3 = Vector3(0.17, -0.50, 0.06)
const LEFT_ELBOW_AIM: Vector3 = Vector3(-0.14, -0.52, -0.08)
## Where the left hand points the harpoon launcher, and its elbow then.
const AIMING: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-0.17, -0.20, -0.44))
const AIMING_ELBOW: Vector3 = Vector3(-0.25, -0.33, 0.0)
## During an injection.
const RIGHT_ELBOW_INJECT: Vector3 = Vector3(0.36, -0.36, -0.30)
const LEFT_ELBOW_INJECT: Vector3 = Vector3(-0.34, -0.46, -0.14)
## Where the left fist fetches the injector, and where on the right forearm it
## goes in: metres from the wrist, and the way out of the skin.
const INJECT_LOW: Vector3 = Vector3(-0.30, -0.50, -0.30)
const INJECT_ALONG: float = 0.125
const INJECT_OUT: Vector3 = Vector3(0.12, 0.90, 0.30)
## With the pen the left hand only hangs there, as a fist and out of sight.
const HANGING: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-0.24, -0.62, -0.20))
const HANGING_ELBOW: Vector3 = Vector3(-0.30, -0.56, 0.20)
const FOREARM_RADIUS: float = 0.042
## With the left hand on a ledge. Low, so the end of the sleeve stays out of view.
const LEFT_ELBOW_CLIMB: Vector3 = Vector3(-0.30, -0.90, -0.42)
## From here the arm reaches this far to the wrist.
const LEFT_SHOULDER: Vector3 = Vector3(-0.20, -0.22, 0.08)
const REACH: float = 0.95
## Where the rope starts while no arms are shown, in camera space.
const LAUNCHER_ALONE: Vector3 = Vector3(-0.26, -0.30, -0.35)
## The launcher sits on the back of the left forearm.
const LAUNCHER_ON_ARM: Vector3 = Vector3(0.0, 0.075, 0.175)
## A wrist does not bend further than this.
const MOST_BEND: float = deg_to_rad(75.0)

## Grip name to pose. The mesh has a shape with the same name.
@export var right_poses: Dictionary[StringName, ArmPose]
@export var left_poses: Dictionary[StringName, ArmPose]

## Where the forearms end, in the world. The body of other players starts here.
var right_elbow: Vector3 = Vector3.ZERO
var left_elbow: Vector3 = Vector3.ZERO
## Where the harpoon launcher is, in the world.
var launcher_place: Transform3D = Transform3D.IDENTITY

var _grip: StringName = &""
## The right hand works the sniper rifle's bolt. Its fingers are between two poses.
var _on_bolt: float = 0.0
## The same for letting go of the pen.
var _let_go: float = -1.0
## 1 while the left hand has let go of the katana to aim the launcher.
var _aiming: float = 0.0

## How the left fingers are shown now: closed to a fist, and opened flat.
var _fist: float = 0.0
var _open: float = 0.0

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _reload: ReloadMotion = ($"../WeaponView" as WeaponView).reload
@onready var _climb: ClimbMotion = ($"../WeaponView" as WeaponView).climb
@onready var _inject: InjectMotion = ($"../WeaponView" as WeaponView).inject
@onready var _injector: Node3D = $Injector
@onready var _fluid: Node3D = $Injector/Fluid
@onready var _plunger: Node3D = $Injector/Plunger
@onready var _closed_left: ArmPose = ReloadMotion.closed_hand(right_poses[&"rifle"])
@onready var _open_left: ArmPose = ClimbMotion.open_hand(right_poses[&"rifle"])

@onready var _right: Skeleton3D = $Model/RightRig/Skeleton3D
@onready var _left: Skeleton3D = $Model/LeftRig/Skeleton3D
@onready var _sword: SwordView = $"../WeaponView/Sword"
@onready var _katana_model: Node3D = $"../WeaponView/Sword/Model"
@onready var _gun: Node3D = $"../WeaponView/Gun"
@onready var _rifle_model: Node3D = $"../WeaponView/Gun/Model"
@onready var _shotgun: Node3D = $"../WeaponView/Shotgun"
@onready var _sniper: SniperView = $"../WeaponView/Sniper"
@onready var _sniper_model: Node3D = $"../WeaponView/Sniper/Model"
@onready var _pen: PenView = $"../WeaponView/Pen"
@onready var _pump: Node3D = $"../WeaponView/Shotgun/Model/Pump"


func _ready() -> void:
	# After the weapons have moved this frame.
	process_priority = 10
	_fluid.position.y = InjectMotion.FLUID_REST


func _process(delta: float) -> void:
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
	elif _sniper.visible:
		# The pistol grip is the rifle's too. The fore-end is its own.
		grip = &"sniper"
		weapon = _sniper_model
	elif _pen.visible:
		grip = &"butterfly" if _player.build.butterfly else &"pen"
		weapon = _pen
	visible = weapon != null
	_injector.visible = visible and _inject.shown
	if not visible:
		launcher_place = global_transform.translated_local(LAUNCHER_ALONE)
		return
	var holds_pen := weapon == _pen
	var right_grip := &"rifle" if grip == &"sniper" else grip
	var left_grip := &"rifle" if holds_pen else grip
	if grip != _grip:
		_grip = grip
		_fist = 0.0
		_open = 0.0
		_on_bolt = 0.0
		_let_go = -1.0
		close_hand(_right, right_poses[right_grip], right_grip)
		close_hand(_left, left_poses[left_grip], left_grip)
	var free := (holds_pen or grip in [&"katana", &"sniper"] or _player.abilities.moves_with_any_weapon()) and _player.abilities.data.harpoon != AbilityData.Harpoon.STOWED
	_aiming = lerpf(_aiming, 1.0 if free else 0.0, 1.0 - exp(-(26.0 if free else 11.0) * delta))
	var aiming := smoothstep(0.0, 1.0, _aiming * (1.0 - _sword.left_arm_busy))
	if _player.abilities.moves_with_any_weapon():
		aiming *= 1.0 - _reload.grab  # The hand finishes the reload first.
	var right := weapon.global_transform * right_poses[right_grip].hand
	var right_from := (_sword.elbows[0] if grip == &"katana" else RIGHT_ELBOW).lerp(RIGHT_ELBOW_AIM, _view.aim)
	right_from = right_from.lerp(RIGHT_ELBOW_INJECT, _inject.offered)
	if grip == &"sniper" and (_sniper.bolt_grab > 0.0 or _on_bolt > 0.0):
		_on_bolt = _sniper.bolt_grab
		var knob := weapon.global_transform * _sniper.on_knob(right_poses[&"sniper"].hand)
		# Around the trigger guard, not through it.
		right = right.interpolate_with(knob, _on_bolt).translated(weapon.global_basis * Vector3(0.035, 0.0, 0.01) * sin(_on_bolt * PI))
		right_from = right_from.lerp(RIGHT_ELBOW_BOLT, _on_bolt)
		_change_fingers(_right, right_poses[&"rifle"], right_poses[&"sniper"], &"rifle", &"sniper", _on_bolt)
	elif holds_pen:
		right = _pen.global_transform * _pen.hand
		right_from = (global_transform.affine_inverse() * _pen.global_transform * _pen.elbow).lerp(RIGHT_ELBOW_INJECT, _inject.offered)
		_open_right(right_grip, _pen.fingers)
	var right_bend := place_arm(_right, right, global_transform * right_from)
	right_elbow = forearm_end(_right, right_bend)
	var left := (left_weapon if left_weapon else weapon).global_transform * left_poses[left_grip].hand
	var fist := 0.0
	if grip in [&"rifle", &"sniper"]:
		left = left.interpolate_with(weapon.global_transform * _reload.hand, _reload.grab)
		# The launcher is aimed with a fist.
		fist = maxf(_reload.closed, aiming)
	elif holds_pen:
		left = global_transform * HANGING
		fist = 1.0
	left = left.interpolate_with(global_transform * AIMING, aiming)
	var left_from := (_sword.elbows[1] if grip == &"katana" else HANGING_ELBOW if holds_pen else LEFT_ELBOW).lerp(AIMING_ELBOW, aiming).lerp(LEFT_ELBOW_AIM, _view.aim)
	if _inject.active:
		left = left.interpolate_with(_take_shot(), _inject.hand)
		left_from = left_from.lerp(LEFT_ELBOW_INJECT, _inject.hand * _inject.up)
		fist = smoothstep(0.3, 1.0, _inject.hand)
	if _climb.hand > 0.0:
		left = left.interpolate_with(_on_ledge(), _climb.hand)
		left_from = left_from.lerp(LEFT_ELBOW_CLIMB, _climb.hand)
	_shape_left(left_grip, fist, _climb.hand)
	var left_bend := place_arm(_left, left, global_transform * left_from)
	left_elbow = forearm_end(_left, left_bend)
	var wrist := _left.global_transform
	launcher_place = Transform3D(wrist.basis * Basis(left_bend), wrist * (left_bend * LAUNCHER_ON_ARM))


static func close_hand(arm: Skeleton3D, pose: ArmPose, grip: StringName) -> void:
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
		mesh.set_blend_shape_value(shape, 1.0 if mesh.mesh.get_blend_shape_name(shape) == grip else 0.0)


## Puts the injector in the left fist and returns where that hand is.
func _take_shot() -> Transform3D:
	var wrist := _right.global_position
	var skin_out := (global_basis * INJECT_OUT).normalized()
	var along := (right_elbow - wrist).normalized()
	var out := (skin_out - along * skin_out.dot(along)).normalized()
	var place := _inject.place(wrist + along * INJECT_ALONG + out * FOREARM_RADIUS, out,
			global_transform * LEFT_ELBOW_INJECT, global_transform * INJECT_LOW)
	_injector.global_transform = place
	_fluid.scale.y = maxf(0.02, 1.0 - _inject.pressed)
	_plunger.position.y = InjectMotion.PLUNGER_REST - InjectMotion.PLUNGER_TRAVEL * _inject.pressed
	return place * _inject.grip


## The planted hand, or as close to it as the arm reaches.
func _on_ledge() -> Transform3D:
	var shoulder := global_position + Basis(Vector3.UP, _player.input.yaw) * LEFT_SHOULDER
	var place := _climb.planted
	place.origin = shoulder + (place.origin - shoulder).limit_length(REACH)
	return place


## Fingers between holding the weapon, a fist and an open hand. The glove has a
## shape for each weapon; the one for the katana's handle also fits a fist.
func _shape_left(grip: StringName, fist: float, open: float) -> void:
	if is_equal_approx(fist, _fist) and is_equal_approx(open, _open):
		return
	_fist = fist
	_open = open
	var between := ArmPose.new()
	var from := left_poses[grip]
	for bone: String in from.turns:
		between.turns[bone] = from.turns[bone].slerp(_closed_left.turns[bone], fist).slerp(_open_left.turns[bone], open)
	close_hand(_left, between, grip)
	var mesh := _left.get_child(0) as MeshInstance3D
	for shape: StringName in left_poses:
		var share := (1.0 - fist if shape == grip else 0.0) + (fist if shape == &"katana" else 0.0)
		mesh.set_blend_shape_value(mesh.find_blend_shape_by_name(shape), share * (1.0 - open))


## The right hand opens for something it threw or lets swing. 1 is all the way.
func _open_right(grip: StringName, share: float) -> void:
	if is_equal_approx(share, _let_go):
		return
	_let_go = share
	var loose := ArmPose.new()
	var from := right_poses[grip]
	for bone: String in from.turns:
		loose.turns[bone] = from.turns[bone].slerp(Quaternion.IDENTITY, share * 0.7)
	close_hand(_right, loose, grip)
	# The glove is only pressed flat while it holds on.
	var mesh := _right.get_child(0) as MeshInstance3D
	mesh.set_blend_shape_value(mesh.find_blend_shape_by_name(grip), 1.0 - share)


## Between two ways to hold the fingers, each with its own shape of the glove.
static func _change_fingers(arm: Skeleton3D, from: ArmPose, to: ArmPose,
		from_shape: StringName, to_shape: StringName, share: float) -> void:
	var between := ArmPose.new()
	for bone: String in from.turns:
		between.turns[bone] = from.turns[bone].slerp(to.turns[bone], share)
	close_hand(arm, between, from_shape)
	var mesh := arm.get_child(0) as MeshInstance3D
	mesh.set_blend_shape_value(mesh.find_blend_shape_by_name(from_shape), 1.0 - share)
	mesh.set_blend_shape_value(mesh.find_blend_shape_by_name(to_shape), share)


## Puts a hand somewhere in the world and bends the wrist so the forearm runs to
## the elbow. Returns that bend; the forearm goes along +Z of it.
static func place_arm(arm: Skeleton3D, hand: Transform3D, elbow: Vector3) -> Quaternion:
	arm.global_transform = hand
	# The arm model has its forearm along +Z, with the wrist at the origin.
	var way := (hand.affine_inverse() * elbow).normalized()
	var bend := Quaternion(Vector3.BACK, way)
	if bend.get_angle() > MOST_BEND:
		bend = Quaternion(bend.get_axis(), MOST_BEND)
	var bone := arm.find_bone("wrist")
	var parent := arm.get_bone_global_rest(arm.get_bone_parent(bone)).basis
	var rest := arm.get_bone_global_rest(bone).basis
	arm.set_bone_pose_rotation(bone, (parent.inverse() * Basis(bend) * rest).get_rotation_quaternion())
	return bend


static func forearm_end(arm: Skeleton3D, bend: Quaternion) -> Vector3:
	return arm.global_transform * (bend * Vector3.BACK * FOREARM)
