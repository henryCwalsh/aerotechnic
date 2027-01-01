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
## With a gun of its own in each hand.
const LEFT_ELBOW_PAIR: Vector3 = Vector3(-0.30, -0.52, 0.02)
## Out to the side while the left hand pulls the rifle's bolt, so the launcher on
## that arm does not cover the gun.
const LEFT_ELBOW_BOLT: Vector3 = Vector3(-0.27, -0.52, -0.06)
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
## The sleeve above the elbow, seen while climbing. Its material has the folds.
const UPPER_SLEEVE: float = 0.054
const SLEEVE: Material = preload("res://models/materials/arm_sleeve.tres")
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

## A closed hand around nothing, for aiming the launcher.
const FIST: ArmPose = preload("res://models/arm_poses/fist_left.tres")
## The grips of NewGunsView, and all guns that are held by both hands.
const NEW_GRIPS: Array[StringName] = [&"pistol", &"railgun", &"uzi"]
const TWO_HANDED: Array[StringName] = [&"rifle", &"sniper", &"pistol", &"railgun"]
## The glove's shape for what the left hand takes during a reload.
const GLOVE_SHAPES: Dictionary[ArmPose, StringName] = {ReloadMotion.ON_SHELL: &"shell", ReloadMotion.ON_MAGAZINE: &"magazine"}
## How far a trigger goes back, see WeaponView.
const TRIGGER_TRAVEL: float = 0.004
## The left hand comes from here to a gun that was just taken out, in this time.
const ARRIVES_FROM: Vector3 = Vector3(-0.045, -0.075, 0.055)
const ARRIVE_TIME: float = 0.24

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
## 1 while the left hand has let go of the katana to aim the launcher.
var _aiming: float = 0.0
## 1 right after changing guns, while the left hand is still on its way to it.
var _arriving: float = 0.0
## From the left elbow to the shoulder. Only your own arm needs it: others have a body.
var _upper_sleeve: MeshInstance3D
## The sword was moving a moment ago.
var _was_cutting: bool = false

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _reload: ReloadMotion = ($"../WeaponView" as WeaponView).reload
@onready var _climb: ClimbMotion = ($"../WeaponView" as WeaponView).climb
@onready var _smoke: SmokeMotion = ($"../WeaponView" as WeaponView).smoke
@onready var _core: CoreMotion = ($"../WeaponView" as WeaponView).core
@onready var _cigarette: Cigarette = $Cigarette
@onready var _held_core: HeldCore = $HeldCore
@onready var _holding_left: ArmPose = SmokeMotion.holding_hand(FIST)

@onready var _right: Skeleton3D = $Model/RightRig/Skeleton3D
@onready var _left: Skeleton3D = $Model/LeftRig/Skeleton3D
@onready var _right_fingers: HandFingers = HandFingers.new(_right)
@onready var _left_fingers: HandFingers = HandFingers.new(_left)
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
@onready var _new_guns: NewGunsView = $"../WeaponView/NewGuns"
@onready var _pen: PenView = $"../WeaponView/Pen"
@onready var _own_hands: Array[HandsView] = [$"../WeaponView/Grimoire", $"../WeaponView/Thrown", $"../WeaponView/Dagger"]
@onready var _pump: Node3D = $"../WeaponView/Shotgun/Model/Pump"
@onready var _triggers: Array[Node3D] = [$"../WeaponView/Gun/Model/Trigger", $"../WeaponView/Shotgun/Model/Trigger",
		$"../WeaponView/Sniper/Model/Trigger"]


