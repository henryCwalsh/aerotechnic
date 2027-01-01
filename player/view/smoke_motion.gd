class_name SmokeMotion
extends RefCounted
## The left hand puts a lit cigarette between the lips, it burns down in one
## huge puff, and the ash drops off. Everything follows from the time since the
## button, so it works the same for other players. Only for show.

## Seconds since the button. The rest is counted from when the puff is done,
## which is when it heals.
const LOW_AT: float = 0.08
const LIPS_AT: float = 0.24
const DRAG_AT: float = 0.28
const DROP_TIME: float = 0.20
const LEAVE_TIME: float = 0.34
const DOWN_TIME: float = 0.60
## AbilityHolder.AFTER_SMOKE_TIME is a little longer.
const BACK_TIME: float = 0.76

## In camera space: the lips, and the way the cigarette points from there.
const LIPS: Vector3 = Vector3(0.020, -0.105, -0.175)
const POINTS: Vector3 = Vector3(-0.80, 0.26, -1.0)
## Bigger than life, so it can be seen.
const SIZE: float = 1.4
## Held out and level after the puff, so the whole ash can be seen.
const OUT: Vector3 = Vector3(0.010, 0.022, -0.075)
const OUT_POINTS: Vector3 = Vector3(-1.0, 0.10, -0.45)
const LOW: Vector3 = Vector3(-0.28, -0.46, -0.24)
## How the hand holds it: between the first two fingers, near the filter. The
## fingers point this way in camera space, and this spot of the hand is there.
const FINGERS: Vector3 = Vector3(0.25, 0.95, -0.2)
const IN_HAND: Vector3 = Vector3(0.023, -0.004, -0.128)
const HELD_AT: float = 0.012
const ELBOW: Vector3 = Vector3(-0.36, -0.52, -0.10)

## Of the model, in metres from the end in the mouth.
const FILTER: float = 0.030
const PAPER: float = 0.085
const CHUNKS: int = 6

var active: bool = false
## 0 is the usual grip of the left hand, 1 is the cigarette.
var hand: float = 0.0
## 0 is low and out of sight, 1 is at the lips.
var up: float = 0.0
## 0 is between the lips, 1 is held out in front.
var out: float = 0.0
## 0 is fresh, 1 is all ash.
var burnt: float = 0.0
## How hard the puff is being pulled, 0 to 1.
var pull: float = 0.0
var shown: bool = false
## The ash hangs on until this is true.
var let_go: bool = false
## Seconds since the button, or below 0.
var time: float = -1.0

var _hurry: float = 0.0


func update(player: Player, delta: float) -> void:
	var data := player.abilities.data
	var fraction := Engine.get_physics_interpolation_fraction()
	var done := player.abilities.heal_tuning.smoke_time
	time = -1.0
	if data.smoke_ticks > 0:
		time = minf((data.smoke_ticks - 1 + fraction) * Ticks.DELTA, done)
		_hurry = 0.0
	elif data.smoked_ticks > 0:
		time = done + (Ticks.from_seconds(AbilityHolder.AFTER_SMOKE_TIME) - data.smoked_ticks + fraction) * Ticks.DELTA
	# The arms only show with these weapons.
	var weapon := player.weapons.data
	var arms := (weapon.kit in [WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN, WeaponHolder.Kit.GRIMOIRE, WeaponHolder.Kit.SHURIKEN, WeaponHolder.Kit.BOLA] or player.weapons.is_unarmed()
			or player.abilities.moves_with_any_weapon() and player.weapons.holds_gun())
	active = time >= 0.0 and time < done + BACK_TIME and arms
	if not active:
		hand = 0.0
		up = 0.0
		out = 0.0
		pull = 0.0
		shown = false
		let_go = true
		return
	# Whatever comes next does not wait for the hand to be back.
	if weapon.reload_ticks > 0 or time > done and (weapon.swing_tick > 0 or weapon.blocking or data.harpoon != AbilityData.Harpoon.STOWED):
		_hurry = minf(1.0, _hurry + delta / 0.08)
	var keep := 1.0 - _hurry
	hand = smoothstep(0.0, LOW_AT, time) * (1.0 - smoothstep(done + DOWN_TIME, done + BACK_TIME, time)) * keep
	up = smoothstep(LOW_AT * 0.8, LIPS_AT, time) * (1.0 - smoothstep(done + LEAVE_TIME, done + DOWN_TIME, time))
	out = smoothstep(done, done + DROP_TIME * 0.8, time)
	# Slow to catch, then it races.
	var share := clampf(inverse_lerp(DRAG_AT, done - 0.03, time), 0.0, 1.0)
	burnt = share * share * (1.6 - 0.6 * share)
	pull = smoothstep(DRAG_AT - 0.04, DRAG_AT + 0.08, time) * (1.0 - smoothstep(done - 0.04, done + 0.02, time))
	shown = time > LOW_AT * 0.7 and time < done + DOWN_TIME + 0.02 and _hurry < 0.7
	let_go = time > done + DROP_TIME or _hurry > 0.0


## Where the cigarette is, in camera space. Its tip points along -Z.
func place() -> Transform3D:
	var way := POINTS.normalized().slerp(OUT_POINTS.normalized(), out)
	# Trembles while it is pulled on.
	var shake := Vector3(sin(time * 91.0), sin(time * 117.0 + 1.0), 0.0) * 0.0009 * pull
	var at := LOW.lerp(LIPS, up) + OUT * out * up + shake + Vector3.BACK * 0.008 * pull
	return Transform3D(Basis.looking_at(way, Vector3.UP), at)


## The left hand as seen from the cigarette.
static func grip() -> Transform3D:
	var way := POINTS.normalized()
	var fingers := (FINGERS - way * FINGERS.dot(way)).normalized()
	var turn := Basis(way.cross(-fingers), way, -fingers)
	var seen := Basis.looking_at(way, Vector3.UP).inverse() * turn
	return Transform3D(seen, Vector3(0, 0, -HELD_AT) - seen * IN_HAND)


## The first two fingers out, the others curled loosely, more towards the little one.
static func holding_hand(closed: ArmPose) -> ArmPose:
	var pose := ArmPose.new()
	for bone: String in closed.turns:
		var joint := int(bone.right(1))
		var bend: float = [10.0, 14.0, 12.0][joint - 1]
		if bone.begins_with("index") or bone.begins_with("middle"):
			# Squeezed together around it.
			var side := 3.0 if bone == "index_1" else -3.0 if bone == "middle_1" else 0.0
			pose.turns[bone] = Quaternion(Vector3.UP, deg_to_rad(side)) * Quaternion(Vector3.RIGHT, -deg_to_rad(bend))
		else:
			var curl: float = 0.62 if bone.begins_with("ring") else 0.74 if bone.begins_with("little") else 0.45
			pose.turns[bone] = Quaternion.IDENTITY.slerp(closed.turns[bone], curl)
	return pose
