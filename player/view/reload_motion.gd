class_name ReloadMotion
extends RefCounted
## What the hands and the moving parts do during a reload. Everything follows
## from how far the reload is, so it always ends exactly on time, whatever
## reload_time is. Only for show.
##
## Places are in the space of the weapon model: forward is -Z.

## Changing a magazine, loading shells one by one, or a magazine and then the bolt.
enum Way { MAGAZINE, SHELLS, BOLT_ACTION }

## Middle of what the left hand holds.
const MAGAZINE: Vector3 = Vector3(0.0, -0.108, -0.131)
const BOLT_KNOB: Vector3 = Vector3(-0.037, 0.069, -0.151)
const LOADING_PORT: Vector3 = Vector3(0.0, 0.028, -0.135)
## The pistol grip the right hand was fitted to: its middle, and how far it leans.
const GRIP_MIDDLE: Vector3 = Vector3(0.0, -0.05, 0.028)
const GRIP_LEAN: float = deg_to_rad(21.0)
const BOLT_TRAVEL: float = 0.055
const SHELLS: int = 4
const FIRST_SHELL: float = 0.08
const SHELL_SHARE: float = 0.70 / SHELLS
## When something clicks: magazine out, magazine in, bolt.
const MAGAZINE_CLICKS: Array[float] = [0.175, 0.545, 0.825]
## The sniper rifle: its magazine is held higher up, and the right hand works
## the bolt in the last part.
const BOX_UP: Vector3 = Vector3(0.0, 0.026, 0.0)
const BOX_CLICKS: Array[float] = [0.165, 0.505]
const BOLT_FROM: float = 0.60
const BOLT_UNTIL: float = 0.98
## Where the held shell is, seen from the left hand.
const SHELL_IN_HAND: Vector3 = Vector3(0.012, -0.048, -0.105)

var active: bool = false
## 0 to 1: the weapon is turned so you can see what happens.
var tilt: float = 0.0
## 0 is the usual place of the left hand, 1 is hand.
var grab: float = 0.0
var hand: Transform3D = Transform3D.IDENTITY
## 0 is the usual grip of the fingers, 1 is closed around something.
var closed: float = 0.0
var magazine: Vector3 = Vector3.ZERO
var bolt: float = 0.0
## 0 to 1, all the way back.
var pump: float = 0.0
var shell: Transform3D = Transform3D.IDENTITY
var shell_shown: bool = false
## 0 to 1, how far the sniper rifle's bolt has been worked. Below 0 it is not.
var bolt_work: float = -1.0
## A short jolt when something locks into place.
var jolt: float = 0.0

## How many clicks there have been so far in this reload.
var clicks: int = 0

var _on_magazine: Transform3D
var _on_bolt: Transform3D
var _on_port: Transform3D


## right_grip is how the right hand holds the pistol grip. A magazine is about
## as thick, so the left hand takes it the same way, mirrored.
func _init(right_grip: Transform3D) -> void:
	var mirror := Basis.from_scale(Vector3(-1, 1, 1))
	var left := Transform3D(mirror * right_grip.basis * mirror, right_grip.origin * Vector3(-1, 1, 1))
	_on_magazine = Transform3D(Basis(Vector3.RIGHT, GRIP_LEAN), MAGAZINE) * Transform3D(Basis.IDENTITY, -GRIP_MIDDLE) * left
	var sideways := Basis(Vector3.BACK, PI / 2)
	_on_bolt = Transform3D(sideways, BOLT_KNOB - sideways * Vector3(0.0, -0.030, -0.080))
	var under := Basis.from_euler(Vector3(deg_to_rad(24.0), deg_to_rad(-20.0), deg_to_rad(165.0)))
	_on_port = Transform3D(under, LOADING_PORT - under * SHELL_IN_HAND)


## share goes from 0 to 1 over the reload. Below 0 there is none.
func update(share: float, way: Way) -> void:
	active = share >= 0.0
	tilt = 0.0
	grab = 0.0
	closed = 0.0
	magazine = Vector3.ZERO
	bolt = 0.0
	pump = 0.0
	bolt_work = -1.0
	jolt = 0.0
	shell_shown = false
	clicks = 0
	if not active:
		return
	if way == Way.SHELLS:
		_load_shells(share)
		for i: int in SHELLS:
			clicks += int(share >= FIRST_SHELL + SHELL_SHARE * (i + 0.66))
	elif way == Way.BOLT_ACTION:
		_change_box(share)
		for time: float in BOX_CLICKS:
			clicks += int(share >= time)
	else:
		_change_magazine(share)
		for time: float in MAGAZINE_CLICKS:
			clicks += int(share >= time)


