class_name ThrownView
extends HandsView
## The shuriken and the bola in the right hand: ready, thrown, and the next one
## drawn. The left hand hangs. Starts from the throw itself, so other players
## look the same. Only reads the simulation and never changes it.

## Poses of the right hand, see HandsView.hand_at().
const STAR_READY: Array[Vector3] = [Vector3(0.235, -0.205, -0.35), Vector3(-0.80, 0.50, 0.0), Vector3(-0.10, 0.10, -1.0), Vector3(0.34, -0.50, 0.02)]
const STAR_FLUNG: Array[Vector3] = [Vector3(0.085, -0.155, -0.56), Vector3(-0.35, -0.90, 0.0), Vector3(0.10, 0.02, -1.0), Vector3(0.30, -0.42, -0.14)]
const BOLA_READY: Array[Vector3] = [Vector3(0.235, -0.075, -0.37), Vector3(-1.0, 0.0, -0.15), Vector3(-0.15, 0.30, -1.0), Vector3(0.36, -0.42, -0.03)]
const BOLA_FLUNG: Array[Vector3] = [Vector3(0.105, -0.085, -0.57), Vector3(-0.75, -0.65, -0.10), Vector3(-0.05, -0.20, -1.0), Vector3(0.32, -0.34, -0.14)]
## Out of sight, where the next one comes from.
const POUCH: Array[Vector3] = [Vector3(0.27, -0.50, -0.25), Vector3(-0.60, -0.70, 0.0), Vector3(-0.20, -0.30, -1.0), Vector3(0.36, -0.68, 0.08)]
## Empty and at ease, until there is another bola.
const EMPTY: Array[Vector3] = [Vector3(0.245, -0.315, -0.38), Vector3(-0.85, -0.45, 0.10), Vector3(-0.25, 0.20, -1.0), Vector3(0.35, -0.58, 0.02)]

const STAR_HOLD: ArmPose = preload("res://models/arm_poses/star_right.tres")
const BOLA_HOLD: ArmPose = preload("res://models/arm_poses/bola_right.tres")
const OPENED: ArmPose = preload("res://models/arm_poses/cast_right.tres")

## Others hold them lower, in front of the chest and not of the face.
const BESIDE: Vector3 = Vector3(0.02, -0.17, 0.05)

const FLING_TIME: float = 0.055
const FOLLOW_UNTIL: float = 0.12
## The bola comes up this long before it can be thrown, and is whirled once.
const DRAW_TIME: float = 0.55
const WHIRL_TIME: float = 0.55
## Radians per second around the hand.
const WHIRL_SPEED: float = 15.0

## The balls on their cords: how far down they hang and how much they slow down.
const CORDS: Array[NodePath] = [^"Cord1", ^"Cord2", ^"Cord3"]
const GRAVITY: float = 9.8
const DRAG: float = 3.2
const BALL: float = 0.040
## They never swing higher than this towards the eyes.
const MOST_SWING: float = deg_to_rad(62.0)

## Seconds since the last throw of each. Goes on while it is put away.
var _since_star: float = 100.0
var _since_bola: float = 100.0
var _whirl: float = WHIRL_TIME
var _grip: ArmPose = STAR_HOLD
var _opened: float = 0.0
var _time: float = 0.0
## Where the balls hang from the knot, and where they were a frame ago. In the
## world, so that every step and turn swings them.
var _rest: PackedVector3Array = []
var _balls: PackedVector3Array = []
var _before: PackedVector3Array = []

@onready var star: Node3D = $Star
@onready var bola: Node3D = $Bola
@onready var _cords: Array[Node3D] = [$Bola/Cord1, $Bola/Cord2, $Bola/Cord3]
@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")


func _ready() -> void:
	for cord: Node3D in _cords:
		var box := (cord as MeshInstance3D).get_aabb()
		# The ball is the lowest and widest part of its cord.
		var middle := box.get_center()
		_rest.append(Vector3(middle.x, box.position.y + 0.028, middle.z))
	_hang_left()
	await _player.ready
	_player.weapons.projectile_launched.connect(_on_launched)
	_player.health.died.connect(func() -> void:
		_since_star = 100.0
		_since_bola = 100.0)


