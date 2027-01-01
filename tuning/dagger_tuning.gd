class_name DaggerTuning
extends Resource
## The dagger that everyone pulls with the melee key, whatever is in their hands.
## The katana has its own stab instead. Edit dagger.tres in the inspector, not this file.

## In ticks of health, of which everyone has 5. One tick is 20 health, so this is 15.
## It is the same from every side.
@export var damage: float = 0.75
@export_group("Time, in seconds")
## From the key until the weapon works again. Another stab can start then.
@export var stab_time: float = 0.65
## The weapon goes down and the dagger comes out before it can hit.
@export var windup_time: float = 0.2
## How long it can hit. Each target is hit once per stab.
@export var active_time: float = 0.1
## Pressed a moment too early, it waits this long.
@export var buffer_time: float = 0.2
@export_group("Hit area in front of the eyes, in meters")
## Shorter than any attack of the katana.
@export var reach: float = 2.2
@export var hit_width: float = 0.9
@export var hit_height: float = 1.4