func _change_magazine(t: float) -> void:
	tilt = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.85, 1.0, t))
	# Straight out of the well first, then away to the side.
	var gone := pow(smoothstep(0.18, 0.36, t), 1.4) if t < 0.38 else 1.0 - smoothstep(0.38, 0.555, t)
	magazine = Vector3(-0.14 * maxf(0.0, gone - 0.35), -0.36 * gone, 0.12 * maxf(0.0, gone - 0.35))
	bolt = BOLT_TRAVEL * smoothstep(0.735, 0.80, t) * (1.0 - smoothstep(0.815, 0.835, t))
	jolt = _pulse(t, 0.555) + 0.7 * _pulse(t, 0.835) + 0.4 * _pulse(t, 0.185)
	var held := _on_magazine.translated(magazine)
	var pulled := _on_bolt.translated(Vector3.BACK * BOLT_TRAVEL * smoothstep(0.735, 0.80, t))
	if t < 0.60:
		grab = smoothstep(0.02, 0.16, t)
		hand = held.translated(Vector3(-0.05, -0.05, 0.0) * sin(grab * PI))
	elif t < 0.72:
		var way := smoothstep(0.60, 0.72, t)
		grab = 1.0
		hand = held.interpolate_with(pulled, way).translated(Vector3(-0.07, -0.02, 0.0) * sin(way * PI))
	else:
		grab = 1.0 - smoothstep(0.835, 0.98, t)
		hand = pulled.translated(Vector3(-0.05, 0.0, 0.0) * sin(grab * PI))
	closed = grab


func _change_box(t: float) -> void:
	tilt = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.52, 0.66, t))
	var gone := pow(smoothstep(0.165, 0.32, t), 1.4) if t < 0.34 else 1.0 - smoothstep(0.34, 0.51, t)
	magazine = Vector3(-0.14 * maxf(0.0, gone - 0.35), -0.36 * gone, 0.12 * maxf(0.0, gone - 0.35))
	jolt = _pulse(t, 0.51) + 0.4 * _pulse(t, 0.17)
	grab = smoothstep(0.02, 0.15, t) * (1.0 - smoothstep(0.54, 0.68, t))
	hand = _on_magazine.translated(BOX_UP + magazine).translated(Vector3(-0.05, -0.05, 0.0) * sin(grab * PI))
	closed = grab
	if t > BOLT_FROM and t < BOLT_UNTIL:
		bolt_work = inverse_lerp(BOLT_FROM, BOLT_UNTIL, t)


func _load_shells(t: float) -> void:
	tilt = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.80, 0.92, t))
	var start := FIRST_SHELL
	var each := SHELL_SHARE
	pump = sin(clampf(inverse_lerp(0.86, 0.98, t), 0.0, 1.0) * PI)
	if t < start + each * SHELLS:
		var u := fposmod(maxf(0.0, t - start), each) / each
		var first := t < start + each
		var near := smoothstep(0.05, 0.45, u) * (1.0 - smoothstep(0.78, 1.0, u))
		var pushed := smoothstep(0.48, 0.70, u) * (1.0 - smoothstep(0.78, 1.0, u))
		grab = smoothstep(0.0, start + each * 0.3, t) if first else 1.0
		hand = _on_port.translated(Vector3(-0.10, -0.24, 0.08) * (1.0 - near) + Vector3(0.0, 0.012, -0.035) * pushed)
		shell_shown = t >= start and u < 0.70
		shell = Transform3D(Basis.IDENTITY, hand * SHELL_IN_HAND)
		jolt = 0.5 * _pulse(u, 0.68)
	else:
		grab = 1.0 - smoothstep(0.78, 0.855, t)
		hand = _on_port.translated(Vector3(-0.10, -0.24, 0.08))
	closed = grab * 0.75


static func _pulse(t: float, at: float) -> float:
	return exp(-(t - at) * 38.0) if t >= at else 0.0


## The left hand closed like the right one, with the index finger closed too.
static func closed_hand(right: ArmPose) -> ArmPose:
	var pose := ArmPose.new()
	for bone: String in right.turns:
		var from := right.turns[bone.replace("index", "middle")]
		pose.turns[bone] = Quaternion(from.x, -from.y, -from.z, from.w)
	return pose
