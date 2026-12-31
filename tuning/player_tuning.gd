class_name PlayerTuning
extends Resource
## Values every player shares, whichever kit they use.

## In ticks, the pieces of the health bar. All damage and healing is counted in
## them, in whole or half ticks.
@export var max_health: float = 5.0
## A kill fills your health up to this share, if you have less. 0.8 is 4
## of 5 ticks.
@export_range(0.0, 1.0, 0.1) var siphon_share: float = 0.8
@export var max_stamina: float = 100.0
## Pause after using stamina before it refills.
@export var stamina_regen_delay: float = 1.0
@export var stamina_regen_per_second: float = 25.0
## Seconds after swapping kits before the new weapon can be used.
@export var kit_swap_time: float = 0.3
