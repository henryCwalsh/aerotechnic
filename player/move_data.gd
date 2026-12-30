class_name MoveData
extends RefCounted
## The complete movement state of one player. Copying this and restoring it
## later must give the same results, which network prediction will rely on.

var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var state: int = MovementMotor.StateId.AIR
var previous_buttons: int = 0

var grounded: bool = false
var ground_normal: Vector3 = Vector3.UP
var body_height: float = 1.8
## Multiplies run and crouch speed. Lowered while blocking.
var speed_scale: float = 1.0

var coyote_ticks: int = 0
var jump_buffer_ticks: int = 0
## A jump press that may still climb a ledge.
var climb_buffer_ticks: int = 0
var slide_boost_cooldown_ticks: int = 0

var mantle_from: Vector3 = Vector3.ZERO
var mantle_to: Vector3 = Vector3.ZERO
var mantle_tick: int = 0
var mantle_total_ticks: int = 1


func copy() -> MoveData:
	var other := MoveData.new()
	other.position = position
	other.velocity = velocity
	other.state = state
	other.previous_buttons = previous_buttons
	other.grounded = grounded
	other.ground_normal = ground_normal
	other.body_height = body_height
	other.speed_scale = speed_scale
	other.coyote_ticks = coyote_ticks
	other.jump_buffer_ticks = jump_buffer_ticks
	other.climb_buffer_ticks = climb_buffer_ticks
	other.slide_boost_cooldown_ticks = slide_boost_cooldown_ticks
	other.mantle_from = mantle_from
	other.mantle_to = mantle_to
	other.mantle_tick = mantle_tick
	other.mantle_total_ticks = mantle_total_ticks
	return other
