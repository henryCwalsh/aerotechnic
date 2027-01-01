class_name GrimoireTuning
extends Resource
## Grimoire values. Edit grimoire.tres in the inspector, not this file.
## Times are seconds, distances are meters, and damage is in ticks of health, of
## which everyone has 5.

@export_group("Bolt")
@export var damage: float = 1.0
@export var max_range: float = 60.0
## Until the next bolt. There is nothing to reload.
@export var cooldown: float = 0.8
## Stamina a sword block pays to stop one, as a share of a rifle bullet.
@export var block_cost: float = 2.0

@export_group("Burning")
## In half ticks, spread evenly over the time. Another bolt only starts it over.
@export var burn_damage: float = 1.5
@export var burn_time: float = 3.0
