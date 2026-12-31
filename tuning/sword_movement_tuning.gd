class_name SwordMovementTuning
extends Resource
## Dash, wall run and grapple. Edit sword_movement.tres in the inspector.
## Speeds are m/s, times are seconds, distances are meters.

@export_group("Dash")
@export var dash_speed: float = 22.0
## With dash_speed, sets the distance. These values cover about 4.7 m.
@export var dash_time: float = 0.25
## Share of the dash at full speed. After that it slows down smoothly.
@export_range(0.0, 0.95) var dash_ease_start: float = 0.4
## Short while testing. Was 3.2.
@export var dash_cooldown: float = 2.0
## Speed kept afterwards. If you were already faster, you keep that instead.
@export var dash_exit_speed: float = 11.0

@export_group("Speed shot")
## How much faster you run, crouch, wall run and slide while it works.
@export var speed_shot_multiplier: float = 1.3
@export var speed_shot_time: float = 10.0
## Counted from pressing the button. Short while testing.
@export var speed_shot_cooldown: float = 15.0
## From pressing the button until it works. The puff itself goes on a little longer. You can move, but not slash, block
## or grapple.
@export var speed_shot_smoke_time: float = 0.45
## Pressed this long before a slash or the harpoon is done, it still happens.
@export var speed_shot_buffer_time: float = 0.4

@export_group("Wall run")
@export var wall_run_time: float = 1.5
@export var wall_run_speed: float = 10.0
@export var wall_run_acceleration: float = 20.0
## You must be moving at least this fast to start.
@export var wall_run_min_speed: float = 5.0
## Share of normal gravity while on the wall.
@export_range(0.0, 1.0) var wall_run_gravity: float = 0.12
## Upward speed when you touch the wall is kept between these two.
@export var wall_run_lift_min: float = 1.5
@export var wall_run_lift_max: float = 2.5
## How close a wall must be to grab it.
@export var wall_run_reach: float = 0.35
## Push away from the wall when you jump off. Jump height is the normal one.
@export var wall_jump_push: float = 6.0

@export_group("Wall kick")
## Hitting a wall in the air within this many degrees of head-on kicks you off
## it. Speeds and the number of kicks are in blast_movement_tuning.gd. Holding
## crouch, or a ledge you could climb, stops it.
@export_range(0.0, 60.0) var wall_kick_angle: float = 35.0

@export_group("Grapple")
@export var grapple_range: float = 22.0
## How fast the harpoon flies out. Slower gives enemies time to dodge it.
@export var harpoon_speed: float = 100.0
## How fast it comes back. You cannot fire again until it has.
@export var harpoon_reel_speed: float = 120.0
## How fast it pulls you.
@export var grapple_speed: float = 30.0
@export var grapple_acceleration: float = 90.0
## Counted from firing. A miss costs nothing. 0 is none: only the harpoon has
## to come back first. Was 4.5, and later 2.
@export var grapple_cooldown: float = 0.0
@export var grapple_max_time: float = 1.6
## Aim help against enemies, as a radius around the crosshair.
@export var grapple_enemy_assist: float = 0.6
## Pull ends this far from a surface, or from an enemy.
@export var grapple_stop_distance: float = 1.3
@export var grapple_enemy_stop_distance: float = 2.0
## Speed kept after the pull.
@export var grapple_exit_speed: float = 14.0
## Keep this above run_speed, or a fleeing enemy slips away as you arrive.
@export var grapple_enemy_exit_speed: float = 10.0
