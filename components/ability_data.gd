class_name AbilityData
extends RefCounted
## The complete state of one player's movement abilities. Like MoveData, it can
## be saved and restored for network prediction.

enum Harpoon { STOWED, FLYING, STUCK, PULLING, REELING }

var dash_cooldown_ticks: int = 0
var dash_ticks: int = 0
var dash_direction: Vector3 = Vector3.FORWARD
var dash_exit_speed: float = 0.0

var wall_ticks: int = 0
## Points away from the wall.
var wall_normal: Vector3 = Vector3.ZERO
var wall_start_height: float = 0.0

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


func copy() -> AbilityData:
	var other := AbilityData.new()
	other.dash_cooldown_ticks = dash_cooldown_ticks
	other.dash_ticks = dash_ticks
	other.dash_direction = dash_direction
	other.dash_exit_speed = dash_exit_speed
	other.wall_ticks = wall_ticks
	other.wall_normal = wall_normal
	other.wall_start_height = wall_start_height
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
	return other
