class_name HealTuning
extends Resource
## The cigarette on G, which everyone has. Edit heal.tres in the inspector, not
## this file. Times are seconds.

## Ticks of health one cigarette gives back. It never goes above full health.
@export_range(0.0, 5.0, 0.5) var heal: float = 2.5
## Until the next one, counted from when the last one worked.
@export var cooldown: float = 8.0
## From pressing the button until the health comes. You can move, but not
## attack, block or grapple. Changing weapons stops it and costs nothing.
@export var smoke_time: float = 1.2
## Pressed this long before a slash, a reload or the harpoon is done, it still happens.
@export var buffer_time: float = 0.4


## When the health comes, in ticks after the press.
func works_at() -> int:
	return maxi(1, Ticks.from_seconds(smoke_time))
