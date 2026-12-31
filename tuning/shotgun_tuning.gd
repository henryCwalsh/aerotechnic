class_name ShotgunTuning
extends RifleTuning
## Shotgun values. Edit shotgun.tres in the inspector, not this file.
## Damage values are per pellet. The spread group is not used: the pattern below
## is the same size however you move.

@export_group("Pellets")
## One in the middle, a third in an inner ring and the rest around the edge.
@export var pellets: int = 14
## Half-angle of the whole pattern in degrees.
@export var pellet_spread: float = 6.5
## How far pellets stray from their place in the pattern. 0 is the same every time.
@export_range(0.0, 1.0) var pellet_scatter: float = 0.35

## Stamina a sword block pays per pellet, as a share of a rifle bullet. At 0.2
## a full blast costs about three bullets.
@export_range(0.0, 1.0) var pellet_block_cost: float = 0.2

@export_group("Scope")
## Vertical field of view through the scope. 34 is about 2.5 times closer.
@export_range(10.0, 70.0) var scope_field_of_view: float = 34.0
## 1 moves things under the crosshair as fast as without the zoom.
@export_range(0.1, 2.0) var scope_sensitivity: float = 1.0

@export_group("Push shot")
## Speed added away from where you aim, in m/s.
@export var push_speed: float = 7.0
## Upward speed when used on the ground, so your feet do not stop you.
@export var push_ground_lift: float = 3.5
## Upward speed when aimed straight down, less at an angle. 14.6 clears a 4.5 m
## wall from the ground. Works once until you touch the ground again; more
## push shots in the same jump only add push_speed.
@export var push_down_lift: float = 14.6


func _init() -> void:
	damage = 6.0
	falloff_start = 7.0
	falloff_end = 22.0
	damage_at_falloff_end = 1.5
	max_range = 60.0
	headshot_multiplier = 1.2  # Kills with one blast if all 14 pellets hit the head within falloff_start.
	shots_per_second = 1.25
	magazine_size = 6
	reload_time = 2.0
	recoil_up = 5.0
	recoil_side = 0.8
	recoil_max_up = 9.0
	recoil_recovery_delay = 0.12
	recoil_recovery_speed = 16.0
	recoil_recovery_rate = 0.0  # Settles at an even speed.
	fire_buffer_time = 0.0
	aim_time = 0.12
	aim_speed_multiplier = 0.8
	aim_spread_multiplier = 0.5
