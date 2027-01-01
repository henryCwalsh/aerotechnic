class_name ReloadMotion
extends RefCounted
## What the hands and the moving parts do during a reload. Everything follows
## from how far the reload is, so it always ends exactly on time, whatever
## reload_time is. Only for show.
##
## Places are in the space of the weapon model: forward is -Z.

## Changing a magazine, loading shells one by one, or a magazine and then the bolt.
enum Way { MAGAZINE, SHELLS, BOLT_ACTION }

## How the left hand holds each thing: the magazine and the bolt handle in the
## space of the rifle, and a shell in its own.
const ON_MAGAZINE: ArmPose = preload("res://models/arm_poses/magazine_left.tres")
const ON_BOLT: ArmPose = preload("res://models/arm_poses/bolt_left.tres")
const ON_SHELL: ArmPose = preload("res://models/arm_poses/shell_left.tres")
const LOADING_PORT: Vector3 = Vector3(0.0, 0.028, -0.135)
const BOLT_TRAVEL: float = 0.055
## Where the hand gets the next shell, and how far it pushes one in, from there.
const BELOW_PORT: Vector3 = Vector3(-0.10, -0.24, 0.08)
const INTO_PORT: Vector3 = Vector3(0.0, 0.012, -0.035)
## The share of the time for one shell after which it is all the way in.
const SHELL_IN: float = 0.94
## Seconds from the pump to the shells, and back.
const REACH_TIME: float = 0.12
const RETURN_TIME: float = 0.17
## When something clicks: magazine out, magazine in, bolt.
const MAGAZINE_CLICKS: Array[float] = [0.175, 0.545, 0.825]
## The sniper rifle: its magazine is held higher up, and the right hand works
## the bolt in the last part.
const BOX_UP: Vector3 = Vector3(0.0, 0.026, 0.0)
const BOX_CLICKS: Array[float] = [0.165, 0.505]
const BOLT_FROM: float = 0.60
const BOLT_UNTIL: float = 0.98

var active: bool = false
## 0 to 1: the weapon is turned so you can see what happens.
var tilt: float = 0.0
## 0 is the usual place of the left hand, 1 is hand.
var grab: float = 0.0
var hand: Transform3D = Transform3D.IDENTITY
## What the left fingers are around: ON_MAGAZINE, or a shell.
var holds: ArmPose = ON_MAGAZINE
## 0 to 1: they are on their way to the bolt handle instead.
var to_bolt: float = 0.0
## 0 to 1: the left fingers are open, before they take something and after.
var open: float = 0.0
var magazine: Vector3 = Vector3.ZERO
var bolt: float = 0.0
var shell: Transform3D = Transform3D.IDENTITY
var shell_shown: bool = false
## 0 to 1, how far the sniper rifle's bolt has been worked. Below 0 it is not.
var bolt_work: float = -1.0
## A short jolt when something locks into place.
var jolt: float = 0.0

## How many clicks there have been so far in this reload.
var clicks: int = 0

var _on_port: Transform3D = ON_SHELL.hand.translated(LOADING_PORT)
## Loading shells goes on over several reloads and ends at any moment, so this
## is remembered: how far the hand is from the pump, where it is, and how far
## its shell was in the last frame.
var _loading: bool = false
var _is_first: bool = true
var _reached: float = 0.0
var _at: Transform3D = _on_port
var _shell_share: float = -1.0
var _opened: float = 1.0
## 1 when a reload starts while the hand is still on its way back from _left_from.
var _catching: float = 0.0
var _left_from: Transform3D = _on_port
var _thud: float = 0.0


## share goes from 0 to 1 over the reload, or over each shell. Below 0 there is
## none. Only shells need to know how much time has passed.
func update(share: float, way: Way, delta: float = 0.0) -> void:
	rest()
	active = share >= 0.0
	if way == Way.SHELLS:
		_load_shells(share, delta)
		return
	forget_shells()
	if not active:
		return
	if way == Way.BOLT_ACTION:
		_change_box(share)
		for time: float in BOX_CLICKS:
			clicks += int(share >= time)
	else:
		_change_magazine(share)
		for time: float in MAGAZINE_CLICKS:
			clicks += int(share >= time)


## Everything in its place. What the shotgun remembers stays.
func rest() -> void:
	active = false
	tilt = 0.0
	grab = 0.0
	holds = ON_MAGAZINE
	to_bolt = 0.0
	open = 0.0
	magazine = Vector3.ZERO
	bolt = 0.0
	bolt_work = -1.0
	jolt = 0.0
	shell_shown = false
	clicks = 0


## The shotgun is not in hand any more.
func forget_shells() -> void:
	_loading = false
	_reached = 0.0


