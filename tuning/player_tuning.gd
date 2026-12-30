class_name PlayerTuning
extends Resource
## Values every player shares, whichever kit they use.

@export var max_health: float = 100.0
@export var max_stamina: float = 100.0
## Pause after using stamina before it refills.
@export var stamina_regen_delay: float = 1.0
@export var stamina_regen_per_second: float = 25.0
## Seconds after swapping kits before the new weapon can be used.
@export var kit_swap_time: float = 0.3
