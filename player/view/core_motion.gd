class_name CoreMotion
extends RefCounted
## Carrying the core: the weapon goes down, the right hand catches the core,
## holds it, throws it or loses it, and the weapon comes back up. Everything
## follows from carry_ticks, so it works the same for other players. Only
## whether the core was thrown or knocked loose comes from a signal.
## Only for show.

## Seconds since the core is in hand.
const WEAPON_DOWN: float = 0.10
const HAND_THERE: float = 0.07
const CATCH_TIME: float = 0.09
## Seconds since it is gone, if the weapon takes USUAL_REARM to come back.
const USUAL_REARM: float = 0.35
const HAND_BACK: Vector2 = Vector2(0.23, 0.32)
const WEAPON_UP: Vector2 = Vector2(0.20, 0.34)
## Far enough that no weapon can be seen any more.
const DOWN: Vector3 = Vector3(0.0, -0.46, 0.10)
const DOWN_TURN: float = deg_to_rad(-30.0)

## Your own core is drawn smaller, or it would fill the view.
const RADIUS: float = 0.28
const OWN_SCALE: float = 0.6
## The middle of the core in camera space, the way from the palm to there, and
## the way the fingers point.
const AT: Vector3 = Vector3(0.265, -0.215, -0.620)
const PALM: Vector3 = Vector3(-0.42, 0.50, -0.76)
const FINGERS: Vector3 = Vector3(-0.35, 0.80, -0.35)
const ELBOW: Vector3 = Vector3(0.44, -0.62, -0.06)
## It swings around here when the body moves.
const PIVOT: Vector3 = Vector3(0.32, -0.55, -0.05)
## The same for other players, from the right shoulder, turned like the body.
const BESIDE_AT: Vector3 = Vector3(0.25, -0.12, -0.42)
const BESIDE_PALM: Vector3 = Vector3(-0.30, 0.82, -0.40)
const BESIDE_FINGERS: Vector3 = Vector3(-0.10, 0.45, -0.90)

## Keys in camera space as [seconds, wrist, way out of the palm, fingers].
const THROW: Array[Array] = [
	[0.045, Vector3(0.250, -0.120, -0.400), Vector3(-0.15, 0.10, -1.0), Vector3(-0.05, 1.0, 0.0)],
	[0.110, Vector3(0.140, -0.110, -0.640), Vector3(0.0, -0.70, -0.70), Vector3(-0.10, 0.70, -0.75)],
	[0.180, Vector3(0.150, -0.240, -0.600), Vector3(0.0, -1.0, 0.10), Vector3(-0.10, -0.25, -1.0)],
	[0.270, Vector3(0.300, -0.620, -0.360), Vector3(0.0, -1.0, 0.0), Vector3(-0.10, 0.0, -1.0)]]
const LOSE: Array[Array] = [
	[0.060, Vector3(0.400, -0.190, -0.340), Vector3(-0.60, 0.20, -0.75), Vector3(0.25, 0.95, -0.10)],
	[0.140, Vector3(0.410, -0.230, -0.370), Vector3(-0.60, 0.10, -0.75), Vector3(0.20, 0.95, -0.25)],
	[0.270, Vector3(0.320, -0.620, -0.340), Vector3(-0.3, -1.0, 0.0), Vector3(-0.10, 0.0, -1.0)]]
const RAISED_ELBOW: Vector3 = Vector3(0.36, -0.42, -0.02)

## In the space of the hand model: the middle of the palm, and the space between
## the wrist's height and what the palm lies on.
const PALM_MIDDLE: Vector3 = Vector3(0.002, 0.0, -0.068)
const PALM_DEPTH: float = 0.020
## Where the fingers point when they are spread, on a right hand.
const SPREAD: Dictionary[String, Vector3] = {
	"thumb": Vector3(-1.0, 0.0, -0.55), "index": Vector3(-0.36, 0.0, -1.0), "middle": Vector3(-0.08, 0.0, -1.0),
	"ring": Vector3(0.20, 0.0, -1.0), "little": Vector3(0.50, 0.0, -1.0)}
