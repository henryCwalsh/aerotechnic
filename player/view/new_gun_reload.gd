class_name NewGunReload
extends RefCounted
## What the hands and the moving parts of the two pistols, the railgun and the
## pair of machine pistols do during a reload. Like ReloadMotion, which still says
## where the left hand is: everything follows from how far the reload is.
##
## Places are in the space of the gun's model: forward is -Z.

const ON_PISTOL_MAGAZINE: ArmPose = preload("res://models/arm_poses/pistol_magazine_left.tres")
const ON_BULLET: ArmPose = preload("res://models/arm_poses/bullet_left.tres")

## The way the magazine comes out, as in art/deagle.py.
const PISTOL_WAY: Vector3 = Vector3(0.0, -0.933, 0.359)
## Below the gun and out of view, where the left hand finds the next magazine.
const BELT: Vector3 = Vector3(-0.10, -0.36, 0.14)
## The hand never holds the magazine higher than this far below its place, or it
## would be in the right hand.
const PALM_BELOW: float = 0.058
const PISTOL_CLICKS: Array[float] = [0.06, 0.55, 0.74]
const DROPPED: float = 0.15

## As in art/golden_gun.py.
const HINGE: Vector3 = Vector3(0.0, 0.015, -0.070)
const BULLET: Vector3 = Vector3(0.0, 0.036, -0.0312)
const OPENS: float = deg_to_rad(-38.0)
## Fingers stay this far behind the barrel.
const FINGERS_BEHIND: float = 0.024
const GOLDEN_CLICKS: Array[float] = [0.07, 0.60, 0.80]
const THROWN_OUT: float = 0.17

## As in art/railgun.py.
const CELL: Vector3 = Vector3(0.0, -0.070, -0.1315)
const LEVER: Vector3 = Vector3(-0.0265, 0.058, -0.176)
const KNOB: Vector3 = Vector3(-0.0430, 0.0890, -0.176)
const LEVER_OPENS: float = deg_to_rad(55.0)
## The middle of the rifle's bolt handle, which the left hand knows how to hold.
const RIFLE_KNOB: Vector3 = Vector3(-0.0360, 0.0690, -0.1508)
const CELL_CLICKS: Array[float] = [0.155, 0.535, 0.80]

## Both magazines fall out, the guns go down to the belt where new ones stand
## ready, and the bolts slam shut on the way back up.
const PAIR_CLICKS: Array[float] = [0.09, 0.42, 0.52, 0.80, 0.85]
const PAIR_DROPPED: float = 0.12

## How many clicks there have been so far in this reload.
var clicks: int = 0
## The pistol's magazine or the railgun's cell: how far from its place, and whether
## there is one to see.
var magazine: Vector3 = Vector3.ZERO
var magazine_shown: bool = true
## 0 to 1: how far the slide, or the bolts of the pair, are held back.
var held_back: float = 0.0
## 0 to 1.
var barrel: float = 0.0
var bullet: Transform3D = Transform3D(Basis.IDENTITY, BULLET)
var bullet_shown: bool = true
var lever: float = 0.0
## A short glow when the railgun's new cell is connected.
var wakes: float = 0.0
## 0 to 1: tipped up to let the magazines fall, and down at the belt.
var tipped: float = 0.0
var lowered: float = 0.0


## share goes from 0 to 1 over the reload. Below 0 there is none.
func update(motion: ReloadMotion, kit: int, share: float, empty: bool) -> void:
	motion.update(-1.0, ReloadMotion.Way.MAGAZINE)
	clicks = 0
	magazine = Vector3.ZERO
	magazine_shown = true
	held_back = 0.0
	barrel = 0.0
	bullet = Transform3D(Basis.IDENTITY, BULLET)
	bullet_shown = true
	lever = 0.0
	wakes = 0.0
	tipped = 0.0
	lowered = 0.0
	if share < 0.0:
		return
	motion.active = true
	var times := PISTOL_CLICKS
	match kit:
		WeaponHolder.Kit.DEAGLE:
			_change_magazine(motion, share, empty)
		WeaponHolder.Kit.GOLDEN:
			times = GOLDEN_CLICKS
			_load_bullet(motion, share)
		WeaponHolder.Kit.RAILGUN:
			times = CELL_CLICKS
			_change_cell(motion, share)
		WeaponHolder.Kit.UZIS:
			times = PAIR_CLICKS
			_change_both(motion, share)
	for time: float in times:
		clicks += int(share >= time)
	if kit == WeaponHolder.Kit.DEAGLE and not empty:
		clicks = mini(clicks, 2)  # The slide never went back.


