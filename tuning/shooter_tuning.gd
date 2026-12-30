class_name ShooterTuning
extends Resource
## How the shooting dummy behaves. Damage, magazine and reload always come from
## rifle.tres, so blocking is tested against the real gun.

## Half the real rifle's rate, to make practice easier. Use 10 for the real thing.
@export var shots_per_second: float = 5.0
## Half-angle of its aim error in degrees. Lower is more accurate.
@export var spread: float = 1.2
## It ignores players further away than this.
@export var sight_range: float = 24.0
## How long it must see you before it fires.
@export var reaction_time: float = 0.5
