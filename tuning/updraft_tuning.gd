class_name UpdraftTuning
extends Resource
## The updraft, and the throw at the end of a grapple. Edit updraft.tres in the inspector.
## Speeds are m/s, times are seconds, distances are meters.

@export_group("Updraft")
## How high it launches you, straight up. A normal jump is 1.2.
@export var updraft_height: float = 8.0
## Only works on the ground, and only this often.
@export var updraft_cooldown: float = 5.0

@export_group("Grapple throw")
## Reaching what you hooked throws you this far above it.
@export var throw_height: float = 4.0
## Speed towards it at the same time, enough to land on top of a ledge.
@export var throw_forward: float = 7.0
## Something in the way may end the pull early. Further than this from the hook
## there is no throw.
@export var throw_reach: float = 3.0
