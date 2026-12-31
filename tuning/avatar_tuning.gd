class_name AvatarTuning
extends Resource
## Moves only the Avatar has. Edit avatar.tres in the inspector. Players change
## their own copy on the Avatar screen, see AvatarBuild.
## Speeds are m/s, times are seconds, distances are meters.

@export_group("Sprint")
@export var sprint_speed: float = 11.5
## Share of the sprint that remains when running sideways or backwards. 0 only sprints forward.
@export_range(0.0, 1.0) var sprint_sideways: float = 0.4

@export_group("Power slide")
## Instead of the normal slide's, when sliding out of a sprint.
@export var power_slide_boost: float = 4.0
@export var power_slide_speed_cap: float = 17.0
## Multiplies the slide's friction.
@export_range(0.0, 1.0) var power_slide_friction: float = 0.7

@export_group("Slide jump")
@export var slide_jump_boost: float = 2.5
## Never pushes you past this speed, but never slows you down either.
@export var slide_jump_speed_cap: float = 20.0
@export var slide_jump_height: float = 1.6

@export_group("Air jump")
@export var air_jump_count: int = 1
@export var air_jump_height: float = 1.6
## How much of your speed turns to where you are steering.
@export_range(0.0, 1.0) var air_jump_turn: float = 0.6

@export_group("Charged jump")
@export var charge_jump_time: float = 0.7
@export var charge_jump_height: float = 6.0

@export_group("Bunny hop")
## Extra speed for every hop in a row, on top of bunny_hop_gain.
@export var hop_chain_gain: float = 0.15
## Hops in a row after which that stops growing.
@export var hop_chain_most: int = 8
## How much of your speed turns to where you are steering on each hop.
@export_range(0.0, 1.0) var hop_turn: float = 0.35

@export_group("Air strafe")
## How quickly strafing turns into speed. Higher is easier.
@export var air_strafe_acceleration: float = 60.0
## The sideways speed strafing works towards. Higher gains more per turn.
@export var air_strafe_width: float = 1.6
@export var air_strafe_speed_cap: float = 26.0

@export_group("Ground pound")
@export var pound_speed: float = 42.0
## Hangs in the air this long first.
@export var pound_windup: float = 0.1
@export var pound_cooldown: float = 0.6
@export var pound_radius: float = 5.0
## Ticks of health at the center, for a fall of pound_full_height. Less from lower down.
@export var pound_damage: float = 2.0
@export var pound_full_height: float = 10.0
## How fast enemies are thrown up.
@export var pound_lift: float = 8.0
## Jump this soon after landing to bounce, or hold crouch as you land to slide.
@export var pound_window: float = 0.3
## Share of the height you fell that a bounce gives back, on top of a normal jump.
@export_range(0.0, 1.5) var pound_bounce: float = 0.6
@export var pound_bounce_most: float = 9.0
## Slide speed for a fall of pound_full_height.
@export var pound_slide_speed: float = 19.0

@export_group("Glide")
@export var glide_fall_speed: float = 2.2
## Gets you up to this speed by itself. More comes from diving.
@export var glide_speed: float = 12.0
## Looking down trades height for speed, up to here.
@export var glide_dive_speed: float = 28.0
@export var glide_turn_degrees_per_second: float = 140.0

@export_group("Wall climb")
@export var wall_climb_time: float = 0.8
@export var wall_climb_speed: float = 7.5
## Jumping off pushes this hard away from the wall.
@export var wall_climb_jump_push: float = 8.0

@export_group("Existing moves")
## Share of your running speed that an updraft keeps.
@export_range(0.0, 1.0) var updraft_carry: float = 1.0
