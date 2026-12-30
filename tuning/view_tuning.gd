class_name ViewTuning
extends Resource
## Camera feel only. Nothing here affects gameplay.

## Raise this to turn further for the same mouse movement.
@export var mouse_degrees_per_count: float = 0.05
## Vertical field of view in degrees. 75 is about 107 horizontal at 16:9.
@export_range(50.0, 110.0) var field_of_view: float = 75.0
## Extra field of view at fast_speed.
@export var speed_fov_bonus: float = 6.0
@export var run_speed_reference: float = 8.0
@export var fast_speed_reference: float = 16.0
## Sword kit only. Sliding with the gun keeps the view level.
@export var slide_roll_degrees: float = 3.0
## Camera leans away from the wall during a wall run.
@export var wall_run_roll_degrees: float = 9.0
## How quickly height, roll and field of view catch up. Higher is snappier.
@export var smoothing: float = 14.0