## The old one drops by itself, the left hand brings the next and pushes it home.
func _change_magazine(motion: ReloadMotion, t: float, empty: bool) -> void:
	motion.tilt = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.76, 0.96, t))
	motion.jolt = ReloadMotion._pulse(t, 0.55) + 0.4 * ReloadMotion._pulse(t, 0.06) + (0.6 * ReloadMotion._pulse(t, 0.745) if empty else 0.0)
	var out := PISTOL_WAY * 0.12
	if t < DROPPED:
		magazine = out * pow(smoothstep(0.06, DROPPED + 0.03, t), 1.5)
	else:
		magazine_shown = t > 0.24
		var near := smoothstep(0.24, 0.45, t)
		magazine = (BELT.lerp(out * 0.75, near)) if t < 0.45 else out * 0.75 * (1.0 - smoothstep(0.45, 0.55, t))
	var carried := magazine if t >= DROPPED else BELT
	# Lower down the hand is around it, and at the end the palm pushes.
	var low := PISTOL_WAY * maxf(0.0, PALM_BELOW - carried.dot(PISTOL_WAY))
	motion.holds = ON_PISTOL_MAGAZINE
	motion.hand = ON_PISTOL_MAGAZINE.hand.translated(carried + low)
	motion.grab = smoothstep(0.03, 0.17, t) * (1.0 - smoothstep(0.58, 0.74, t))
	if t > 0.56:
		motion.hand = motion.hand.translated(Vector3(-0.045, -0.035, 0.0) * smoothstep(0.56, 0.66, t))
	motion.open = smoothstep(0.03, 0.08, t) * (1.0 - smoothstep(0.17, 0.23, t))
	motion.open += 0.9 * smoothstep(0.47, 0.54, t) * (1.0 - smoothstep(0.66, 0.76, t))
	if empty:
		held_back = 1.0 - smoothstep(0.735, 0.755, t)


## The barrel tips down, the empty case jumps out and one new bullet goes in.
func _load_bullet(motion: ReloadMotion, t: float) -> void:
	motion.tilt = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.80, 0.97, t))
	barrel = smoothstep(0.07, 0.17, t) * (1.0 - smoothstep(0.72, 0.80, t))
	motion.jolt = 0.8 * ReloadMotion._pulse(t, 0.80) + 0.5 * ReloadMotion._pulse(t, 0.16) + 0.25 * ReloadMotion._pulse(t, 0.60)
	var turn := Basis(Vector3.RIGHT, OPENS * barrel)
	var bore := Transform3D(turn, HINGE - turn * HINGE)
	var place := bore * Transform3D(Basis.IDENTITY, BULLET)
	bullet_shown = t < THROWN_OUT or t > 0.24
	var back := 0.0
	if t >= THROWN_OUT:
		back = 0.052 * (1.0 - smoothstep(0.50, 0.60, t))
	var away := Vector3(-0.10, -0.34, 0.14) * (1.0 - smoothstep(0.24, 0.48, t)) if t >= THROWN_OUT else Vector3.ZERO
	if t >= THROWN_OUT:
		away += Vector3(-0.02, 0.03, 0.05) * sin(smoothstep(0.24, 0.52, t) * PI)
	bullet = place.translated_local(Vector3.BACK * back).translated(away)
	var behind := maxf(0.0, FINGERS_BEHIND - back) if t > 0.24 else 0.0
	motion.holds = ON_BULLET
	motion.hand = bullet.translated_local(Vector3.BACK * behind) * ON_BULLET.hand
	if t < THROWN_OUT:
		motion.hand = (bullet.translated_local(Vector3.BACK * 0.052) * ON_BULLET.hand).translated(Vector3(-0.10, -0.34, 0.14))
	elif t > 0.60:
		motion.hand = motion.hand.translated(Vector3(-0.07, 0.0, 0.05) * smoothstep(0.60, 0.70, t))
	motion.grab = smoothstep(0.05, 0.20, t) * (1.0 - smoothstep(0.66, 0.84, t))
	motion.open = smoothstep(0.03, 0.09, t) * (1.0 - smoothstep(0.17, 0.24, t))
	motion.open += 0.7 * smoothstep(0.595, 0.63, t) * (1.0 - smoothstep(0.72, 0.84, t))