## Called by WeaponView every frame, before the arms. kit is what is in the hand.
func pose(in_hand: bool, kit: int, delta: float) -> void:
	_since_star += delta
	_since_bola += delta
	var holds := in_hand and kit in [WeaponHolder.Kit.SHURIKEN, WeaponHolder.Kit.BOLA]
	var is_bola := kit == WeaponHolder.Kit.BOLA
	if holds and not (visible and bola_out() == is_bola):
		_balls.clear()
		if is_bola and _since_bola > _player.weapons.bola.tuning.cooldown:
			_start_whirl()
	visible = holds
	if not holds:
		return
	_time += delta
	if is_bola:
		_pose_bola(delta)
	else:
		_pose_star()


## True while this is the bola, even with an empty hand.
func bola_out() -> bool:
	return _grip == BOLA_HOLD


## Where the thrown one leaves the hand, in the world.
func start() -> Vector3:
	return (bola if bola_out() else star).global_position


func close_fingers(right_fingers: HandFingers, left_fingers: HandFingers) -> void:
	super(right_fingers, left_fingers)
	right_fingers.start(_grip, &"")
	right_fingers.mix(OPENED, _opened)


func _pose_star() -> void:
	_grip = STAR_HOLD
	bola.visible = false
	var full := _player.weapons.shuriken.tuning.cooldown
	var drawn := FOLLOW_UNTIL + (full - FOLLOW_UNTIL) * 0.45
	star.visible = _since_star >= drawn
	_fling(STAR_READY, STAR_FLUNG, _since_star, drawn, full)
	star.transform = right * STAR_HOLD.hand.affine_inverse()


func _pose_bola(delta: float) -> void:
	_grip = BOLA_HOLD
	star.visible = false
	var full := _player.weapons.bola.tuning.cooldown
	var comes := full - DRAW_TIME
	var was := bola.visible
	bola.visible = _since_bola >= comes
	if bola.visible and not was and _since_bola < full:
		_balls.clear()
		_start_whirl()
	if _since_bola < comes:
		# Thrown, then empty for a long while.
		var back := smoothstep(FOLLOW_UNTIL, 0.55, _since_bola)
		var gone := smoothstep(comes - 0.25, comes, _since_bola)
		_between(BOLA_READY, BOLA_FLUNG, smoothstep(-0.03, FLING_TIME, _since_bola))
		var low := hand_at(EMPTY).interpolate_with(hand_at(POUCH), gone)
		right = right.interpolate_with(low, back)
		right_elbow = right_elbow.lerp(elbow_at(EMPTY).lerp(elbow_at(POUCH), gone), back)
		_opened = lerpf(0.9 * smoothstep(-0.03, 0.04, _since_bola), 0.35, back)
		tight = 1.0 - back
	else:
		_between(POUCH, BOLA_READY, smoothstep(comes, full - 0.18, _since_bola))
		_opened = 0.0
		tight = 0.8  # It is small, so the fingers stay on it.
	_sway()
	_whirl += delta
	# The hand leads the circle the balls fly in.
	var turning := _whirl_share()
	var angle := _whirl * WHIRL_SPEED
	right.origin += Vector3(cos(angle), 0.0, sin(angle)) * 0.016 * turning
	bola.transform = right * BOLA_HOLD.hand.affine_inverse()
	if bola.visible:
		_swing(delta, turning)


