class_name BedlamTuning
extends Resource
## Bedlam: how many bludgers there are, and how they and the snitch fly.
## Throwing and carrying a bludger is as in Core Run, see CoreTuning.

@export_group("Bludgers")
@export_range(1, 8) var bludgers: int = 5
## Metres per second while they fly by themselves, and how hard they turn.
@export var bludger_slowest: float = 11.0
@export var bludger_fastest: float = 19.0
@export var bludger_turn: float = 42.0
## Seconds after a throw or a drop until it takes off by itself again.
@export var bludger_rest: float = 1.5
## They all start in a ring this wide, this high above the floor.
@export var start_ring: float = 2.6
@export var start_height: float = 1.2

@export_group("Snitch")
## Of the ball itself. The one of Core Run has 0.28.
@export var snitch_radius: float = 0.1
## From a body to the snitch.
@export var snitch_reach: float = 0.6
@export var snitch_slowest: float = 28.0
@export var snitch_fastest: float = 40.0
@export var snitch_turn: float = 95.0
## It darts away from anyone this close who it can see.
@export var scare_range: float = 12.0
@export var dart_speed: float = 50.0
@export var dart_time: float = 0.5
## Seconds after a dart until it can do it again. That is when to catch it.
@export var dart_wait: float = 0.5
## Every now and then it hovers for a moment, if nobody it sees is this close.
@export var hover_room: float = 22.0
@export var hover_every: Vector2 = Vector2(9.0, 16.0)
@export var hover_time: float = 1.1
@export var hover_speed: float = 3.0