func _ready() -> void:
	# After the weapons have moved this frame.
	process_priority = 10
	if _view.is_remote:
		return
	var tube := CylinderMesh.new()
	tube.height = 1.0
	tube.top_radius = UPPER_SLEEVE * 1.15
	tube.bottom_radius = UPPER_SLEEVE
	tube.material = SLEEVE
	var ball := SphereMesh.new()
	ball.radius = UPPER_SLEEVE
	ball.height = UPPER_SLEEVE * 2.0
	ball.material = SLEEVE
	_upper_sleeve = MeshInstance3D.new()
	_upper_sleeve.mesh = tube
	var joint := MeshInstance3D.new()
	joint.name = "Elbow"
	joint.mesh = ball
	_upper_sleeve.add_child(joint)
	joint.top_level = true
	for part: MeshInstance3D in [_upper_sleeve, joint]:
		part.layers = 2
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_upper_sleeve.top_level = true
	_upper_sleeve.visible = false
	add_child(_upper_sleeve)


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
	elif _new_guns.shown:
		grip = _new_guns.grip()
		weapon = _new_guns.model()
		if grip == &"uzi":
			left_weapon = _new_guns.left_model()
	elif _pen.visible:
		grip = &"butterfly" if _player.build.butterfly else &"pen"
		weapon = _pen
	else:
		for one: HandsView in _own_hands:
			if one.visible:
				grip = one.name
				weapon = one
	visible = weapon != null or _core.active
	_held_core.visible = _core.has_core
	_cigarette.follow(_smoke, visible, global_transform)
	if not visible:
		launcher_place = global_transform.translated_local(LAUNCHER_ALONE)
		return
	var holds_pen := weapon != null and weapon == _pen
	var hands := weapon as HandsView
	if weapon == null:
		grip = &"rifle"  # Only to have somewhere to start from.
	var holds_new := grip in NEW_GRIPS
	var right_grip := &"rifle" if grip == &"sniper" or holds_new else grip
	var left_grip := &"rifle" if holds_pen or hands else NewGunsView.left_shape(_new_guns.kit) if holds_new else grip
	var left_pose := NewGunsView.left_pose(_new_guns.kit) if holds_new else left_poses[left_grip]
	if grip != _grip:
		_grip = grip
		_right_fingers.take_hold()
		_left_fingers.take_hold()
		_arriving = 1.0 if grip in TWO_HANDED else 0.0
	_arriving = maxf(0.0, _arriving - delta / ARRIVE_TIME)
	if hands:
		hands.close_fingers(_right_fingers, _left_fingers)
	else:
		_right_fingers.start(right_poses[right_grip], right_grip)
		_left_fingers.start(left_pose, left_grip)
	# How far the right hand has let go of what it holds.
	var let_go := 0.0
	var free := (holds_pen or hands or grip in [&"katana", &"sniper"] or holds_new or _core.active or _player.abilities.moves_with_any_weapon()) and _player.abilities.data.harpoon != AbilityData.Harpoon.STOWED
	_aiming = lerpf(_aiming, 1.0 if free else 0.0, 1.0 - exp(-(26.0 if free else 11.0) * delta))
	var aiming := smoothstep(0.0, 1.0, _aiming * (1.0 - _sword.left_arm_busy))
	if _player.abilities.moves_with_any_weapon():
		aiming *= 1.0 - _reload.grab  # The hand finishes the reload first.
	var right := weapon.global_transform * (hands.right if hands else right_poses[right_grip].hand) if weapon else Transform3D.IDENTITY
	var right_from := (_sword.elbows[0] if grip == &"katana" else RIGHT_ELBOW).lerp(RIGHT_ELBOW_AIM, _view.aim)
	if grip == &"sniper" and _sniper.bolt_grab > 0.0:
		var on_bolt := _sniper.bolt_grab
		var knob := weapon.global_transform * _sniper.on_knob(right_poses[&"sniper"].hand)
		# Around the trigger guard, not through it.
		right = right.interpolate_with(knob, on_bolt).translated(weapon.global_basis * Vector3(0.035, 0.0, 0.01) * sin(on_bolt * PI))
		right_from = right_from.lerp(RIGHT_ELBOW_BOLT, on_bolt)
		_right_fingers.mix(right_poses[&"sniper"], smoothstep(0.3, 0.9, on_bolt), &"sniper")
		let_go = 0.8 * sin(on_bolt * PI)
	elif holds_pen:
		right = _pen.global_transform * _pen.hand
		right_from = global_transform.affine_inverse() * _pen.global_transform * _pen.elbow
		let_go = _pen.fingers
	elif hands:
		right_from = global_transform.affine_inverse() * hands.global_transform * hands.right_elbow
		let_go = hands.let_go
	if _core.active:
		var on_core := _hand_with_core()
		var from_core := _elbow_with_core(on_core)
		right = right.interpolate_with(on_core, _core.hand) if weapon else on_core
		right_from = right_from.lerp(from_core, _core.hand) if weapon else from_core
		# The glove has no shape of its own for the core.
		var share := _core.hand if weapon else 1.0
		_right_fingers.mix(_core_right, share)
		_right_fingers.mix(_spread_right, share * _core.open)
	_move_right_fingers(grip, let_go, delta)
	var right_bend := place_arm(_right, right, global_transform * right_from)
	right_elbow = forearm_end(_right, right_bend)
	var left := Transform3D.IDENTITY
	if weapon:
		left = (left_weapon if left_weapon else weapon).global_transform * (hands.left if hands else left_pose.hand)
	var fist := 0.0
	var reload_elbow := 0.0
	if grip in TWO_HANDED:
		if weapon:
			left = left.interpolate_with(weapon.global_transform * _reload.hand, _reload.grab)
			_left_fingers.mix(_reload.holds, _reload.grab, GLOVE_SHAPES.get(_reload.holds, &""))
			_left_fingers.mix(ReloadMotion.ON_BOLT, _reload.grab * _reload.to_bolt, &"bolt")
			reload_elbow = _reload.grab * _reload.to_bolt
			left.origin += global_basis * ARRIVES_FROM * smoothstep(0.0, 1.0, _arriving)
	elif holds_pen:
		left = global_transform * HANGING
		fist = 1.0
	# The launcher is aimed with a fist.
	fist = maxf(fist, aiming)
	var left_rest := _sword.elbows[1] if grip == &"katana" else HANGING_ELBOW if holds_pen else LEFT_ELBOW_PAIR if grip == &"uzi" else LEFT_ELBOW
	if hands:
		left_rest = global_transform.affine_inverse() * hands.global_transform * hands.left_elbow
	if _core.active:
		var idle := _idle_left()
		var share := _core.hand if weapon else 1.0
		left = left.interpolate_with(idle, share) if weapon else idle
		left_rest = left_rest.lerp(_idle_left_elbow(idle), share)
		fist = maxf(fist, 0.6 * share)
	left = left.interpolate_with(global_transform * AIMING, aiming)
	var left_from := left_rest.lerp(LEFT_ELBOW_BOLT, reload_elbow).lerp(AIMING_ELBOW, aiming).lerp(LEFT_ELBOW_AIM, _view.aim)
	if _smoke.active:
		left = left.interpolate_with(global_transform * _smoke.place() * SmokeMotion.grip(), _smoke.hand)
		left_from = left_from.lerp(SmokeMotion.ELBOW, _smoke.hand)
	if _climb.hand > 0.0:
		left = left.interpolate_with(_on_ledge(), _climb.hand)
		left_from = left_from.lerp(LEFT_ELBOW_CLIMB, _climb.hand)
	_new_guns.left_away = maxf(maxf(aiming, _climb.hand), maxf(_smoke.hand, _core.hand if _core.active else 0.0))
	_left_fingers.mix(FIST, fist, &"fist")
	_left_fingers.mix(_holding_left, _smoke.hand)
	_left_fingers.mix(ClimbMotion.ON_LEDGE, _climb.hand, &"ledge")
	_move_left_fingers(grip, fist, delta)
	var left_bend := place_arm(_left, left, global_transform * left_from)
	left_elbow = forearm_end(_left, left_bend)
	if _upper_sleeve:
		_show_upper_sleeve()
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
		var mirrored := Transform3D(Basis.IDENTITY, LEFT_IDLE.origin * Vector3(-1.0, 1.0, 1.0))
		return _core.empty_hand(CoreMotion.hand_on(own, radius, CoreMotion.PALM, CoreMotion.FINGERS), global_transform)\
				.interpolate_with(global_transform * mirrored, _core.empty)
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


