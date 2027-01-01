class_name FallenBody
extends Node3D
## What is left of someone who was beaten: the body falls, lies there for a
## moment and is gone. Points joined by sticks, so it lands on whatever is
## below. Only for show, nothing can touch it.

const ARMS: PackedScene = preload("res://models/arms.tscn")
const LIE_TIME: float = 4.0
const SINK_TIME: float = 1.0
## After this long it has stopped moving, and costs nothing.
const SETTLE_TIME: float = 2.6
const MOST: int = 8
const GRAVITY: float = 17.0
## Share of the speed the body keeps.
const CARRY: float = 0.6
const MOST_SPEED: float = 13.0

enum { NECK, HEAD, SHOULDER_R, SHOULDER_L, HIP_R, HIP_L, ELBOW_R, ELBOW_L, HAND_R, HAND_L,
	KNEE_R, KNEE_L, FOOT_R, FOOT_L, GRIP, TIP, GRIP_L, TIP_L }
const THICKNESS: PackedFloat32Array = [0.10, 0.13, 0.11, 0.11, 0.12, 0.12, 0.06, 0.06, 0.05, 0.05, 0.08, 0.08, 0.09, 0.09, 0.05, 0.03, 0.05, 0.03]
## Pairs that keep their distance.
const STICKS: Array[Vector2i] = [
	Vector2i(SHOULDER_R, SHOULDER_L), Vector2i(HIP_R, HIP_L), Vector2i(SHOULDER_R, HIP_R), Vector2i(SHOULDER_L, HIP_L),
	Vector2i(SHOULDER_R, HIP_L), Vector2i(SHOULDER_L, HIP_R), Vector2i(NECK, SHOULDER_R), Vector2i(NECK, SHOULDER_L),
	Vector2i(NECK, HIP_R), Vector2i(NECK, HIP_L), Vector2i(HEAD, NECK),
	Vector2i(SHOULDER_R, ELBOW_R), Vector2i(SHOULDER_L, ELBOW_L), Vector2i(ELBOW_R, HAND_R), Vector2i(ELBOW_L, HAND_L),
	Vector2i(HIP_R, KNEE_R), Vector2i(HIP_L, KNEE_L), Vector2i(KNEE_R, FOOT_R), Vector2i(KNEE_L, FOOT_L), Vector2i(GRIP, TIP), Vector2i(GRIP_L, TIP_L)]
## Pairs that never get closer than this, so nothing folds up or crosses.
const APART: Array[Array] = [
	[HEAD, SHOULDER_R, 0.24], [HEAD, SHOULDER_L, 0.24], [HEAD, HIP_R, 0.62], [HEAD, HIP_L, 0.62],
	[KNEE_R, KNEE_L, 0.17], [FOOT_R, FOOT_L, 0.18], [FOOT_R, HIP_R, 0.56], [FOOT_L, HIP_L, 0.56],
	[KNEE_R, SHOULDER_R, 0.64], [KNEE_L, SHOULDER_L, 0.64], [HAND_R, SHOULDER_R, 0.26], [HAND_L, SHOULDER_L, 0.26],
	[ELBOW_R, HIP_L, 0.32], [ELBOW_L, HIP_R, 0.32], [ELBOW_R, ELBOW_L, 0.34]]
## The same for the arms, so they come to lie beside the body and not in it.
## They start out close together around a weapon, so this comes slowly.
const ARMS_APART: Array[Array] = [
	[HAND_R, HIP_R, 0.32], [HAND_L, HIP_L, 0.32], [HAND_R, HIP_L, 0.40], [HAND_L, HIP_R, 0.40],
	[HAND_R, SHOULDER_L, 0.46], [HAND_L, SHOULDER_R, 0.46], [HAND_R, SHOULDER_R, 0.42], [HAND_L, SHOULDER_L, 0.42],
	[HAND_R, HEAD, 0.30], [HAND_L, HEAD, 0.30], [HAND_R, NECK, 0.34], [HAND_L, NECK, 0.34], [HAND_R, HAND_L, 0.30],
	[HAND_R, KNEE_R, 0.24], [HAND_L, KNEE_L, 0.24], [HAND_R, KNEE_L, 0.24], [HAND_L, KNEE_R, 0.24],
	[ELBOW_R, HIP_R, 0.26], [ELBOW_L, HIP_L, 0.26], [ELBOW_R, HEAD, 0.30], [ELBOW_L, HEAD, 0.30]]
const PART_TIME: float = 0.9
## And never further apart than this, or the legs would do the splits.
const TOGETHER: Array[Array] = [[KNEE_R, KNEE_L, 0.52], [FOOT_R, FOOT_L, 0.80]]

