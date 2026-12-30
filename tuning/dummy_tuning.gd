class_name DummyTuning
extends Resource
## Shared by all target dummies.

@export var max_health: float = 100.0
@export var respawn_time: float = 1.5
## Heals fully after this long without a hit, so every test starts fresh.
@export var heal_delay: float = 3.0
@export var strafe_speed: float = 6.0
@export var strafe_acceleration: float = 60.0
## How far it goes to each side of where it was placed.
@export var strafe_distance: float = 4.0