## The trigger finger follows the trigger, and the hand holds on tight while the
## weapon does something.
func _move_right_fingers(grip: StringName, let_go: float, delta: float) -> void:
	var tight := 0.0
	var pulled := 0.0
	if grip == &"katana":
		tight = _sword_effort()
	elif grip in TWO_HANDED or grip == &"uzi":
		var trigger := _new_guns.trigger() if grip in NEW_GRIPS else _triggers[2 if grip == &"sniper" else 1 if _shotgun.visible else 0]
		pulled = clampf(trigger.position.z / TRIGGER_TRAVEL, 0.0, 1.0) * (1.0 - _sniper.bolt_grab)
		tight = maxf(0.7 * _view.aim, 1.0 if pulled > 0.05 else 0.6 if _reload.active else 0.0)
	elif grip in [&"pen", &"butterfly"]:
		tight = _pen.raised
	else:
		for one: HandsView in _own_hands:
			if one.visible:
				tight = one.tight
	if _core.active:
		tight = 1.0
	_right_fingers.squeeze = pulled
	_right_fingers.settle(tight, let_go, not _view.is_remote, delta)
	if grip == &"butterfly":
		for i: int in 5:
			_right_fingers.open[i] = maxf(_right_fingers.open[i], _pen.lifted[i])
	_right_fingers.finish()


