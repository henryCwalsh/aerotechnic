class_name UpdraftTuning
extends Resource
## The updraft, and the grapple that swings you. Edit updraft.tres in the inspector.
## Speeds are m/s, times are seconds, distances are meters.

@export_group("Updraft")
## How high it launches you, straight up. A normal jump is 1.2.
@export var updraft_height: float = 8.0
## Only works on the ground, and only this often.
@export var updraft_cooldown: float = 5.0

@export_group("Grapple")
## Instead of the katana's, which are 22 m and 2 s.
@export var grapple_range: float = 33.0
@export var grapple_cooldown: float = 1.0
## Bunny hops after each grapple. Jump must be held as you land.
@export var grapple_hops: int = 1

@export_group("Swing")
## Speed gained along the swing while a movement key is held. Half without.
@export var swing_push: float = 11.0
@export var swing_speed_cap: float = 22.0
## How fast the rope shortens until the swing clears the floor. A shorter rope
## swings quicker.
@export var reel_speed: float = 12.0
@export var shortest_rope: float = 4.0
## Between the feet and the floor at the lowest point.
@export var floor_gap: float = 1.0
## Swinging into a wall carries you up it, at least this fast.
@export var slowest_climb: float = 6.0
## Upward speed when the hook catches, so you leave the floor at once.
@export var swing_lift: float = 5.0
## Lets go by itself this far up the other side, in degrees. More throws you
## higher, less throws you farther.
@export var let_go_angle: float = 40.0
## Forward speed kept when you let go. Above 1 is a boost.
@export var let_go_boost: float = 1.1
@export var swing_max_time: float = 4.0
