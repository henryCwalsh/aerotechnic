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


func _init() -> void:
	damage = 6.0
	falloff_start = 7.0
	falloff_end = 22.0
	damage_at_falloff_end = 1.5
	max_range = 60.0
	shots_per_second = 1.25
	magazine_size = 6
	reload_time = 2.0
	recoil_up = 5.0
	recoil_side = 0.8
	recoil_max_up = 9.0
	recoil_recovery_delay = 0.12
	recoil_recovery_speed = 16.0
