class_name SlowPaceTuning
extends Resource
## How Bomb defusal is played slower: what each weapon weighs, and how much worse
## you shoot while moving. How fast you run, stop and jump is in
## tuning/slow_movement.tres. Edit tuning/slow_pace.tres, not this file.

@export_group("Speed")
## Share of the running speed with each weapon in hand, in the order of
## WeaponHolder.Kit. Nothing in hand is as light as the pen.
@export var kit_speed: PackedFloat32Array = [1.0, 1.1, 1.0, 0.95, 0.88, 1.0, 1.2, 1.08, 1.15, 0.85, 1.0, 1.2, 1.08, 1.2]
## Walking makes no sound.
@export_range(0.0, 1.0) var walk_share: float = 0.52

@export_group("Spread in degrees, for the rifle and the sniper rifle")
## Up to this share of the running speed you shoot as well as standing.
@export_range(0.0, 1.0) var steady_below: float = 0.34
## Added at full speed.
@export var spread_moving: float = 5.0
## Aiming only helps this much against it.
@export_range(0.0, 1.0) var aim_moving_share: float = 0.6
@export var spread_air: float = 9.0

@export_group("Footsteps")
## Slower than this nobody hears you, in m/s.
@export var quiet_below: float = 3.0
@export var step_length: float = 1.75


## Added to the spread for moving and being in the air.
func extra_spread(speed_share: float, grounded: bool, aim: float) -> float:
	var moving := spread_moving * smoothstep(steady_below, 1.0, speed_share) * lerpf(1.0, aim_moving_share, aim)
	return moving if grounded else maxf(moving, spread_air)
