class_name ThrownTuning
extends Resource
## What everything thrown by hand has in common. Speeds are m/s, times are
## seconds, distances are meters.

@export_group("Throw")
## Until the next one.
@export var cooldown: float = 0.45
@export var speed: float = 55.0
@export var gravity: float = 6.0
@export var life_time: float = 3.0
## Ticks of health, of which everyone has 5.
@export var damage: float = 0.0
