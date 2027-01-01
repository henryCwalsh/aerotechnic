class_name ShurikenTuning
extends ThrownTuning
## Shuriken values. Edit shuriken.tres in the inspector, not this file.

## Three to the body or two to the head kill.
@export_range(1.0, 3.0) var headshot_multiplier: float = 1.25

## For the loadout screen.
var head_damage: float:
	get: return HealthComponent.in_steps(damage * headshot_multiplier)


func _init() -> void:
	damage = 2.0
