class_name RifleTuning
extends Resource
## Rifle values. Edit rifle.tres in the inspector, not this file.
## Angles are degrees, times are seconds, distances are meters.

## In ticks of health, of which everyone has 5. A hit always takes whole or half
## ticks, and at least half a tick.
@export_group("Damage")
@export var damage: float = 0.5
## Full damage up to here, then it falls off.
@export var falloff_start: float = 25.0
@export var falloff_end: float = 50.0
@export var damage_at_falloff_end: float = 0.5
@export var max_range: float = 120.0
## Hits to the head do this much more. The rifle kills with 5 to the body or 3 to the head.
@export_range(1.0, 3.0) var headshot_multiplier: float = 2.0
## Stamina a sword block pays for one, as a share of a rifle bullet.
@export_range(0.0, 10.0) var block_cost: float = 1.0
## A sword block does not stop it at all.
@export var goes_through_blocks: bool = false

@export_group("Fire and reload")
## Rounds to whole ticks: 60 divided by this. 10, 12 and 15 are exact.
@export_range(1.0, 60.0) var shots_per_second: float = 10.0
@export var magazine_size: int = 24
## The window a sword player has to close in.
@export var reload_time: float = 2.2
## A click this long before the next bullet is ready still fires it.
@export var fire_buffer_time: float = 0.1
## Keeps firing while the button is down. Otherwise every shot is a click.
@export var automatic: bool = true
## One in each hand, taking turns. The right one starts. See ShotResult.left.
@export var is_pair: bool = false

@export_group("Aiming")
@export var can_aim: bool = true
## Seconds to bring the sight up to the eye, and to take it down.
@export var aim_time: float = 0.16
@export_range(0.0, 1.0) var aim_speed_multiplier: float = 0.65
## Multiplies the spread on the ground, and the extra spread in the air.
@export_range(0.0, 1.0) var aim_spread_multiplier: float = 0.25
@export_range(0.0, 1.0) var aim_air_spread_multiplier: float = 0.6
@export_range(0.0, 1.0) var aim_recoil_multiplier: float = 0.75

@export_group("Recoil")
## Upward kick per shot.
@export var recoil_up: float = 1.72
## Sideways sway. The pattern is the same every time, so it can be learned.
@export var recoil_side: float = 0.86
@export var recoil_max_up: float = 18.3
## Pause after the last shot before aim settles back.
@export var recoil_recovery_delay: float = 0.15
## Share of the rest that settles per second. Higher is snappier.
@export var recoil_recovery_rate: float = 13.0
## Added to that, in degrees per second, so it also gets all the way there.
@export var recoil_recovery_speed: float = 3.0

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
