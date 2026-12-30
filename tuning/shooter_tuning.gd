class_name ShooterTuning
extends Resource
## How the shooting dummy behaves. Damage, magazine and reload always come from
## rifle.tres, so blocking is tested against the real gun.

## Half the real rifle's rate, to make practice easier. Use 10 for the real thing.
@export var shots_per_second: float = 5.0
## It ignores players further away than this.
@export var sight_range: float = 24.0
## How long it must see you before it fires.
@export var reaction_time: float = 0.5

@export_group("Aim")
## It aims at where you were this long ago, so sudden moves throw it off.
@export var tracking_delay: float = 0.28
## How well it leads a steady runner. 0 always trails behind, 1 leads perfectly.
@export_range(0.0, 1.0) var lead: float = 0.72
## Degrees per second. Lower makes it easier to run or dash around.
@export var turn_speed: float = 150.0
## How far its aim drifts around you, in degrees. Doubled when it first sees you.
@export var wander: float = 2.4
## Random error per bullet, as a half-angle in degrees.
@export var spread: float = 1.5
