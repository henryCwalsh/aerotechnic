class_name KnifeMotion
extends RefCounted
## How the butterfly knife moves: opening it when it is taken out, and the trick
## of a right click. Rows of moments with a smooth way through all of them.
## Only numbers, PenView puts the parts there. Only for show.

## A moment: [seconds, middle of the fist, where the mouthpiece points, the
## elbow, the blade, the free handle and the whole knife in degrees, how far
## index, middle, ring, little finger and thumb are open]. In camera space.
## The blade goes from 0, open, over the front to -180, beside the held handle.
## The free handle is at 0 in the fist, -180 up along the blade, -360 in the
## fist again with the blade closed between both.
const FIST: int = 1
const ALONG: int = 2
const ELBOW: int = 3
const BLADE: int = 4
const HANDLE: int = 5
const SPIN: int = 6
const FINGERS: int = 7

const REST: Array = [Vector3(0.165, -0.200, -0.41), Vector3(-0.16, 0.98, -0.06), Vector3(0.30, -0.45, -0.04)]

const OPENING: Array[Array] = [
	# Up from below, closed, with the thumb side leaning in.
	[0.00, Vector3(0.190, -0.330, -0.38), Vector3(0.20, 0.95, 0.25), Vector3(0.34, -0.60, -0.04), -180, -360, 0, [0.0, 0.0, 0.0, 0.0, 0.0]],
	[0.10, Vector3(0.155, -0.185, -0.41), Vector3(0.14, 0.97, 0.22), Vector3(0.32, -0.46, -0.05), -180, -350, 0, [0.15, 0.5, 0.6, 0.7, 0.1]],
	# The free handle is thrown over the top.
	[0.21, Vector3(0.140, -0.150, -0.42), Vector3(-0.08, 0.99, -0.06), Vector3(0.32, -0.41, -0.05), -176, -200, 0, [0.3, 0.8, 0.9, 0.9, 0.1]],
	# The wrist snaps back, and the blade comes after it.
	[0.30, Vector3(0.135, -0.150, -0.42), Vector3(-0.42, 0.86, -0.30), Vector3(0.32, -0.41, -0.05), -80, -185, 0, [0.3, 0.8, 0.9, 0.9, 0.1]],
	[0.38, Vector3(0.140, -0.165, -0.42), Vector3(-0.30, 0.94, -0.16), Vector3(0.31, -0.42, -0.05), 0, -95, 0, [0.15, 0.6, 0.7, 0.7, 0.05]],
	[0.46, Vector3(0.158, -0.206, -0.41), Vector3(-0.10, 0.98, 0.02), Vector3(0.30, -0.45, -0.04), 0, 0, 0, [0.05, 0.2, 0.25, 0.3, 0.0]],
	[0.62, REST[0], REST[1], REST[2], 0, 0, 0, [0.0, 0.0, 0.0, 0.0, 0.0]],
]