## Arms mostly go where the chest goes: this much of what they do by themselves
## is lost each tick, and until they lie they are drawn to the sides.
const ARM_CALM: float = 0.30
const ARM_REST: float = 0.07
## Right elbow and hand from the middle of the shoulders, seen from the chest.
const ELBOW_PLACE: Vector3 = Vector3(0.29, -0.25, 0.02)
const HAND_PLACE: Vector3 = Vector3(0.33, -0.46, -0.14)

## Share of the normal speed it falls with.
var pace: float = 1.0

## Part of a tick that is still to come, while it is slower.
var _due: float = 0.0
var _at: PackedVector3Array
var _before: PackedVector3Array
## Where the points were a tick ago, for smooth drawing.
var _shown: PackedVector3Array
var _lengths: PackedFloat32Array = []
var _age: float = 0.0
## This side of the weapon ends up on top, like the pages of a book. Zero: it
## rolls onto its side.
var _weapon_top: Vector3 = Vector3.ZERO
## How high it lies.
var _weapon_high: float = 0.0
## Which way the floor faces under each hand, or zero in the air.
var _floor: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _body: BodyModel = BodyModel.new()
var _arms: Node3D = ARMS.instantiate() as Node3D
## The second is for who has one in each hand.
var _weapons: Array[Node3D] = [null, null]
## How each was held, and which way it pointed.
var _weapon_basis: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var _weapon_way: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]


## body is the one to take over from. weapon may be null; a copy of it falls too.
## along is the way it points, seen from itself.
static func drop(body: BodyModel, velocity: Vector3, color: Color, weapon: Node3D, along: Vector3 = Vector3.FORWARD, second: Node3D = null) -> FallenBody:
	var map := body.get_tree().get_first_node_in_group(&"match_points")
	var home: Node = map if map else body.get_tree().root
	var others := body.get_tree().get_nodes_in_group(&"fallen")
	if others.size() >= MOST:
		others[0].free()
	var fallen := FallenBody.new()
	home.add_child(fallen)
	fallen._take_over(body, velocity, color, [weapon, second], along)
	return fallen


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group(&"fallen")
	add_child(_body)
	add_child(_arms)
	WorldLook.apply(_arms)
	_body.wear(_arms)
	for rig: NodePath in [^"RightRig/Skeleton3D", ^"LeftRig/Skeleton3D"]:
		BodyModel.rest_fingers(_arms.get_node(rig) as Skeleton3D, 1.0)


func _take_over(body: BodyModel, velocity: Vector3, color: Color, weapons: Array[Node3D], along: Vector3) -> void:
	_at = body.joints()
	var facing := -body.global_basis.z
	_at.append_array(body.arms())
	_at.append_array(body.legs())
	var length := 0.6
	for i: int in 2:
		var weapon := weapons[i]
		if weapon:
			_weapons[i] = weapon.duplicate() as Node3D
			add_child(_weapons[i])
			_weapons[i].global_transform = weapon.global_transform
			_weapon_basis[i] = weapon.global_basis
			_weapon_way[i] = (weapon.global_basis * along).normalized()
			_at.append_array([weapon.global_position, weapon.global_position + _weapon_way[i] * length])
		else:
			_at.append_array([_at[HAND_R + i], _at[HAND_R + i] + facing * length])
	for stick: Vector2i in STICKS:
		_lengths.append(_at[stick.x].distance_to(_at[stick.y]))
	# The legs give way and the chest is knocked back.
	velocity = (velocity * CARRY).limit_length(MOST_SPEED)
	_before = _at.duplicate()
	var side := facing.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	var push := -facing * 0.9 + side * randf_range(0.2, 0.9)
	for i: int in _at.size():
		var own := velocity + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
		if i <= SHOULDER_L:
			own += push
		elif i in [HIP_R, HIP_L]:
			own += push * 0.6
		elif i in [KNEE_R, KNEE_L]:
			own += facing * 0.7
		elif i in [GRIP, GRIP_L]:
			own += Vector3.UP * 1.0 + facing * 0.8
		elif i in [TIP, TIP_L]:
			own += side * 3.0
		_before[i] -= own * Ticks.DELTA
	_shown = _at.duplicate()
	_body.paint(color, 0.0)
	_draw_now(0.0)


## For a weapon that is flat: which side ends on top, and how high it lies.
## Returns the one that falls.
func lay_weapon(top: Vector3, high: float) -> Node3D:
	_weapon_top = top
	_weapon_high = high
	return _weapons[0]


