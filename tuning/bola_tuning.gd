class_name BolaTuning
extends ThrownTuning
## Bola values. Edit bola.tres in the inspector, not this file. It does no harm.

## As wide as this in flight, so a near miss still catches.
@export var radius: float = 0.25

@export_group("Around the legs")
@export var wrap_time: float = 1.5
## Share of the usual running speed. Nothing gets them further than that.
@export_range(0.0, 1.0) var speed_multiplier: float = 0.35
## After it falls off, no other bola works for this long.
@export var immune_time: float = 2.5


func _init() -> void:
	cooldown = 8.0
	speed = 30.0
	gravity = 11.0
