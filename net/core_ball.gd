class_name CoreBall
extends RefCounted
## The loose core in the air and on the floor. The host decides with it, and
## whoever threw the core runs the same steps ahead on their own computer.

const WORLD_MASK: int = 1
## The invisible walls above the edge of a map keep the core in as well.
const SOLID_MASK: int = WORLD_MASK | SkyWalls.SKY_LAYER
const FLOOR: float = 0.7
## Slower than this into the floor, it rolls instead of bouncing.
const ROLL_SPEED: float = 2.0
const STOP_SPEED: float = 0.15
## Someone further to the side than this is not steered to any more.
const PASSED_BY: float = PI / 3.0

var position: Vector3
var velocity: Vector3
var ticks: int = 0
## Only a throw flies straight at first.
var straight_ticks: int = 0
var bounced: bool = false


func throw(from: Vector3, with: Vector3, straight: float = 0.0) -> void:
	position = from
	velocity = with
	ticks = 0
	straight_ticks = Ticks.from_seconds(straight)
	bounced = false


## Turns sideways towards a place, by this angle at most. How high it goes is
## up to the thrower.
func steer(toward: Vector3, most: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var way := Vector3(toward.x - position.x, 0.0, toward.z - position.z)
	if bounced or flat.length() < 1.0 or way.length() < 0.5:
		return
	var angle := flat.signed_angle_to(way, Vector3.UP)
	if absf(angle) < PASSED_BY:
		velocity = velocity.rotated(Vector3.UP, clampf(angle, -most, most))


func tick(space: PhysicsDirectSpaceState3D, tuning: CoreTuning) -> void:
	ticks += 1
	if ticks > straight_ticks:
		velocity.y -= tuning.gravity * Ticks.DELTA
		velocity *= maxf(0.0, 1.0 - tuning.drag * Ticks.DELTA)
	_push_out(space, tuning)
	var left := 1.0
	for i: int in 3:  # Into a corner and out again.
		var motion := velocity * Ticks.DELTA * left
		if motion.length() < 0.0001:
			return
		var query := _query(tuning, motion)
		var shares := space.cast_motion(query)
		position += motion * shares[0]
		if shares[0] >= 1.0:
			return
		left *= 1.0 - shares[0]
		_bounce(_normal(space, query, motion * (shares[1] - shares[0])), tuning)


## A ball that is a little inside something would fall right through it.
func _push_out(space: PhysicsDirectSpaceState3D, tuning: CoreTuning) -> void:
	var rest := space.get_rest_info(_query(tuning, Vector3.ZERO))
	if rest.is_empty():
		return
	var normal: Vector3 = rest.normal
	var deep := tuning.radius - (position - (rest.point as Vector3)).dot(normal)
	if deep > 0.0:
		position += normal * (deep + 0.002)


func _query(tuning: CoreTuning, motion: Vector3) -> PhysicsShapeQueryParameters3D:
	var ball := SphereShape3D.new()
	ball.radius = tuning.radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = position
	query.motion = motion
	query.collision_mask = SOLID_MASK
	return query


func _normal(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, into: Vector3) -> Vector3:
	query.transform.origin = position + into
	query.motion = Vector3.ZERO
	query.margin = 0.02
	return space.get_rest_info(query).get("normal", -velocity.normalized())


func _bounce(normal: Vector3, tuning: CoreTuning) -> void:
	straight_ticks = 0
	bounced = true
	position += normal * 0.002
	var into := velocity.dot(normal)
	if into >= 0.0:
		return
	var along := velocity - normal * into
	if normal.y > FLOOR and into > -ROLL_SPEED:
		velocity = along * maxf(0.0, 1.0 - tuning.rolling_drag * Ticks.DELTA)
		if velocity.length() < STOP_SPEED:
			velocity = Vector3.ZERO
		return
	velocity = along * (tuning.grip if normal.y > FLOOR else 1.0) - normal * into * (tuning.bounciness if normal.y > FLOOR else tuning.wall_bounciness)
