class_name AbilityData
extends RefCounted
## The complete state of one player's movement abilities. Like MoveData, it can
## be saved and restored for network prediction.

## HAULING: on its way back with the core of Core Run.
enum Harpoon { STOWED, FLYING, STUCK, PULLING, REELING, HAULING }

var dash_cooldown_ticks: int = 0
var dash_ticks: int = 0
var dash_direction: Vector3 = Vector3.FORWARD
var dash_exit_speed: float = 0.0
## After a dash or blink, until you are clear of everyone you went through.
var passing: bool = false

var wall_ticks: int = 0
## Points away from the wall.
var wall_normal: Vector3 = Vector3.ZERO
var wall_start_height: float = 0.0

var heal_cooldown_ticks: int = 0
var heal_buffer_ticks: int = 0
## Counts up from 1 while smoking the cigarette. The health comes at the end.
var smoke_ticks: int = 0
## Counts down while the hand goes back. Only for show.
var smoked_ticks: int = 0

var grapple_cooldown_ticks: int = 0
var grapple_ticks: int = 0
var grapple_stuck_ticks: int = 0
var grapple_point: Vector3 = Vector3.ZERO
## Instance id of the grappled enemy, or 0 for a surface.
var grapple_enemy: int = 0

var harpoon: Harpoon = Harpoon.STOWED
var harpoon_position: Vector3 = Vector3.ZERO
var harpoon_direction: Vector3 = Vector3.FORWARD
var harpoon_distance: float = 0.0
var harpoon_ticks: int = 0

## Seconds of hover left.
var fuel: float = 0.0
var fuel_delay_ticks: int = 0
var blink_cooldown_ticks: int = 0

var satchel_charges: int = 0
var satchel_recharge_ticks: int = 0
## A Satchel.Stage. The rest only matters while one is out.
var satchel_stage: int = Satchel.Stage.NONE
var satchel_ticks: int = 0
var satchel_triggered: bool = false
var satchel_position: Vector3 = Vector3.ZERO
var satchel_velocity: Vector3 = Vector3.ZERO
var satchel_normal: Vector3 = Vector3.UP
## Bunny hops left from the latest satchel launch, wall kick or grapple.
var hops_left: int = 0
var wall_kick_cooldown_ticks: int = 0
## Since last touching the ground. A hop touches it too.
var wall_kicks_used: int = 0
var updraft_cooldown_ticks: int = 0
## In the air the updraft works once, until you touch the ground.
var air_updraft_used: bool = false
## How fast this pull gets, and where it lets go. Only for HarpoonPull.
var pull_speed: float = 0.0
var pull_goal: Vector3 = Vector3.ZERO
## Hops and kicks since last standing on the ground.
var boost_chain: int = 0
## The strong lift from a Flint-Knock works once, until you touch the ground.
var push_lift_used: bool = false

# Only for classes with free moves, see AvatarTuning.
## Since last touching the ground or a wall.
var air_jumps_used: int = 0
## The jump button is still down from a press in the air. Only that one glides.
var glide_armed: bool = false
var charge_ticks: int = 0
## Bunny hops in a row.
var hop_chain: int = 0
var power_sliding: bool = false
var pound_cooldown_ticks: int = 0
## Counts up from 1 while hanging in the air before the fall.
var pound_ticks: int = 0
var pound_start_height: float = 0.0
## How far the latest pound fell, and the time left to bounce off it.
var pound_fallen: float = 0.0
var pound_window_ticks: int = 0
var climb_ticks: int = 0
## Running up walls works once until you touch the ground.
var climb_used: bool = false

## Counts down while a bola is around the legs: slow, and none of the moves above.
var bola_ticks: int = 0
## Counts down after that. Until then no other bola works.
var bola_immune_ticks: int = 0


func copy() -> AbilityData:
	var other := AbilityData.new()
	other.dash_cooldown_ticks = dash_cooldown_ticks
	other.dash_ticks = dash_ticks
	other.dash_direction = dash_direction
	other.dash_exit_speed = dash_exit_speed
	other.passing = passing
	other.wall_ticks = wall_ticks
	other.wall_normal = wall_normal
	other.wall_start_height = wall_start_height
	other.heal_cooldown_ticks = heal_cooldown_ticks
	other.heal_buffer_ticks = heal_buffer_ticks
	other.smoke_ticks = smoke_ticks
	other.smoked_ticks = smoked_ticks
	other.grapple_cooldown_ticks = grapple_cooldown_ticks
	other.grapple_ticks = grapple_ticks
	other.grapple_stuck_ticks = grapple_stuck_ticks
	other.grapple_point = grapple_point
	other.grapple_enemy = grapple_enemy
	other.harpoon = harpoon
	other.harpoon_position = harpoon_position
	other.harpoon_direction = harpoon_direction
	other.harpoon_distance = harpoon_distance
	other.harpoon_ticks = harpoon_ticks
	other.fuel = fuel
	other.fuel_delay_ticks = fuel_delay_ticks
	other.blink_cooldown_ticks = blink_cooldown_ticks
	other.satchel_charges = satchel_charges
	other.satchel_recharge_ticks = satchel_recharge_ticks
	other.satchel_stage = satchel_stage
	other.satchel_ticks = satchel_ticks
	other.satchel_triggered = satchel_triggered
	other.satchel_position = satchel_position
	other.satchel_velocity = satchel_velocity
	other.satchel_normal = satchel_normal
	other.hops_left = hops_left
	other.wall_kick_cooldown_ticks = wall_kick_cooldown_ticks
	other.wall_kicks_used = wall_kicks_used
	other.updraft_cooldown_ticks = updraft_cooldown_ticks
	other.air_updraft_used = air_updraft_used
	other.pull_speed = pull_speed
	other.pull_goal = pull_goal
	other.boost_chain = boost_chain
	other.push_lift_used = push_lift_used
	other.air_jumps_used = air_jumps_used
	other.glide_armed = glide_armed
	other.charge_ticks = charge_ticks
	other.hop_chain = hop_chain
	other.power_sliding = power_sliding
	other.pound_cooldown_ticks = pound_cooldown_ticks
	other.pound_ticks = pound_ticks
	other.pound_start_height = pound_start_height
	other.pound_fallen = pound_fallen
	other.pound_window_ticks = pound_window_ticks
	other.climb_ticks = climb_ticks
	other.climb_used = climb_used
	other.bola_ticks = bola_ticks
	other.bola_immune_ticks = bola_immune_ticks
	return other
