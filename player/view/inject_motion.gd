class_name InjectMotion
extends RefCounted
## The left fist takes an injector and jabs it into the right forearm.
## Everything follows from the time since the button, so it works the same for
## other players. Only for show.

## Seconds since the button. The rest is counted from when the shot works.
const LOW_AT: float = 0.09
const ABOVE_AT: float = 0.21
const IN_AT: float = 0.26
const OUT_TIME: float = 0.10
const DOWN_TIME: float = 0.26
const BACK_TIME: float = 0.40
## How far above the arm the fist stops before the jab.
const LIFT: float = 0.10
## The needle sits this far below the middle of the injector.
const NEEDLE: float = 0.114
const NEEDLE_IN: float = 0.022
const FLUID_REST: float = 0.0505
const PLUNGER_REST: float = 0.098
const PLUNGER_TRAVEL: float = 0.018

var active: bool = false
## 0 is the usual grip of the left hand, 1 is the injector.
var hand: float = 0.0
## 0 is low and out of sight, 1 is at the arm.
var up: float = 0.0
## Metres between the needle's place in the arm and where it is now.
var lift: float = 0.0
## 0 to 1, how far the fluid has gone in.
var pressed: float = 0.0
## 0 to 1, how far the right arm is turned to take the shot.
var offered: float = 0.0
var shown: bool = false
## The left hand as seen from the injector.
var grip: Transform3D

var _hurry: float = 0.0


## right_grip is how the right hand holds a pistol grip, which is as thick.
func _init(right_grip: Transform3D) -> void:
	var mirror := Basis.from_scale(Vector3(-1, 1, 1))
	var left := Transform3D(mirror * right_grip.basis * mirror, right_grip.origin * Vector3(-1, 1, 1))
	grip = Transform3D(Basis(Vector3.RIGHT, ReloadMotion.GRIP_LEAN), Vector3.ZERO) \
			* Transform3D(Basis.IDENTITY, -ReloadMotion.GRIP_MIDDLE) * left


func update(player: Player, delta: float) -> void:
	var data := player.abilities.data
	var tuning := player.abilities.sword_tuning
	var fraction := Engine.get_physics_interpolation_fraction()
	var works := tuning.speed_shot_inject_time
	var time := -1.0
	if data.inject_ticks > 0:
		time = minf((data.inject_ticks - 1 + fraction) * Ticks.DELTA, works)
		_hurry = 0.0
	elif data.speed_shot_ticks > 0:
		time = works + (Ticks.from_seconds(tuning.speed_shot_time) - data.speed_shot_ticks + fraction) * Ticks.DELTA
	# The arms only show with these weapons.
	var weapon := player.weapons.data
	var arms := weapon.kit in [WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN] or player.abilities.moves_with_any_weapon() and player.weapons.holds_gun()
	active = time >= 0.0 and time < works + BACK_TIME and arms
	if not active:
		hand = 0.0
		up = 0.0
		offered = 0.0
		shown = false
		return
	# Whatever comes next does not wait for the hand to be back.
	if weapon.reload_ticks > 0 or time > works and (weapon.swing_tick > 0 or weapon.blocking or data.harpoon != AbilityData.Harpoon.STOWED):
		_hurry = minf(1.0, _hurry + delta / 0.08)
	var keep := 1.0 - _hurry
	hand = smoothstep(0.0, LOW_AT, time) * (1.0 - smoothstep(works + DOWN_TIME, works + BACK_TIME, time)) * keep
	up = smoothstep(LOW_AT * 0.9, ABOVE_AT, time) * (1.0 - smoothstep(works + OUT_TIME * 0.7, works + DOWN_TIME, time))
	lift = LIFT * (1.0 - smoothstep(ABOVE_AT - 0.02, IN_AT, time) + smoothstep(works, works + OUT_TIME, time))
	pressed = smoothstep(IN_AT + 0.03, works - 0.01, time)
	offered = smoothstep(0.0, ABOVE_AT * 0.8, time) * (1.0 - smoothstep(works + OUT_TIME, works + DOWN_TIME, time)) * keep
	shown = time > LOW_AT * 0.8 and time < works + DOWN_TIME + 0.02 and _hurry < 0.7


## Where the injector is, given a spot on the skin, the way out of the arm
## there, and where the left elbow is.
func place(skin: Vector3, out: Vector3, elbow: Vector3, low: Vector3) -> Transform3D:
	var at := skin + out * (NEEDLE - NEEDLE_IN + lift)
	at = low.lerp(at, up)
	var back := elbow - at
	back = (back - out * back.dot(out)).normalized()
	return Transform3D(Basis(out.cross(back), out, back), at)