const TRICK: Array[Array] = [
	[0.00, REST[0], REST[1], REST[2], 0, 0, 0, [0.0, 0.0, 0.0, 0.0, 0.0]],
	# Leaning back for it.
	[0.13, Vector3(0.155, -0.190, -0.40), Vector3(0.06, 0.97, 0.18), Vector3(0.31, -0.44, -0.04), 0, -15, 0, [0.1, 0.5, 0.6, 0.7, 0.05]],
	# The free handle over the top, then the blade down with it.
	[0.27, Vector3(0.135, -0.155, -0.42), Vector3(-0.16, 0.97, -0.20), Vector3(0.32, -0.41, -0.05), -12, -170, 0, [0.3, 0.8, 0.9, 0.9, 0.1]],
	[0.38, Vector3(0.128, -0.150, -0.43), Vector3(-0.34, 0.88, -0.34), Vector3(0.32, -0.41, -0.05), -120, -296, 0, [0.4, 0.9, 0.95, 0.95, 0.1]],
	[0.45, Vector3(0.130, -0.162, -0.42), Vector3(-0.28, 0.93, -0.20), Vector3(0.32, -0.41, -0.05), -180, -360, 0, [0.25, 0.6, 0.7, 0.7, 0.1]],
	# Caught, and thrown open again.
	[0.55, Vector3(0.132, -0.158, -0.42), Vector3(0.02, 0.98, 0.12), Vector3(0.32, -0.41, -0.05), -180, -345, 0, [0.15, 0.5, 0.6, 0.6, 0.1]],
	[0.66, Vector3(0.126, -0.146, -0.42), Vector3(-0.10, 0.99, -0.06), Vector3(0.32, -0.41, -0.05), -172, -195, 0, [0.3, 0.8, 0.9, 0.9, 0.1]],
	[0.75, Vector3(0.118, -0.140, -0.43), Vector3(-0.30, 0.92, -0.25), Vector3(0.31, -0.42, -0.07), -70, -178, 0, [0.3, 0.8, 0.9, 0.9, 0.1]],
	[0.83, Vector3(0.114, -0.140, -0.43), Vector3(-0.14, 0.98, -0.10), Vector3(0.30, -0.44, -0.10), 0, -80, 0, [0.2, 0.6, 0.7, 0.7, 0.2]],
	[0.91, Vector3(0.110, -0.138, -0.43), Vector3(0.12, 0.98, -0.02), Vector3(0.28, -0.47, -0.14), 0, 0, 0, [0.3, 0.6, 0.7, 0.7, 0.5]],
	# Once around over the open palm.
	[1.00, Vector3(0.104, -0.130, -0.43), Vector3(0.38, 0.90, 0.0), Vector3(0.26, -0.50, -0.20), 0, 0, -50, [0.8, 1.0, 1.0, 1.0, 0.9]],
	[1.15, Vector3(0.100, -0.122, -0.43), Vector3(0.62, 0.76, 0.0), Vector3(0.25, -0.52, -0.25), 0, 0, -215, [0.9, 1.0, 1.0, 1.0, 1.0]],
	[1.29, Vector3(0.100, -0.126, -0.43), Vector3(0.66, 0.74, 0.0), Vector3(0.25, -0.52, -0.25), 0, 0, -350, [0.5, 0.8, 0.8, 0.8, 0.6]],
	# Caught and shown, with the free handle hanging out.
	[1.42, Vector3(0.100, -0.124, -0.43), Vector3(0.60, 0.79, 0.0), Vector3(0.25, -0.52, -0.25), 0, -62, -360, [0.05, 0.15, 0.25, 0.3, 0.0]],
	[1.58, Vector3(0.102, -0.120, -0.43), Vector3(0.56, 0.82, 0.0), Vector3(0.25, -0.52, -0.25), 0, -84, -360, [0.05, 0.1, 0.2, 0.25, 0.0]],
	[1.80, Vector3(0.106, -0.120, -0.43), Vector3(0.52, 0.85, 0.0), Vector3(0.25, -0.52, -0.24), 0, -74, -360, [0.05, 0.15, 0.25, 0.3, 0.0]],
	# Snapped shut on the way down.
	[1.92, Vector3(0.126, -0.140, -0.42), Vector3(0.14, 0.97, 0.10), Vector3(0.28, -0.47, -0.12), 0, -70, -360, [0.1, 0.5, 0.6, 0.7, 0.05]],
	[2.04, Vector3(0.158, -0.206, -0.41), Vector3(-0.24, 0.95, -0.14), Vector3(0.30, -0.45, -0.04), 0, 0, -360, [0.05, 0.3, 0.35, 0.4, 0.0]],
	[2.20, REST[0], REST[1], REST[2], 0, 0, -360, [0.0, 0.0, 0.0, 0.0, 0.0]],
]

var fist: Vector3
var along: Vector3
var elbow: Vector3
## In radians.
var blade: float = 0.0
var handle: float = 0.0
var spin: float = 0.0
## 0 to 1 for each finger, in the order of HandFingers.Finger.
var fingers: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]


func _init() -> void:
	rest()


## Open and still in the fist.
func rest() -> void:
	fist = REST[0]
	along = (REST[1] as Vector3).normalized()
	elbow = REST[2]
	blade = 0.0
	handle = 0.0
	spin = 0.0
	fingers.fill(0.0)