## The lever jumps up, the cell comes out, and the lever locks the next one in.
func _change_cell(motion: ReloadMotion, t: float) -> void:
	motion.tilt = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.84, 0.98, t))
	var gone := pow(smoothstep(0.16, 0.32, t), 1.4) if t < 0.35 else 1.0 - smoothstep(0.35, 0.54, t)
	magazine = Vector3(-0.14 * maxf(0.0, gone - 0.35), -0.36 * gone, 0.12 * maxf(0.0, gone - 0.35))
	lever = smoothstep(0.13, 0.165, t) * (1.0 - smoothstep(0.73, 0.80, t))
	wakes = smoothstep(0.80, 0.83, t) * (1.0 - smoothstep(0.84, 0.99, t))
	motion.jolt = ReloadMotion._pulse(t, 0.54) + 0.4 * ReloadMotion._pulse(t, 0.155) + 0.6 * ReloadMotion._pulse(t, 0.80)
	var held := ReloadMotion.ON_MAGAZINE.hand.translated(ReloadMotion.BOX_UP + magazine)
	var turn := Basis(Vector3.RIGHT, LEVER_OPENS * lever)
	var knob := LEVER + turn * (KNOB - LEVER)
	var on_knob := ReloadMotion.ON_BOLT.hand.translated(knob - RIFLE_KNOB)
	if t < 0.57:
		motion.grab = smoothstep(0.02, 0.15, t)
		motion.hand = held.translated(Vector3(-0.05, -0.05, 0.0) * sin(motion.grab * PI))
	elif t < 0.71:
		var way := smoothstep(0.57, 0.71, t)
		motion.grab = 1.0
		motion.hand = held.interpolate_with(on_knob, way).translated(Vector3(-0.08, -0.02, 0.0) * sin(way * PI))
	else:
		motion.grab = 1.0 - smoothstep(0.81, 0.97, t)
		motion.hand = on_knob.translated(Vector3(-0.06, 0.0, 0.0) * sin(motion.grab * PI))
	motion.to_bolt = smoothstep(0.575, 0.66, t)
	motion.open = smoothstep(0.02, 0.08, t) * (1.0 - smoothstep(0.10, 0.15, t))
	motion.open += smoothstep(0.545, 0.59, t) * (1.0 - smoothstep(0.66, 0.72, t))
	motion.open += smoothstep(0.80, 0.84, t) * (1.0 - smoothstep(0.88, 0.97, t))


func _change_both(motion: ReloadMotion, t: float) -> void:
	tipped = smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.16, 0.30, t)) + 0.7 * smoothstep(0.56, 0.72, t) * (1.0 - smoothstep(0.86, 1.0, t))
	lowered = smoothstep(0.14, 0.34, t) * (1.0 - smoothstep(0.55, 0.74, t))
	magazine = PISTOL_WAY * 0.10 * pow(smoothstep(0.08, PAIR_DROPPED + 0.03, t), 1.5) if t < PAIR_DROPPED else Vector3.ZERO
	magazine_shown = t < PAIR_DROPPED or t > 0.42
	held_back = smoothstep(0.02, 0.05, t) * (1.0 - smoothstep(0.795, 0.81, t))
	motion.jolt = 0.5 * ReloadMotion._pulse(t, 0.42) + 0.5 * ReloadMotion._pulse(t, 0.52) + 0.5 * ReloadMotion._pulse(t, 0.80) + 0.4 * ReloadMotion._pulse(t, 0.85)
