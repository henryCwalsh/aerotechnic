class_name RifleTuning
extends Resource
## Rifle values. Edit rifle.tres in the inspector, not this file.
## Angles are degrees, times are seconds, distances are meters.

@export_group("Damage")
@export var damage: float = 18.0
## Full damage up to here, then it falls off.
@export var falloff_start: float = 25.0
@export var falloff_end: float = 50.0
@export var damage_at_falloff_end: float = 9.0
@export var max_range: float = 120.0
## Kept low on purpose, so aiming well helps without beating the sword. A kill
## takes 6 hits, or 5 if at least 3 of them are to the head.
@export_range(1.0, 3.0) var headshot_multiplier: float = 1.25

@export_group("Fire and reload")
## Rounds to whole ticks: 60 divided by this. 10, 12 and 15 are exact.
@export_range(1.0, 60.0) var shots_per_second: float = 10.0
@export var magazine_size: int = 24
## The window a sword player has to close in.
@export var reload_time: float = 2.2

@export_group("Recoil")
## Upward kick per shot.
@export var recoil_up: float = 0.45
## Sideways sway. The pattern is the same every time, so it can be learned.
@export var recoil_side: float = 0.25
@export var recoil_max_up: float = 5.0
## Pause after the last shot before aim settles back.
@export var recoil_recovery_delay: float = 0.15
## Degrees per second.
@export var recoil_recovery_speed: float = 20.0

@export_group("Spread")
## Half-angle of the cone shots land in. 1 degree is 35 cm at 20 m.
@export var spread_base: float = 0.25
## Added at full run speed, less when slower.
@export var spread_moving: float = 0.6
@export var spread_air: float = 1.8
## Multiplies spread while crouched on the ground.
@export_range(0.0, 1.0) var spread_crouch_multiplier: float = 0.6
@export var spread_per_shot: float = 0.08
@export var spread_per_shot_max: float = 0.8
@export var spread_recovery_speed: float = 5.0