## Forward, open, down to the pouch and back up with the next one.
func _fling(from: Array[Vector3], to: Array[Vector3], since: float, drawn: float, full: float) -> void:
	if since < drawn:
		_between(from, to, smoothstep(-0.03, FLING_TIME, since))
		var down := smoothstep(FOLLOW_UNTIL, drawn, since)
		right = right.interpolate_with(hand_at(POUCH), down)
		right_elbow = right_elbow.lerp(elbow_at(POUCH), down)
		_opened = smoothstep(-0.03, 0.03, since) * (1.0 - smoothstep(0.6, 1.0, down))
		tight = 1.0
	else:
		_between(POUCH, from, smoothstep(drawn, full, since))
		_opened = 0.0
		tight = 0.8  # It is small, so the fingers stay on it.
	_sway()


func _sway() -> void:
	right.origin += Vector3(0.002 * sin(_time * 1.3), 0.003 * sin(_time * 1.8), 0.0)
	if _view.is_remote:
		# Not when they look down: there is the belly.
		right.origin += BESIDE * (1.0 - 0.7 * _opened) * clampf(1.0 + _player.input.pitch / 0.5, 0.0, 1.0)


# --- The balls ---

## Lays the cords of one that fell side by side, so that it is flat.
static func spread(fallen: Node3D) -> void:
	for i: int in 3:
		var cord := fallen.get_node("Cord%d" % (i + 1)) as Node3D
		cord.basis = Basis(Vector3.BACK, (i - 1) * 0.45)


func _start_whirl() -> void:
	_whirl = 0.0
	_play($Whirl)


func _whirl_share() -> float:
	return smoothstep(0.0, 0.10, _whirl) * (1.0 - smoothstep(WHIRL_TIME * 0.6, WHIRL_TIME, _whirl))


func _swing(delta: float, turning: float) -> void:
	var knot := bola.global_transform.orthonormalized()
	var fresh := _balls.size() != _rest.size() or _balls[0].distance_to(knot.origin) > 1.0
	if fresh:
		_balls.resize(_rest.size())
		for i: int in _rest.size():
			_balls[i] = knot.origin + Vector3.DOWN * _rest[i].length() + Vector3(_rest[i].x, 0.0, _rest[i].z)
		_before = _balls.duplicate()
	# Small steps, and never a big one after a hitch.
	var left_time := minf(delta, 0.05)
	while left_time > 0.0001:
		var step := minf(left_time, 1.0 / 120.0)
		left_time -= step
		for i: int in _balls.size():
			var at := _balls[i]
			var speed := (at - _before[i]) * exp(-DRAG * step)
			_before[i] = at
			_balls[i] = knot.origin + (at + speed + Vector3.DOWN * GRAVITY * step * step - knot.origin).normalized() * _rest[i].length()
		for pair: Vector2i in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(0, 2)]:
			var apart := _balls[pair.y] - _balls[pair.x]
			var near := apart.length()
			if near < BALL and near > 0.0001:
				apart *= (BALL - near) / near * 0.5
				_balls[pair.x] -= apart
				_balls[pair.y] += apart
	var camera := knot.basis * BOLA_HOLD.hand.basis * right.basis.orthonormalized().inverse()
	for i: int in _balls.size():
		var way := (knot.basis.inverse() * (_balls[i] - knot.origin)).normalized()
		if turning > 0.0:
			var angle := _whirl * WHIRL_SPEED + TAU * i / 3.0 * 0.35
			var out := (knot.basis.inverse() * camera * Vector3(cos(angle) * 0.75, -0.80, sin(angle) * 0.75)).normalized()
			way = way.slerp(out, turning)
		var rest := _rest[i].normalized()
		var turn := Quaternion(rest, way)
		if turn.get_angle() > MOST_SWING:
			turn = Quaternion(turn.get_axis(), MOST_SWING)
		_cords[i].transform = Transform3D(Basis(turn), Vector3.ZERO)
		if turning > 0.0:
			_balls[i] = knot * (turn * _rest[i])


func _on_launched(kind: ProjectileData.Kind) -> void:
	if kind == ProjectileData.Kind.SHURIKEN:
		_since_star = 0.0
		_play($StarThrow)
	elif kind == ProjectileData.Kind.BOLA:
		_since_bola = 0.0
		_play($BolaThrow)