func _move_left_fingers(grip: StringName, fist: float, delta: float) -> void:
	var tight := fist
	var let_go := _reload.open * _reload.grab
	_left_fingers.squeeze = 0.0
	if grip == &"katana":
		tight = maxf(tight, _sword_effort())
	else:
		# Holding on while it pumps, and against the kick.
		var pumping := _shotgun.visible and _pump.position.z > DemolitionView.PUMP_REST + 0.004
		if grip == &"uzi":
			_left_fingers.squeeze = clampf((_new_guns.left_model().get_node(^"Trigger") as Node3D).position.z / TRIGGER_TRAVEL, 0.0, 1.0) * (1.0 - fist)
			tight = maxf(tight, _left_fingers.squeeze)
		tight = maxf(tight, maxf(0.6 * _view.aim, 1.0 if pumping or _right_fingers.squeeze > 0.05 else _reload.grab))
	tight = maxf(tight, maxf(_climb.hand, _smoke.hand))
	_left_fingers.settle(tight, let_go, not _view.is_remote, delta)
	_left_fingers.finish()


## 1 while the sword cuts, stabs or blocks. After a cut the hands settle again.
func _sword_effort() -> float:
	var cutting := _sword.left_arm_busy > 0.5
	if _was_cutting and not cutting and not _view.is_remote:
		_right_fingers.regrip()
		_left_fingers.regrip()
	_was_cutting = cutting
	return maxf(_sword.left_arm_busy, 1.0 if _player.weapons.data.blocking else 0.0)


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


## Climbing stretches the arm out in front of you, and it has to come from somewhere.
func _show_upper_sleeve() -> void:
	_upper_sleeve.visible = _climb.hand > 0.01
	if not _upper_sleeve.visible:
		return
	var shoulder := global_position + Basis(Vector3.UP, _player.input.yaw) * LEFT_SHOULDER
	var way := shoulder - left_elbow
	var side := way.cross(global_basis.z).normalized()
	_upper_sleeve.global_transform = Transform3D(Basis(side, way, side.cross(way).normalized()), (shoulder + left_elbow) * 0.5)
	(_upper_sleeve.get_child(0) as Node3D).global_position = left_elbow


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
