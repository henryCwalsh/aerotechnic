class_name PlayerTuning
extends Resource
## Values every player shares, whichever kit they use.

@export var max_health: float = 100.0
## A kill fills your health up to this share, if you have less.
@export_range(0.0, 1.0) var siphon_share: float = 0.75
@export var max_stamina: float = 100.0
## Pause after using stamina before it refills.
@export var stamina_regen_delay: float = 1.0
@export var stamina_regen_per_second: float = 25.0
## Seconds after swapping kits before the new weapon can be used.
@export var kit_swap_time: float = 0.3
