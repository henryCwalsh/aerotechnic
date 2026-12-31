class_name MovementTuning
extends Resource
## Base movement values. Edit movement.tres in the inspector, not this file.
## Speeds are m/s, accelerations m/s², times are seconds.

@export_group("Run")
@export var run_speed: float = 8.0
@export var crouch_speed: float = 3.5
## How quickly you reach full speed and change direction.
@export var ground_acceleration: float = 80.0
## How quickly you stop with no keys held.
@export var ground_deceleration: float = 60.0
## How quickly speed above run_speed fades on the ground. Lower keeps momentum longer.
@export var overspeed_deceleration: float = 6.0

@export_group("Jump and air")
## Peak height in meters.
@export var jump_height: float = 1.2
## Higher is snappier and less floaty. Jump height stays the same.
@export var gravity: float = 22.0
## Steering strength in the air. Never adds speed beyond what you already have.
@export var air_acceleration: float = 30.0
## Turning when faster than running. Keeps all your speed.
@export var air_turn_degrees_per_second: float = 210.0
@export var max_fall_speed: float = 40.0
## Grace period to still jump after leaving a ledge.
@export var coyote_time: float = 0.1
## A jump pressed this long before landing still fires.
@export var jump_buffer_time: float = 0.1
## Share of uphill speed added to a jump. 0 ignores ramps.
@export_range(0.0, 1.0) var ramp_jump_carry: float = 0.5

@export_group("Bunny hop")
## Jumping close to the moment you land keeps your speed and adds a little.
## Each hop needs its own press. Only for classes with bunny_hop.
## A press this long before landing counts, and hops as you land.
@export var bunny_hop_early_time: float = 0.12
## And so does one this long after landing.
@export var bunny_hop_late_time: float = 0.1
## Speed added by each hop.
@export var bunny_hop_gain: float = 0.8
## Hops never take you past this, but never slow you down either.
@export var bunny_hop_speed_cap: float = 13.0
## Slower than this it is just a jump.
@export var bunny_hop_min_speed: float = 6.0

@export_group("Surf")
## On ramps too steep to stand on. Hold the side key that points into the ramp
## and the mouse picks your line. Steering turns you without costing speed:
## only height does, and dropping gives it back.
## How quickly you turn onto the line you look along. Below about 100 the ramp
## wins and you slip down.
@export var surf_turn_degrees_per_second: float = 260.0
## Share of the speed lost by dropping onto a ramp that you keep anyway.
@export_range(0.0, 1.0) var surf_landing_keep: float = 0.6
## Steeper than this is a wall.
@export_range(46.0, 89.0) var surf_max_angle_degrees: float = 84.0
## Bends up to this sharp are followed at full speed.
@export var surf_bend_degrees: float = 25.0
## You need to be this fast to run from the floor up a curved ramp.
@export var surf_enter_speed: float = 9.0
## Gravity while you surf up a ramp with speed. Lower carries you further up and
## throws you higher off the top. 1 costs as much speed as dropping gives.
@export_range(0.0, 1.0) var surf_climb_gravity: float = 0.4
## The help fades in between these two speeds, so nobody walks up a ramp, and is
## gone at the third, so going up and down does not speed you up forever.
@export var surf_climb_speeds: Vector3 = Vector3(5.0, 10.0, 26.0)
## The extra jump when you surf up and off the edge of a ramp, on top of
## fling_boost and below its cap. Rising slower than pop_from gives none.
@export var surf_pop: float = 3.0
@export var surf_pop_from: float = 1.5

@export_group("Fling")
## Gravity while riding up a curved ramp, below the speed cap.
@export_range(0.0, 1.0) var fling_climb_gravity: float = 0.5
## Shooting off the top of a ramp multiplies the speed upwards.
@export var fling_boost: float = 1.35
## The boost never takes you past this. 16 is about 6 meters above the ramp.
@export var fling_speed_cap: float = 16.0
## Rising slower than this is no fling.
@export var fling_min_speed: float = 3.0

@export_group("Slide")
## Slower than this, crouch just crouches.
@export var slide_min_start_speed: float = 6.0
@export var slide_boost: float = 3.0
## The boost never pushes you past this speed.
@export var slide_boost_speed_cap: float = 11.0
@export var slide_boost_cooldown: float = 1.5
@export var slide_friction: float = 5.0
## Multiplies gravity's pull along slopes, both downhill and uphill.
@export var slide_slope_strength: float = 1.0
@export var slide_max_speed: float = 18.0
## Below this the slide ends.
@export var slide_end_speed: float = 3.5
@export var slide_steer_degrees_per_second: float = 90.0

@export_group("Mantle")
## Ledges between these heights above your feet can be mantled.
@export var mantle_min_height: float = 0.3
@export var mantle_max_height: float = 1.6
## How far ahead of your body a ledge is noticed.
@export var mantle_reach: float = 0.6
## Jump pressed this long before a ledge comes within reach still climbs it.
@export var mantle_buffer_time: float = 0.2
@export var mantle_speed: float = 7.0
@export var mantle_min_exit_speed: float = 5.0

@export_group("Lean")
## How far the eyes move to the side and down. The feet stay where they are.
@export var lean_distance: float = 0.38
@export var lean_drop: float = 0.05
@export var lean_time: float = 0.16
@export_range(0.0, 1.0) var lean_speed_multiplier: float = 0.6

@export_group("Body and ground")
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.0
@export var body_radius: float = 0.4
## Distance from the top of the body down to the eyes. Shots start here.
@export var eye_offset_from_top: float = 0.15
@export_range(0.0, 89.0) var max_floor_angle_degrees: float = 46.0
## Keeps you on the ground over bumps and downhill.
@export var ground_snap_distance: float = 0.35
## Rising faster than this at the top of a ramp launches you.
@export var ramp_launch_speed: float = 4.5


func jump_speed() -> float:
	return sqrt(2.0 * gravity * jump_height)
