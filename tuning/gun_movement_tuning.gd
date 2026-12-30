class_name GunMovementTuning
extends Resource
## Hover, blink and slide aim. Edit gun_movement.tres in the inspector.
## Speeds are m/s, times are seconds, distances are meters.

@export_group("Hover")
## Seconds of hovering in a full tank.
@export var fuel_time: float = 1.6
## Upward speed while hovering. 0 holds your height.
@export var hover_rise_speed: float = 1.9
## How hard the jet pushes. Higher catches a fall sooner.
@export var hover_acceleration: float = 55.0
## Pause after landing before fuel comes back.
@export var fuel_refill_delay: float = 0.5
## Seconds on the ground to fill an empty tank.
@export var fuel_refill_time: float = 1.5

@export_group("Blink")
@export var blink_distance: float = 7.0
## Short while testing. Was 5.0.
@export var blink_cooldown: float = 2.0
## Backwards speed you leave the blink with.
@export var blink_exit_speed: float = 8.0

@export_group("Slide aim")
## Share of the running spread that applies while sliding.
## 0 is as steady as standing still, 1 is the same as running.
@export_range(0.0, 1.0) var slide_spread_share: float = 0.0
