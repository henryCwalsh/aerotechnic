class_name SniperTuning
extends RifleTuning
## Sniper rifle values. Edit sniper.tres in the inspector, not this file.
## Every hit does the same damage, however far away. Two to the body or one to
## the head kill.

@export_group("Scope")
## Vertical field of view through the scope. 18 is about 5 times closer.
@export_range(4.0, 60.0) var scope_field_of_view: float = 18.0
## 1 moves things under the crosshair as fast as without the zoom.
@export_range(0.1, 2.0) var scope_sensitivity: float = 1.0


func _init() -> void:
	damage = 3.0
	damage_at_falloff_end = 3.0
	max_range = 300.0
	headshot_multiplier = 5.0 / 3.0  # All 5 ticks.
	shots_per_second = 0.9  # The time to work the bolt.
	magazine_size = 5
	reload_time = 2.6
	fire_buffer_time = 0.15
	aim_time = 0.1
	aim_speed_multiplier = 0.6
	aim_spread_multiplier = 0.0  # Exact through the scope.
	aim_air_spread_multiplier = 0.03
	aim_recoil_multiplier = 0.6
	recoil_up = 10.0
	recoil_side = 0.0
	recoil_max_up = 15.0
	recoil_recovery_delay = 0.1
	recoil_recovery_rate = 7.0
	recoil_recovery_speed = 4.0
	spread_base = 3.0
	spread_moving = 1.5
	spread_air = 4.0
	spread_per_shot = 0.0
	spread_per_shot_max = 0.0