static func length(row: Array[Array]) -> float:
	return row[-1][0]


## share goes from 0 to 1 over the whole row.
func follow(row: Array[Array], share: float) -> void:
	var time := clampf(share, 0.0, 1.0) * length(row)
	var at := 0
	while at < row.size() - 2 and time >= row[at + 1][0]:
		at += 1
	var keys: Array[Array] = [row[maxi(at - 1, 0)], row[at], row[at + 1], row[mini(at + 2, row.size() - 1)]]
	fist = _place(keys, FIST, time)
	along = _place(keys, ALONG, time).normalized()
	elbow = _place(keys, ELBOW, time)
	# The handles stop against the tang, whatever the swing.
	blade = clampf(_number(keys, BLADE, time), -180.0, 0.0)
	handle = deg_to_rad(clampf(_number(keys, HANDLE, time), blade - 180.0, blade))
	blade = deg_to_rad(blade)
	spin = deg_to_rad(clampf(_number(keys, SPIN, time), -360.0, 0.0))
	var passed := (time - float(keys[1][0])) / (float(keys[2][0]) - float(keys[1][0]))
	for i: int in 5:
		fingers[i] = lerpf(keys[1][FINGERS][i], keys[2][FINGERS][i], smoothstep(0.0, 1.0, passed))


## From what was shown before to this, for a move that is cut short. The knife
## goes the short way, so it never has to turn all around to be at rest.
func come_from(before: KnifeMotion, share: float) -> void:
	fist = before.fist.lerp(fist, share)
	along = before.along.lerp(along, share).normalized()
	elbow = before.elbow.lerp(elbow, share)
	blade = lerpf(before.blade, blade, share)
	handle = lerpf(before.handle, handle, share)
	spin = lerpf(wrapf(before.spin, -PI, PI), wrapf(spin, -PI, PI), share)
	for i: int in 5:
		fingers[i] = lerpf(before.fingers[i], fingers[i], share)


func copy() -> KnifeMotion:
	var other := KnifeMotion.new()
	other.fist = fist
	other.along = along
	other.elbow = elbow
	other.blade = blade
	other.handle = handle
	other.spin = spin
	other.fingers = fingers.duplicate()
	return other


static func _place(keys: Array[Array], what: int, time: float) -> Vector3:
	var out := Vector3.ZERO
	for axis: int in 3:
		out[axis] = _through(keys, time, keys[0][what][axis], keys[1][what][axis], keys[2][what][axis], keys[3][what][axis])
	return out


static func _number(keys: Array[Array], what: int, time: float) -> float:
	return _through(keys, time, keys[0][what], keys[1][what], keys[2][what], keys[3][what])


## A curve through the moments, here between b and c. At the first and the last
## it stands still, and so it does where the way turns back, so nothing swings
## past a moment.
static func _through(keys: Array[Array], time: float, a: float, b: float, c: float, d: float) -> float:
	var from: float = keys[1][0]
	var to: float = keys[2][0]
	var leaving := _speed(from - float(keys[0][0]), to - from, b - a, c - b)
	var arriving := _speed(to - from, float(keys[3][0]) - to, c - b, d - c)
	return hermite(b, leaving * (to - from), c, arriving * (to - from), clampf((time - from) / (to - from), 0.0, 1.0))


static func hermite(a: float, leaving: float, b: float, arriving: float, x: float) -> float:
	var xx := x * x
	var xxx := xx * x
	return a * (2.0 * xxx - 3.0 * xx + 1.0) + leaving * (xxx - 2.0 * xx + x) + b * (3.0 * xx - 2.0 * xxx) + arriving * (xxx - xx)


## How fast it goes through a moment, from how long and how far it is from the
## one before and to the next.
static func _speed(time_before: float, time_after: float, before: float, after: float) -> float:
	if time_before <= 0.0 or time_after <= 0.0 or before * after <= 0.0:
		return 0.0
	var first := before / time_before
	var second := after / time_after
	return 2.0 * first * second / (first + second)
