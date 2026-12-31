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
## With the pen the left hand only hangs there, as a fist and out of sight.
const HANGING: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-0.24, -0.62, -0.20))
const HANGING_ELBOW: Vector3 = Vector3(-0.30, -0.56, 0.20)
## With the left hand on a ledge. Low, so the end of the sleeve stays out of view.
const LEFT_ELBOW_CLIMB: Vector3 = Vector3(-0.30, -0.90, -0.42)
## From here the arm reaches this far to the wrist.
const LEFT_SHOULDER: Vector3 = Vector3(-0.20, -0.22, 0.08)
const REACH: float = 0.95
## Where the rope starts while no arms are shown, in camera space.
const LAUNCHER_ALONE: Vector3 = Vector3(-0.26, -0.30, -0.35)
## The launcher sits on the back of the left forearm.
const LAUNCHER_ON_ARM: Vector3 = Vector3(0.0, 0.075, 0.175)
## The left hand while the right one carries the core: low and out of view.
const LEFT_IDLE: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-0.30, -0.62, -0.34))
const LEFT_IDLE_ELBOW: Vector3 = Vector3(-0.32, -0.80, 0.08)
## Longer than this no arm of another player reaches, from shoulder to wrist.
const ARM_REACH: float = 0.71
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
## Right and left shoulder of another player's body, from here but in the
## directions of the world. Set by RemoteBody.
var shoulders: Array[Vector3] = [Vector3(0.0, -0.27, 0.0), Vector3(0.0, -0.27, 0.0)]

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
var _smoking: float = 0.0
## How far the right fingers are around the core, or spread after it is gone.
var _on_core: float = 0.0

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _reload: ReloadMotion = ($"../WeaponView" as WeaponView).reload
@onready var _climb: ClimbMotion = ($"../WeaponView" as WeaponView).climb
@onready var _smoke: SmokeMotion = ($"../WeaponView" as WeaponView).smoke
@onready var _core: CoreMotion = ($"../WeaponView" as WeaponView).core
@onready var _cigarette: Cigarette = $Cigarette
@onready var _held_core: HeldCore = $HeldCore
@onready var _closed_left: ArmPose = ReloadMotion.closed_hand(right_poses[&"rifle"])
@onready var _open_left: ArmPose = ClimbMotion.open_hand(right_poses[&"rifle"])
@onready var _holding_left: ArmPose = SmokeMotion.holding_hand(_closed_left)

