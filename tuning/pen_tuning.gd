class_name PenTuning
extends Resource
## The third weapon, which everyone carries. Edit pen.tres in the inspector,
## not this file.

## Ticks of health one hit gives back. It never goes above full health.
@export_range(0.0, 5.0, 0.5) var heal: float = 2.5
## Seconds until the next hit, counted from when the last one worked.
@export var cooldown: float = 8.0
@export_group("One hit, in seconds")
## Up to the mouth.
@export var raise_time: float = 0.36
## The health comes at the end of this. Putting it away earlier gives nothing.
@export var inhale_time: float = 0.85
## Back down, while the smoke comes out.
@export var lower_time: float = 0.45
@export_group("Only for show")
## Twirling it with a right click.
@export var flip_time: float = 1.0


## When the health comes, in ticks after the click.
func works_at() -> int:
	return maxi(1, Ticks.from_seconds(raise_time + inhale_time))


func hit_ticks() -> int:
	return works_at() + Ticks.from_seconds(lower_time)
