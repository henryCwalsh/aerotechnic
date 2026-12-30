class_name WeaponData
extends RefCounted
## The complete weapon state of one player. Like MoveData, it can be saved and
## restored for network prediction.

var kit: int = WeaponHolder.Kit.GUN
var previous_buttons: int = 0
var swap_ticks: int = 0

var ammo: int = 0
var fire_cooldown_ticks: int = 0
var reload_ticks: int = 0
var ticks_since_shot: int = 1000
var burst_shots: int = 0
var total_shots: int = 0
## Radians added to the look angles. x = yaw, y = pitch.
var recoil: Vector2 = Vector2.ZERO
## Extra spread from recent shots, in degrees.
var shot_spread: float = 0.0


## Look yaw last tick. Block only covers the front.
var facing_yaw: float = 0.0
var blocking: bool = false
## 0 when idle, otherwise counts up from 1 through the swing.
var swing_tick: int = 0
## Instance ids already hit by the current swing.
var swing_hits: Array[int] = []


func copy() -> WeaponData:
	var other := WeaponData.new()
	other.kit = kit
	other.previous_buttons = previous_buttons
	other.swap_ticks = swap_ticks
	other.ammo = ammo
	other.fire_cooldown_ticks = fire_cooldown_ticks
	other.reload_ticks = reload_ticks
	other.ticks_since_shot = ticks_since_shot
	other.burst_shots = burst_shots
	other.total_shots = total_shots
	other.recoil = recoil
	other.shot_spread = shot_spread
	other.facing_yaw = facing_yaw
	other.blocking = blocking
	other.swing_tick = swing_tick
	other.swing_hits = swing_hits.duplicate()
	return other