@onready var _right: Skeleton3D = $Model/RightRig/Skeleton3D
@onready var _left: Skeleton3D = $Model/LeftRig/Skeleton3D
@onready var _core_size: float = 1.0 if _view.is_remote else CoreMotion.OWN_SCALE
@onready var _core_right: ArmPose = CoreMotion.spread_hand(_right, CoreMotion.RADIUS * _core_size)
@onready var _spread_right: ArmPose = CoreMotion.spread_hand(_right, 0.8)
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
	visible = weapon != null or _core.active
	_held_core.visible = _core.has_core
	_cigarette.follow(_smoke, visible, global_transform)
	if not visible:
		launcher_place = global_transform.translated_local(LAUNCHER_ALONE)
		return
	var holds_pen := weapon != null and weapon == _pen
	if weapon == null:
		grip = &"rifle"  # Only to have somewhere to start from.
	var right_grip := &"rifle" if grip == &"sniper" else grip
	var left_grip := &"rifle" if holds_pen else grip
	if grip != _grip:
		_grip = grip
		_fist = 0.0
		_open = 0.0
		_smoking = 0.0
		_on_bolt = 0.0
		_let_go = -1.0
		_on_core = 0.0
		close_hand(_right, right_poses[right_grip], right_grip)
		close_hand(_left, left_poses[left_grip], left_grip)
	var free := (holds_pen or grip in [&"katana", &"sniper"] or _core.active or _player.abilities.moves_with_any_weapon()) and _player.abilities.data.harpoon != AbilityData.Harpoon.STOWED
	_aiming = lerpf(_aiming, 1.0 if free else 0.0, 1.0 - exp(-(26.0 if free else 11.0) * delta))
	var aiming := smoothstep(0.0, 1.0, _aiming * (1.0 - _sword.left_arm_busy))
	if _player.abilities.moves_with_any_weapon():
		aiming *= 1.0 - _reload.grab  # The hand finishes the reload first.
	var right := weapon.global_transform * right_poses[right_grip].hand if weapon else Transform3D.IDENTITY
	var right_from := (_sword.elbows[0] if grip == &"katana" else RIGHT_ELBOW).lerp(RIGHT_ELBOW_AIM, _view.aim)
	if grip == &"sniper" and (_sniper.bolt_grab > 0.0 or _on_bolt > 0.0):
		_on_bolt = _sniper.bolt_grab
		var knob := weapon.global_transform * _sniper.on_knob(right_poses[&"sniper"].hand)
		# Around the trigger guard, not through it.
		right = right.interpolate_with(knob, _on_bolt).translated(weapon.global_basis * Vector3(0.035, 0.0, 0.01) * sin(_on_bolt * PI))
		right_from = right_from.lerp(RIGHT_ELBOW_BOLT, _on_bolt)
		_change_fingers(_right, right_poses[&"rifle"], right_poses[&"sniper"], &"rifle", &"sniper", _on_bolt)
	elif holds_pen:
		right = _pen.global_transform * _pen.hand
		right_from = global_transform.affine_inverse() * _pen.global_transform * _pen.elbow
		_open_right(right_grip, _pen.fingers)
	if _core.active:
		var on_core := _hand_with_core()
		var from_core := _elbow_with_core(on_core)
		right = right.interpolate_with(on_core, _core.hand) if weapon else on_core
		right_from = right_from.lerp(from_core, _core.hand) if weapon else from_core
	if _core.active or _on_core > 0.0:
		_shape_right(right_grip, (_core.hand if weapon else 1.0) if _core.active else 0.0)
	var right_bend := place_arm(_right, right, global_transform * right_from)
	right_elbow = forearm_end(_right, right_bend)
	var left := Transform3D.IDENTITY
	if weapon:
		left = (left_weapon if left_weapon else weapon).global_transform * left_poses[left_grip].hand
	var fist := 0.0
	if grip in [&"rifle", &"sniper"]:
		if weapon:
			left = left.interpolate_with(weapon.global_transform * _reload.hand, _reload.grab)
		# The launcher is aimed with a fist.
		fist = maxf(_reload.closed, aiming)
	elif holds_pen:
		left = global_transform * HANGING
		fist = 1.0
	var left_rest := _sword.elbows[1] if grip == &"katana" else HANGING_ELBOW if holds_pen else LEFT_ELBOW
	if _core.active:
		var idle := _idle_left()
		var share := _core.hand if weapon else 1.0
		left = left.interpolate_with(idle, share) if weapon else idle
		left_rest = left_rest.lerp(_idle_left_elbow(idle), share)
		if grip in [&"rifle", &"sniper"]:
			fist = maxf(fist, 0.7 * share)
	left = left.interpolate_with(global_transform * AIMING, aiming)
	var left_from := left_rest.lerp(AIMING_ELBOW, aiming).lerp(LEFT_ELBOW_AIM, _view.aim)
	if _smoke.active:
		left = left.interpolate_with(global_transform * _smoke.place() * SmokeMotion.grip(), _smoke.hand)
		left_from = left_from.lerp(SmokeMotion.ELBOW, _smoke.hand)
	if _climb.hand > 0.0:
		left = left.interpolate_with(_on_ledge(), _climb.hand)
		left_from = left_from.lerp(LEFT_ELBOW_CLIMB, _climb.hand)
	_shape_left(left_grip, fist, _climb.hand, _smoke.hand * (1.0 - _climb.hand))
	var left_bend := place_arm(_left, left, global_transform * left_from)
	left_elbow = forearm_end(_left, left_bend)
	var wrist := _left.global_transform
	launcher_place = Transform3D(wrist.basis * Basis(left_bend), wrist * (left_bend * LAUNCHER_ON_ARM))


## The right hand under the core, or on its way back without it.
func _hand_with_core() -> Transform3D:
	var radius := CoreMotion.RADIUS * _core_size
	if not _view.is_remote:
		var own := global_transform * _core.held()
		if _core.has_core:
			_held_core.follow(own, _core_size)
			return CoreMotion.hand_on(own, radius, CoreMotion.PALM, CoreMotion.FINGERS)
		return _core.empty_hand(CoreMotion.hand_on(own, radius, CoreMotion.PALM, CoreMotion.FINGERS), global_transform)
	var shoulder := global_position + shoulders[0]
	var core := Transform3D(Basis(Vector3.UP, _player.input.yaw), shoulder) * _core.held_beside()
	var hand := CoreMotion.hand_on(core, radius, CoreMotion.BESIDE_PALM, CoreMotion.BESIDE_FINGERS)
	if _core.has_core:
		_held_core.follow(core, _core_size)
	else:
		hand = _core.empty_hand(hand, global_transform)
	hand.origin = shoulder + (hand.origin - shoulder).limit_length(ARM_REACH)
	return hand


