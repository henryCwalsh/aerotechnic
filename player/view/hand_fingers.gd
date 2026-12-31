class_name HandFingers
extends RefCounted
## The fingers of one hand. Every frame the arms say which grips the hand is
## between, with start(), mix() and finish(). On top of that each finger can sit
## a little looser, open up, or pull the trigger. Nothing is done while nothing
## changes. Only for show.

## Which entry of ease and open belongs to which finger.
enum Finger { INDEX, MIDDLE, RING, LITTLE, THUMB }

const NAMES: Array[String] = ["index", "middle", "ring", "little", "thumb"]
## A hand at ease: the first finger and the thumb rest lightest, the ring finger
## keeps hold.
const RELAXED: Array[float] = [0.40, 0.35, 0.18, 0.55, 0.45]
## How the opened hand closes again: the little finger first, as when a hand
## settles around a handle.
const CLOSE_ORDER: Array[float] = [0.32, 0.20, 0.10, 0.0, 0.38]
const SETTLE_TIME: float = 0.34
## Further than this no hand opens to let go of something.
const WIDEST: float = 0.62
## Now and then the fingers of an idle hand lift and take hold again, one by one.
const REGRIP_TIME: float = 0.75
const REGRIP_WAIT: Vector2 = Vector2(6.0, 12.0)

## How loose each finger sits: 0 is the full grip, 1 is ArmPose.loose.
var ease_off: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]
## How far each finger is opened towards the resting hand.
var open: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]
## 0 to 1: the trigger is pulled.
var squeeze: float = 0.0
## 0 is a hand at ease, 1 holds on tight. Eased.
var tension: float = 0.0

var _arm: Skeleton3D
var _mesh: MeshInstance3D
var _bones: PackedInt32Array = []
var _finger_of: PackedInt32Array = []
var _rest: Array[Quaternion] = []
## ArmPose to how each bone is turned from its parent, for the grip itself, and
## from there to the loose grip and to the pulled trigger.
var _known: Dictionary[ArmPose, Array] = {}
## The grips of this frame, how much of each, and the glove's shape for it.
var _layers: Array[ArmPose] = []
var _shares: PackedFloat32Array = []
var _shapes: PackedInt32Array = []
var _count: int = 0
var _changed: bool = true
var _shown_ease: PackedFloat32Array = [-1.0, 0.0, 0.0, 0.0, 0.0]
var _shown_open: PackedFloat32Array = [-1.0, 0.0, 0.0, 0.0, 0.0]
var _shown_squeeze: float = -1.0
var _weights: PackedFloat32Array = []
var _shape_of: Dictionary[StringName, int] = {}

var _time: float = 0.0
## Seconds since the hand took hold of something new.
var _held: float = SETTLE_TIME * 2.0
var _regrip: float = REGRIP_TIME
var _wait: float = REGRIP_WAIT.x


func _init(arm: Skeleton3D) -> void:
	_arm = arm
	_mesh = arm.get_child(0) as MeshInstance3D
	for finger: int in NAMES.size():
		for joint: int in [1, 2, 3]:
			var bone := arm.find_bone("%s_%d" % [NAMES[finger], joint])
			_bones.append(bone)
			_finger_of.append(finger)
			_rest.append(arm.get_bone_rest(bone).basis.get_rotation_quaternion())
	for shape: int in _mesh.get_blend_shape_count():
		_shape_of[_mesh.mesh.get_blend_shape_name(shape)] = shape
		_weights.append(-1.0)


## The grip to begin with. shape is what the glove looks like in it.
func start(pose: ArmPose, shape: StringName) -> void:
	_count = 0
	mix(pose, 1.0, shape)


## Goes this far from what was given so far to another grip.
func mix(pose: ArmPose, share: float, shape: StringName = &"") -> void:
	if share <= 0.0005:
		return
	if _count == _layers.size():
		_layers.append(null)
		_shares.append(0.0)
		_shapes.append(-1)
	if not _known.has(pose):
		_learn(pose)
	if _layers[_count] != pose or absf(_shares[_count] - share) > 0.0005:
		_changed = true
	_layers[_count] = pose
	_shares[_count] = share
	_shapes[_count] = _shape_of.get(shape, -1)
	_count += 1


## Takes hold of something new: the fingers start open and close around it.
func take_hold() -> void:
	_held = 0.0


## Lifts the fingers and puts them down again, one after the other.
func regrip() -> void:
	if _regrip >= REGRIP_TIME:
		_regrip = 0.0
	_wait = randf_range(REGRIP_WAIT.x, REGRIP_WAIT.y)


