class_name UpdraftTuning
extends Resource
## The updraft, and the grapple that builds speed. Edit updraft.tres in the inspector.
## Speeds are m/s, times are seconds, distances are meters.

@export_group("Updraft")
## How high it launches you, straight up. A normal jump is 1.2.
@export var updraft_height: float = 8.0
## Only works on the ground, and only this often.
@export var updraft_cooldown: float = 5.0

@export_group("Grapple")
## Instead of the katana's, which are 22 m and 2 s. Counted from firing.
@export var grapple_range: float = 33.0
@export var grapple_cooldown: float = 0.2
## Bunny hops after each grapple. Jump must be held as you land.
@export var grapple_hops: int = 1

## Aim help: without anything in reach on the crosshair, the harpoon goes for
## the nearest surface within this many degrees of it.
@export_range(0.0, 30.0) var aim_help: float = 12.0

@export_group("Pull")
## Every hook makes you this much faster than you were, up to pull_speed_max.
@export var speed_gain: float = 5.0
@export var pull_speed_min: float = 24.0
@export var pull_speed_max: float = 40.0
## How fast it gets you there, and how fast it stops you going anywhere else.
@export var pull_acceleration: float = 100.0
@export var pull_turning: float = 90.0
## From a target there is no way past, such as a high wall.
@export var let_go_distance: float = 1.3
## Most upward speed left when it lets go. The rest becomes speed forward.
@export var let_go_rise: float = 9.0