## In camera space, like the other elbows.
func _elbow_with_core(hand: Transform3D) -> Vector3:
	if not _view.is_remote:
		return CoreMotion.ELBOW.lerp(CoreMotion.RAISED_ELBOW, _core.raised)
	var pole := Basis(Vector3.UP, _player.input.yaw) * Vector3(0.55, lerpf(-1.0, 0.2, _core.raised), 0.5)
	return global_transform.affine_inverse() * CoreMotion.elbow_between(global_position + shoulders[0], hand.origin, pole)


## Nothing to do for the left hand. Other players swing it as they run.
func _idle_left() -> Transform3D:
	if not _view.is_remote:
		return global_transform * LEFT_IDLE
	var motion := ($"../WeaponView" as WeaponView).motion
	var swing := sin(motion.stride) * clampf(MovementMotor.flatten(_player.motor.data.velocity).length() / 8.0, 0.0, 1.0)
	var body := Basis(Vector3.UP, _player.input.yaw)
	var turn := Basis.from_euler(Vector3(deg_to_rad(-20.0 + 30.0 * swing), deg_to_rad(-15.0), deg_to_rad(-80.0)))
	return Transform3D(body * turn, global_position + shoulders[1] + body * Vector3(-0.13, -0.42 + 0.08 * absf(swing), -0.30 - 0.18 * swing))


func _idle_left_elbow(hand: Transform3D) -> Vector3:
	if not _view.is_remote:
		return LEFT_IDLE_ELBOW
	var pole := Basis(Vector3.UP, _player.input.yaw) * Vector3(-0.5, -0.4, 1.0)
	return global_transform.affine_inverse() * CoreMotion.elbow_between(global_position + shoulders[1], hand.origin, pole)


## Right fingers between the weapon and the core. The glove has no shape of its
## own for the core.
func _shape_right(grip: StringName, share: float) -> void:
	_on_core = share
	var between := ArmPose.new()
	var from := right_poses[grip]
	for bone: String in from.turns:
		var around := _core_right.turns[bone].slerp(_spread_right.turns[bone], _core.open)
		between.turns[bone] = from.turns[bone].slerp(around, share)
	close_hand(_right, between, grip)
	var mesh := _right.get_child(0) as MeshInstance3D
	mesh.set_blend_shape_value(mesh.find_blend_shape_by_name(grip), 1.0 - share)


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


## The planted hand, or as close to it as the arm reaches.
func _on_ledge() -> Transform3D:
	var shoulder := global_position + Basis(Vector3.UP, _player.input.yaw) * LEFT_SHOULDER
	var place := _climb.planted
	place.origin = shoulder + (place.origin - shoulder).limit_length(REACH)
	return place


## Fingers between holding the weapon, a fist, an open hand and the cigarette. The glove has a
## shape for each weapon; the one for the katana's handle also fits a fist.
func _shape_left(grip: StringName, fist: float, open: float, smoking: float) -> void:
	if is_equal_approx(fist, _fist) and is_equal_approx(open, _open) and is_equal_approx(smoking, _smoking):
		return
	_fist = fist
	_open = open
	_smoking = smoking
	var between := ArmPose.new()
	var from := left_poses[grip]
	for bone: String in from.turns:
		between.turns[bone] = from.turns[bone].slerp(_closed_left.turns[bone], fist).slerp(_open_left.turns[bone], open).slerp(_holding_left.turns[bone], smoking)
	close_hand(_left, between, grip)
	var mesh := _left.get_child(0) as MeshInstance3D
	for shape: StringName in left_poses:
		var share := (1.0 - fist if shape == grip else 0.0) + (fist if shape == &"katana" else 0.0)
		mesh.set_blend_shape_value(mesh.find_blend_shape_by_name(shape), share * (1.0 - open) * (1.0 - smoking))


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
