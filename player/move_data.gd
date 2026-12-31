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
## The steep ramp touched last tick, or zero.
var surf_normal: Vector3 = Vector3.ZERO
## Came off a ramp and has not landed since.
var surfed: bool = false
## On a LaunchRamp, on its foot or higher up.
var on_curve: bool = false
## Was already flung up on this climb.
var flung: bool = false
var body_height: float = 1.8
## Multiplies run and crouch speed. Lowered while blocking.
var speed_scale: float = 1.0

## -1 is all the way to the left, 1 to the right.
var lean: float = 0.0
## Look yaw last tick. Leaning goes to the side of it.
var look_yaw: float = 0.0

var coyote_ticks: int = 0
var jump_buffer_ticks: int = 0
## A jump press that may still climb a ledge.
var climb_buffer_ticks: int = 0
var slide_boost_cooldown_ticks: int = 0
## A jump press in the air that hops if you land before it runs out.
var hop_buffer_ticks: int = 0
## Time left after landing in which a jump is a bunny hop.
var hop_window_ticks: int = 0
var landing_velocity: Vector3 = Vector3.ZERO

var mantle_from: Vector3 = Vector3.ZERO
var mantle_to: Vector3 = Vector3.ZERO
var mantle_tick: int = 0
var mantle_total_ticks: int = 1

## Until a kickoff. Before it you can only look around.
var held_ticks: int = 0


func copy() -> MoveData:
	var other := MoveData.new()
	other.position = position
	other.velocity = velocity
	other.state = state
	other.previous_buttons = previous_buttons
	other.grounded = grounded
	other.ground_normal = ground_normal
	other.surf_normal = surf_normal
	other.surfed = surfed
	other.flung = flung
	other.on_curve = on_curve
	other.body_height = body_height
	other.speed_scale = speed_scale
	other.lean = lean
	other.look_yaw = look_yaw
	other.coyote_ticks = coyote_ticks
	other.jump_buffer_ticks = jump_buffer_ticks
	other.climb_buffer_ticks = climb_buffer_ticks
	other.slide_boost_cooldown_ticks = slide_boost_cooldown_ticks
	other.hop_buffer_ticks = hop_buffer_ticks
	other.hop_window_ticks = hop_window_ticks
	other.landing_velocity = landing_velocity
	other.mantle_from = mantle_from
	other.mantle_to = mantle_to
	other.mantle_tick = mantle_tick
	other.mantle_total_ticks = mantle_total_ticks
	other.held_ticks = held_ticks
	return other