func _change_magazine(t: float) -> void:
	tilt = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.85, 1.0, t))
	# Straight out of the well first, then away to the side.
	var gone := pow(smoothstep(0.18, 0.36, t), 1.4) if t < 0.38 else 1.0 - smoothstep(0.38, 0.555, t)
	magazine = Vector3(-0.14 * maxf(0.0, gone - 0.35), -0.36 * gone, 0.12 * maxf(0.0, gone - 0.35))
	bolt = BOLT_TRAVEL * smoothstep(0.735, 0.80, t) * (1.0 - smoothstep(0.815, 0.835, t))
	jolt = _pulse(t, 0.555) + 0.7 * _pulse(t, 0.835) + 0.4 * _pulse(t, 0.185)
	var held := ON_MAGAZINE.hand.translated(magazine)
	var pulled := ON_BOLT.hand.translated(Vector3.BACK * BOLT_TRAVEL * smoothstep(0.735, 0.80, t))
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
	to_bolt = smoothstep(0.605, 0.68, t)
	# Open on the way, and closed right when there is something to hold.
	open = smoothstep(0.02, 0.09, t) * (1.0 - smoothstep(0.11, 0.165, t))
	open += smoothstep(0.565, 0.61, t) * (1.0 - smoothstep(0.67, 0.73, t))
	open += smoothstep(0.835, 0.87, t) * (1.0 - smoothstep(0.90, 0.99, t))


func _change_box(t: float) -> void:
	tilt = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.52, 0.66, t))
	var gone := pow(smoothstep(0.165, 0.32, t), 1.4) if t < 0.34 else 1.0 - smoothstep(0.34, 0.51, t)
	magazine = Vector3(-0.14 * maxf(0.0, gone - 0.35), -0.36 * gone, 0.12 * maxf(0.0, gone - 0.35))
	jolt = _pulse(t, 0.51) + 0.4 * _pulse(t, 0.17)
	grab = smoothstep(0.02, 0.15, t) * (1.0 - smoothstep(0.54, 0.68, t))
	hand = ON_MAGAZINE.hand.translated(BOX_UP + magazine).translated(Vector3(-0.05, -0.05, 0.0) * sin(grab * PI))
	open = smoothstep(0.02, 0.08, t) * (1.0 - smoothstep(0.10, 0.155, t))
	open += smoothstep(0.52, 0.56, t) * (1.0 - smoothstep(0.60, 0.70, t))
	if t > BOLT_FROM and t < BOLT_UNTIL:
		bolt_work = inverse_lerp(BOLT_FROM, BOLT_UNTIL, t)


## One shell, over and over: t goes from 0 to 1 for each, and below 0 the hand
## goes back to the pump from wherever it is. So a shot can cut this short at
## any moment and nothing jumps.
func _load_shells(t: float, delta: float) -> void:
	if active and not _loading:
		_is_first = true
		_left_from = _at
		_catching = 1.0 if _reached > 0.0 else 0.0
	elif active and t < _shell_share - 0.3:
		_is_first = false
	_loading = active
	_shell_share = t
	_reached = move_toward(_reached, 1.0 if active else 0.0, delta / (REACH_TIME if active else RETURN_TIME))
	_catching = move_toward(_catching, 0.0, delta / REACH_TIME)
	_thud *= exp(-14.0 * delta)
	if active:
		# Down for a shell, up to the port with it, and in. The first time it
		# comes from the pump.
		var near := smoothstep(0.34, 0.70, t) + (0.0 if _is_first else 1.0 - smoothstep(0.04, 0.34, t))
		var pushed := smoothstep(0.72, SHELL_IN, t) + (0.0 if _is_first else 1.0 - smoothstep(0.0, 0.14, t))
		_at = _on_port.translated(BELOW_PORT * (1.0 - near) + INTO_PORT * pushed)
		shell_shown = t >= 0.34 and t < SHELL_IN
		shell = _at * _on_port.affine_inverse().translated_local(LOADING_PORT)
		_opened = 1.0 - smoothstep(0.20, 0.36, t) + smoothstep(SHELL_IN, 1.0, t)
	holds = ON_SHELL
	open = _opened
	tilt = smoothstep(0.0, 1.0, _reached)
	grab = tilt
	jolt = 0.5 * _thud
	# Around the gun and not through it.
	hand = _at.interpolate_with(_left_from, smoothstep(0.0, 1.0, _catching)).translated(Vector3(-0.05, -0.05, 0.0) * sin(grab * PI))


## A shell is in.
func seat_shell() -> void:
	_thud = 1.0


static func _pulse(t: float, at: float) -> float:
	return exp(-(t - at) * 38.0) if t >= at else 0.0