## A bullet throws it back, most of all where it hit. The rest is dragged along,
## and the legs come last. push is in metres per second.
func strike(hit: Vector3, push: Vector3) -> void:
	for i: int in _at.size():
		var near := exp(-_at[i].distance_squared_to(hit) / 0.18)
		if i in [ELBOW_R, ELBOW_L, HAND_R, HAND_L]:
			near = 0.0  # Or an arm in the way would whirl around.
		var share := 0.62 + 0.75 * near
		if i in [KNEE_R, KNEE_L, FOOT_R, FOOT_L]:
			share *= 0.45
		var own := push * share + Vector3.UP * push.length() * (0.30 + 0.12 * near)
		_before[i] -= own * Ticks.DELTA


## Where it is drawn now.
func middle() -> Vector3:
	var share := _drawn_share()
	return (_shown[NECK].lerp(_at[NECK], share) + _shown[HIP_R].lerp(_at[HIP_R], share) + _shown[HIP_L].lerp(_at[HIP_L], share)) / 3.0


## Between the last two ticks.
func _drawn_share() -> float:
	return clampf(_due + Engine.get_physics_interpolation_fraction() * pace, 0.0, 1.0)


func is_fresh() -> bool:
	return _age < 0.5


func _physics_process(delta: float) -> void:
	_due += pace
	if _due < 0.999:
		return
	_due -= 1.0
	_age += delta
	if _age > LIE_TIME + SINK_TIME:
		queue_free()
		return
	_shown = _at.duplicate()
	if _age > SETTLE_TIME:
		return
	# Comes to rest instead of twitching.
	var keep := lerpf(0.985, 0.90, smoothstep(1.2, SETTLE_TIME, _age))
	for i: int in _at.size():
		var now := _at[i]
		_at[i] = now + (now - _before[i]) * keep + Vector3.DOWN * GRAVITY * delta * delta
		_before[i] = now
	_calm_arms()
	for round: int in 5:
		_hold_together()
	_land()


func _calm_arms() -> void:
	var chest := _chest(_at)
	var turned := chest * _chest(_before).affine_inverse()
	var rest := ARM_REST * (1.0 - smoothstep(0.7, 1.3, _age))
	for i: int in [ELBOW_R, ELBOW_L, HAND_R, HAND_L]:
		_at[i] = _at[i].lerp(turned * _before[i], ARM_CALM)
		var place := ELBOW_PLACE if i <= ELBOW_L else HAND_PLACE
		if i in [ELBOW_L, HAND_L]:
			place.x = -place.x
		var fix := (chest * place - _at[i]) * rest
		_at[i] += fix
		_before[i] += fix


## Between the shoulders, with the neck up and the back at +Z.
static func _chest(points: PackedVector3Array) -> Transform3D:
	var right := (points[SHOULDER_R] - points[SHOULDER_L]).normalized()
	var up := points[NECK] - (points[HIP_R] + points[HIP_L]) * 0.5
	up = (up - right * up.dot(right)).normalized()
	return Transform3D(Basis(right, up, right.cross(up)), (points[SHOULDER_R] + points[SHOULDER_L]) * 0.5)


func _hold_together() -> void:
	for i: int in STICKS.size():
		_pull(STICKS[i].x, STICKS[i].y, _lengths[i], false)
	for pair: Array in APART:
		_pull(pair[0], pair[1], pair[2], true)
	for pair: Array in ARMS_APART:
		_part_slowly(pair[0], pair[1], pair[2] * smoothstep(0.0, PART_TIME, _age))
	for pair: Array in TOGETHER:
		if _at[pair[0]].distance_to(_at[pair[1]]) > pair[2]:
			_pull(pair[0], pair[1], pair[2], false)
	# Knees only bend forwards.
	var right := (_at[HIP_R] - _at[HIP_L]).normalized()
	var ahead := (_at[NECK] - (_at[HIP_R] + _at[HIP_L]) * 0.5).cross(right).normalized()
	for side: int in 2:
		var middle := (_at[HIP_R + side] + _at[FOOT_R + side]) * 0.5
		var bent := (_at[KNEE_R + side] - middle).dot(ahead)
		if bent < 0.02:
			# Pushes back on the others, so nothing gains speed.
			var fix := ahead * (0.02 - bent) * 0.3
			_at[KNEE_R + side] += fix
			_at[HIP_R + side] -= fix * 0.5
			_at[FOOT_R + side] -= fix * 0.5


