class_name PenTuning
extends Resource
## The third weapon, which everyone carries. It does no harm, but you run faster
## with it. Edit pen.tres in the inspector, not this file.

## How much faster you run while it is in hand.
@export var run_speed_multiplier: float = 1.2
@export_group("One hit, only for show, in seconds")
## Up to the mouth.
@export var raise_time: float = 0.36
@export var inhale_time: float = 0.85
## Back down, while the smoke comes out.
@export var lower_time: float = 0.45
@export_group("Only for show")
## Twirling it with a right click.
@export var flip_time: float = 1.0
## The same with the butterfly knife, which does a longer trick.
@export var knife_flip_time: float = 2.2


## When the smoke comes out, in ticks after the click.
func breathes_out_at() -> int:
	return maxi(1, Ticks.from_seconds(raise_time + inhale_time))


func flip_ticks(butterfly: bool) -> int:
	return Ticks.from_seconds(knife_flip_time if butterfly else flip_time)


func hit_ticks() -> int:
	return breathes_out_at() + Ticks.from_seconds(lower_time)
