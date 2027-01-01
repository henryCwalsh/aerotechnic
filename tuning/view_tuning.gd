class_name ViewTuning
extends Resource
## Camera feel only. Nothing here affects gameplay.

## Raise this to turn further for the same mouse movement.
@export var mouse_degrees_per_count: float = 0.05
## Vertical field of view in degrees. 75 is about 107 horizontal at 16:9.
@export_range(50.0, 110.0) var field_of_view: float = 75.0
## While looking through the rifle's sight. Lower zooms in more.
@export_range(20.0, 110.0) var aim_field_of_view: float = 54.0
## 1 moves things under the crosshair as fast as without the zoom.
@export_range(0.1, 2.0) var aim_sensitivity: float = 1.0
## Extra field of view at fast_speed.
@export var speed_fov_bonus: float = 6.0
@export var run_speed_reference: float = 8.0
@export var fast_speed_reference: float = 16.0
## Sword kit only. Sliding with the gun keeps the view level.
@export var slide_roll_degrees: float = 3.0
## Crouching and standing up take about twice this long. The eyes start and
## stop moving gently.
@export var crouch_smooth_time: float = 0.075
## Extra field of view and sideways lean during a dash. 0 is off.
@export var dash_fov_bonus: float = 7.0
@export var dash_roll_degrees: float = 2.5
## How much the weapon moves while walking and turning. 0 is off.
@export_range(0.0, 2.0) var weapon_bob: float = 1.0
@export_range(0.0, 2.0) var weapon_sway: float = 1.0
## Camera leans away from the wall during a wall run.
@export var wall_run_roll_degrees: float = 9.0
## The same while surfing a steep ramp.
@export var surf_roll_degrees: float = 4.0
## Extra field of view while slamming down.
@export var pound_fov_bonus: float = 7.0
## The view leans into turns while gliding, and rocks a little on a wall climb.
@export var glide_roll_degrees: float = 12.0
@export var wall_climb_roll_degrees: float = 1.6
## The view tips to the side while climbing a ledge. Never moves the aim.
@export var climb_roll_degrees: float = 3.0
## Camera lean in the direction of a katana cut. Never moves the aim. 0 is off.
@export var slash_tilt_degrees: float = 2.5
## Faint streak behind the blade during a cut. 0 is off.
@export_range(0.0, 1.0) var slash_trail_opacity: float = 0.5
## Seconds the blade sticks when it hits. Only the picture waits. 0 is off.
@export var slash_hit_pause: float = 0.05
## The same for a stab that goes in.
@export var stab_hit_pause: float = 0.12
## How quickly height, roll and field of view catch up. Higher is snappier.
@export var smoothing: float = 14.0
## Ticks of health left when the borders of the screen start to glow red.
@export var low_health_from: float = 2.0
## How strong the glow is then, and with the last half tick. 0 is off.
@export_range(0.0, 1.0) var low_health_faint: float = 0.32
@export_range(0.0, 1.0) var low_health_strong: float = 0.78
## How far it comes in from the borders, as a share of the screen's height.
@export_range(0.05, 0.4) var low_health_reach: float = 0.3
@export var low_health_color: Color = Color(0.78, 0.03, 0.03)
## With this many ticks or less it breathes: this much weaker in between, and
## so many seconds each time.
@export var low_health_breath_from: float = 1.0
@export_range(0.0, 1.0) var low_health_breath: float = 0.3
@export var low_health_breath_time: float = 1.6