const FINGERTIP: float = 0.022

## True while anything here is to be seen.
var active: bool = false
var has_core: bool = false
## 0 to 1: the weapon is out of the way, and hidden once it is all the way down.
var away: float = 0.0
var weapon_hidden: bool = false
## 0 is the weapon in the right hand, 1 is the core.
var hand: float = 0.0
## 0 to 1: the fingers have let go.
var open: float = 0.0
## 1 while the elbow is up for the throw.
var raised: float = 0.0
## Knocked out of the hand and not thrown.
var knocked: bool = false
## 0 to 1: nobody has weapons here, and the right hand has nothing to do.
var empty: float = 0.0

var _gone: float = 0.0
var _caught: Vector3 = Vector3.ZERO
var _moved: Vector3 = Vector3.ZERO
var _turned: Vector3 = Vector3.ZERO
var _low: float = 0.0
var _float: float = 0.0


func update(player: Player, delta: float) -> void:
	var ticks := player.weapons.data.carry_ticks
	var fraction := Engine.get_physics_interpolation_fraction()
	active = player.weapons.is_unarmed()
	has_core = ticks > 0
	hand = 0.0
	open = 0.0
	raised = 0.0
	var down := 0.0
	if has_core:
		var time := (ticks - 1 + fraction) * Ticks.DELTA
		down = smoothstep(0.0, WEAPON_DOWN, time)
		hand = smoothstep(0.0, HAND_THERE, time)
		# Comes in from ahead, and the hand gives way.
		var give := time / CATCH_TIME * exp(1.0 - time / CATCH_TIME)
		_caught = Vector3(-0.05, 0.05, -0.30) * (1.0 - smoothstep(0.0, 0.06, time)) + Vector3(0.015, -0.050, 0.085) * give
		empty = 0.0
	elif ticks != 0:
		var rearm := player.weapons.core_tuning.rearm_time
		_gone = maxf(0.0, rearm + (ticks + fraction) * Ticks.DELTA) * USUAL_REARM / maxf(rearm, 0.01)
		down = 1.0 - smoothstep(WEAPON_UP.x, WEAPON_UP.y, _gone)
		hand = 1.0 - smoothstep(HAND_BACK.x, HAND_BACK.y, _gone)
		open = smoothstep(0.0, 0.04, _gone)
		raised = smoothstep(0.0, 0.05, _gone) * (1.0 - smoothstep(0.14, 0.26, _gone))
	if WeaponHolder.nobody_armed:
		if ticks >= 0:
			_gone = 10.0
		empty = 0.0 if has_core else smoothstep(0.18, 0.30, _gone)
		away = 1.0
		hand = 1.0
		weapon_hidden = true
		return
	empty = 0.0
	# After a respawn the weapon still comes up from below.
	away = maxf(down, move_toward(away, 0.0, delta / WEAPON_DOWN))
	weapon_hidden = active and away > 0.995


## How the body moves the core along. Call after WeaponMotion.
func sway(player: Player, motion: WeaponMotion, delta: float) -> void:
	# It is heavy: it hangs back when the body goes up or comes down.
	var rise := 0.0 if player.motor.data.grounded else clampf(player.motor.data.velocity.y, -9.0, 9.0)
	_float = WeaponMotion._ease(_float, -0.0045 * rise, 11.0, delta)
	_low = maxf(motion.slide, motion.crouch)
	# A ledge needs only the left hand, so the core stays in view.
	_moved = motion.offset * 1.15 - Vector3(0.07, -0.25, 0.10) * 0.75 * motion.climb + Vector3(0.0, _float, 0.0)
	_turned = motion.turn * 0.5
	# Never in front of the crosshair.
	_moved = Vector3(maxf(_moved.x, -0.015), minf(_moved.y, 0.03), _moved.z)
	_turned = Vector3(minf(_turned.x, 0.05), minf(_turned.y, 0.04), _turned.z)


