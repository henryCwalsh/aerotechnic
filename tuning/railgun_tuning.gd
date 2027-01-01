class_name RailgunTuning
extends RifleTuning
## Railgun values. Edit railgun.tres in the inspector, not this file.
## One hit kills, however far away, and no sword block stops it.

@export_group("Charge")
## Seconds of holding fire until it goes off.
@export var charge_time: float = 1.0


func _init() -> void:
	damage = 5.0
	damage_at_falloff_end = 5.0
	max_range = 300.0
	headshot_multiplier = 1.0  # Any hit kills already.
	goes_through_blocks = true
	magazine_size = 1
	reload_time = 3.0
	fire_buffer_time = 0.0
	aim_time = 0.2
	aim_speed_multiplier = 0.6
	aim_spread_multiplier = 0.0
	aim_air_spread_multiplier = 0.2
	aim_recoil_multiplier = 0.7
	recoil_up = 8.0
	recoil_side = 0.0
	recoil_max_up = 12.0
	recoil_recovery_delay = 0.15
	recoil_recovery_rate = 6.0
	recoil_recovery_speed = 4.0
	spread_base = 0.2
	spread_moving = 0.5
	spread_air = 1.5
	spread_per_shot = 0.0
	spread_per_shot_max = 0.0