## Sets ease_off and open for this frame. tight is how hard the hand should hold
## on now, and let_go how far it is open. Small life is only for the own hands.
func settle(tight: float, let_go: float, alive: bool, delta: float) -> void:
	_held += delta
	tension = lerpf(tension, tight, 1.0 - exp(-(30.0 if tight > tension else 4.0) * delta))
	var calm := 1.0 - tension
	if alive:
		_time += delta
		_regrip += delta
		_wait -= delta * calm
		if _wait <= 0.0:
			regrip()
	for i: int in 5:
		var loose := RELAXED[i] * calm
		if alive:
			loose += calm * (0.09 * sin(_time * (0.83 + 0.11 * i) + 1.9 * i) + 0.05 * sin(_time * (2.1 - 0.13 * i) + 0.7 * i))
			var lifted := (_regrip - 0.07 * CLOSE_ORDER[i] * 10.0) / (REGRIP_TIME * 0.55)
			if lifted > 0.0 and lifted < 1.0:
				loose += 0.6 * calm * sin(lifted * PI)
		ease_off[i] = loose
		var closing := 0.0
		if _held < SETTLE_TIME * 2.0:
			var from := CLOSE_ORDER[i] * SETTLE_TIME
			closing = 1.0 - smoothstep(from, from + SETTLE_TIME * 0.62, _held)
		open[i] = maxf(closing * 0.7, let_go) * WIDEST


## Puts the fingers there.
func finish() -> void:
	if not _changed and is_equal_approx(squeeze, _shown_squeeze) and _is_near(ease_off, _shown_ease) and _is_near(open, _shown_open):
		return
	_changed = false
	_shown_squeeze = squeeze
	for i: int in 5:
		_shown_ease[i] = ease_off[i]
		_shown_open[i] = open[i]
	# The last grip that is more than half there says which way is loose.
	var main := 0
	for layer: int in _count:
		if _shares[layer] > 0.5:
			main = layer
	var first: Array = _known[_layers[0]]
	var own: Array = _known[_layers[main]]
	var grip: Array[Quaternion] = first[0]
	var loose: Array[Quaternion] = own[1]
	var pulled: Array[Quaternion] = own[2]
	for i: int in _bones.size():
		var finger := _finger_of[i]
		var now := grip[i]
		for layer: int in range(1, _count):
			now = now.slerp((_known[_layers[layer]][0] as Array[Quaternion])[i], _shares[layer])
		if loose:
			now *= Quaternion.IDENTITY.slerp(loose[i], ease_off[finger] * (1.0 - squeeze if finger == 0 else 1.0))
		if pulled and squeeze > 0.0 and finger == Finger.INDEX:
			now *= Quaternion.IDENTITY.slerp(pulled[i], squeeze)
		if open[finger] > 0.0:
			now = now.slerp(_rest[i], open[finger])
		_arm.set_bone_pose_rotation(_bones[i], now)
	_shape_glove()


## The glove is pressed flat only as far as the fingers hold on.
func _shape_glove() -> void:
	var opened := (open[Finger.MIDDLE] + open[Finger.RING]) * 0.5
	var left := 1.0
	for shape: int in _shape_of.size():
		var weight := 0.0
		left = 1.0 - opened
		for layer: int in range(_count - 1, -1, -1):
			if _shapes[layer] == shape:
				weight += left * _shares[layer]
			left *= 1.0 - _shares[layer]
		if absf(weight - _weights[shape]) > 0.001 or weight == 0.0 and _weights[shape] != 0.0:
			_weights[shape] = weight
			_mesh.set_blend_shape_value(shape, weight)


func _learn(pose: ArmPose) -> void:
	var grip := _locals(pose.turns)
	var out: Array[Array] = [grip]
	for other: Dictionary[String, Quaternion] in [pose.loose, pose.squeeze]:
		var change: Array[Quaternion] = []
		if other:
			var there := _locals(other)
			for i: int in grip.size():
				change.append(grip[i].inverse() * there[i])
		out.append(change)
	_known[pose] = out


## From turns in the axes of the arm to turns from bone to bone.
func _locals(turns: Dictionary[String, Quaternion]) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for bone: int in _bones:
		var parent := _arm.get_bone_parent(bone)
		out.append((_turned(parent, turns).inverse() * _turned(bone, turns)).get_rotation_quaternion())
	return out


func _turned(bone: int, turns: Dictionary[String, Quaternion]) -> Basis:
	return Basis(turns.get(_arm.get_bone_name(bone), Quaternion.IDENTITY)) * _arm.get_bone_global_rest(bone).basis


static func _is_near(a: PackedFloat32Array, b: PackedFloat32Array) -> bool:
	for i: int in a.size():
		if absf(a[i] - b[i]) > 0.002:
			return false
	return true