## The core in camera space.
func held() -> Transform3D:
	var turn := Basis.from_euler(_turned)
	return Transform3D(turn, PIVOT + turn * (AT - PIVOT) + _moved + _caught)


## The core next to another player, seen from their right shoulder.
func held_beside() -> Transform3D:
	return Transform3D(Basis.IDENTITY, BESIDE_AT + Vector3(0.05, 0.14, -0.04) * _low + _moved * 0.7 + _caught * 0.8)


## The right hand on a core of this size.
static func hand_on(core: Transform3D, radius: float, palm: Vector3, fingers: Vector3) -> Transform3D:
	var turn := core.basis * _hand_turn(palm, fingers)
	return Transform3D(turn, core.origin - turn * _core_from_hand(radius))


## The right hand after the core is gone. from is where it held the core.
func empty_hand(from: Transform3D, camera: Transform3D) -> Transform3D:
	var start := 0.0
	var before := from
	for key: Array in LOSE if knocked else THROW:
		var next := camera * Transform3D(_hand_turn(key[2], key[3]), key[1])
		if _gone < key[0]:
			var share := (_gone - start) / (float(key[0]) - start)
			return before.interpolate_with(next, share if start == 0.0 else smoothstep(0.0, 1.0, share))
		start = key[0]
		before = next
	return before


## Each finger lies on a ball of this size, joint after joint. A huge one gives
## a flat, open hand.
static func spread_hand(arm: Skeleton3D, radius: float) -> ArmPose:
	var pose := ArmPose.new()
	# Bones with lower numbers of x are on the thumb's side of a right hand.
	var mirror := Vector3(-signf(arm.get_bone_global_rest(arm.find_bone("index_1")).origin.x), 1.0, 1.0)
	var middle := _core_from_hand(radius) * mirror
	for finger: String in SPREAD:
		var way := SPREAD[finger].normalized() * mirror
		var at := arm.get_bone_global_rest(arm.find_bone(finger + "_1")).origin
		for joint: int in [1, 2, 3]:
			var bone := "%s_%d" % [finger, joint]
			var rest := arm.get_bone_global_rest(arm.find_bone(bone))
			var length := FINGERTIP
			if joint < 3:
				length = rest.origin.distance_to(arm.get_bone_global_rest(arm.find_bone("%s_%d" % [finger, joint + 1])).origin)
			# Turned so that the next joint is right above the ball.
			var out := at - middle
			var far := out.length()
			var goal := radius + (0.014 if finger == "thumb" else 0.012) - 0.001 * joint
			var lean := clampf((goal * goal - far * far - length * length) / (2.0 * far * length), -1.0, 1.0)
			out /= far
			way = out * lean + (way - out * way.dot(out)).normalized() * sqrt(1.0 - lean * lean)
			pose.turns[bone] = Quaternion(rest.basis.y.normalized(), way.normalized())
			at += way * length
	return pose


## The elbow of an arm with these joints, bent towards pole.
static func elbow_between(shoulder: Vector3, wrist: Vector3, pole: Vector3) -> Vector3:
	var upper := BodyModel.UPPER_ARM
	var fore := ArmView.FOREARM
	var way := (wrist - shoulder).normalized()
	var length := clampf(shoulder.distance_to(wrist), fore - upper + 0.01, fore + upper - 0.005)
	var share := (upper * upper - fore * fore + length * length) / (2.0 * length)
	return shoulder + way * share + (pole - way * pole.dot(way)).normalized() * sqrt(maxf(0.0, upper * upper - share * share))


static func _core_from_hand(radius: float) -> Vector3:
	return PALM_MIDDLE + Vector3.DOWN * (radius + PALM_DEPTH)


## The palm of the hand model faces down and its fingers point forward.
static func _hand_turn(palm: Vector3, fingers: Vector3) -> Basis:
	var up := -palm.normalized()
	var back := -(fingers - up * fingers.dot(up)).normalized()
	return Basis(up.cross(back), up, back)