func _pull(a: int, b: int, length: float, only_apart: bool) -> void:
	var way := _at[b] - _at[a]
	var now := maxf(way.length(), 0.001)
	if only_apart and now >= length:
		return
	var fix := way * ((now - length) / now * 0.5)
	_at[a] += fix
	_at[b] -= fix


## Moves them apart without giving them any speed. Mostly the hand gives way.
func _part_slowly(hand: int, from: int, length: float) -> void:
	var way := _at[hand] - _at[from]
	var now := way.length()
	if now >= length or now < 0.001:
		return
	var fix := way * ((length - now) / now)
	_at[hand] += fix * 0.8
	_before[hand] += fix * 0.8
	_at[from] -= fix * 0.2
	_before[from] -= fix * 0.2


## Points stop at walls and floors, and rub along them.
func _land() -> void:
	var space := get_world_3d().direct_space_state
	for i: int in _at.size():
		var from := _shown[i]
		var way := _at[i] - from
		var thick := THICKNESS[i]
		if way.length_squared() > 0.000001:
			var ray := PhysicsRayQueryParameters3D.create(from, _at[i] + way.normalized() * thick, MovementMotor.WORLD_MASK)
			_stop_at(i, space.intersect_ray(ray), thick)
		var down := PhysicsRayQueryParameters3D.create(_at[i] + Vector3.UP * 0.35, _at[i] + Vector3.DOWN * thick, MovementMotor.WORLD_MASK)
		var below := space.intersect_ray(down)
		_stop_at(i, below, thick)
		if i in [HAND_R, HAND_L]:
			_floor[i - HAND_R] = below.normal if below else Vector3.ZERO


func _stop_at(i: int, hit: Dictionary, thick: float) -> void:
	if hit.is_empty() or hit.normal == Vector3.ZERO:
		return
	var normal: Vector3 = hit.normal
	var inside := thick - (_at[i] - (hit.position as Vector3)).dot(normal)
	if inside <= 0.0:
		return
	_at[i] += normal * inside
	var speed := _at[i] - _before[i]
	var into := normal * speed.dot(normal)
	_before[i] = _at[i] - (speed - into) * 0.72


func _process(_delta: float) -> void:
	_draw_now(_drawn_share())


func _draw_now(share: float) -> void:
	var points := PackedVector3Array()
	var sunk := Vector3.DOWN * 0.7 * smoothstep(LIE_TIME, LIE_TIME + SINK_TIME, _age)
	for i: int in _at.size():
		points.append(_shown[i].lerp(_at[i], share) + sunk)
	_body.lie(points[NECK], points[HEAD], points.slice(SHOULDER_R, HIP_R), points.slice(HIP_R, ELBOW_R),
			points.slice(KNEE_R, FOOT_R), points.slice(FOOT_R, GRIP))
	for side: int in 2:
		var arm := _arms.get_node(^"RightRig/Skeleton3D" if side == 0 else ^"LeftRig/Skeleton3D") as Skeleton3D
		var elbow := points[ELBOW_R + side]
		var way := (points[HAND_R + side] - elbow).normalized()
		var up := Vector3.UP
		if _floor[side]:
			# Flat on the floor, palm down.
			up = _floor[side]
			way = (way - up * way.dot(up) * smoothstep(0.1, 0.4, _age)).normalized()
		if absf(way.dot(up)) > 0.95 or not way:
			up = -_body.global_basis.z if way else Vector3.RIGHT
			way = way if way else Vector3.FORWARD
		_body.lay_arm(arm, 1 if side == 0 else -1, points[SHOULDER_R + side], elbow, Transform3D(Basis.looking_at(way, up), points[HAND_R + side]))
	for i: int in 2:
		if not _weapons[i]:
			continue
		var way := (points[TIP + 2 * i] - points[GRIP + 2 * i]).normalized()
		# Rolls onto its side while it falls.
		var lying := smoothstep(0.1, 0.7, _age) * 1.45
		var turned := Basis(way, lying) * Basis(Quaternion(_weapon_way[i], way)) * _weapon_basis[i]
		var at := points[GRIP + 2 * i]
		if _weapon_top and i == 0:
			turned = Basis(Quaternion(_weapon_way[i], way)) * _weapon_basis[i]
			var flat := smoothstep(0.1, 0.7, _age)
			var up := (turned * _weapon_top).normalized()
			if up.dot(Vector3.UP) > -0.99:
				turned = Basis(Quaternion.IDENTITY.slerp(Quaternion(up, Vector3.UP), flat)) * turned
			at += Vector3.DOWN * (THICKNESS[GRIP] - _weapon_high) * flat
		_weapons[i].global_transform = Transform3D(turned, at)
