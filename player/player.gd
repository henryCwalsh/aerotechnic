class_name Player
extends CharacterBody3D
## Connects input to the simulation. All gameplay happens in simulate_tick().

@export var movement_tuning: MovementTuning

var motor: MovementMotor
## Feet position before the latest tick, so the camera can smooth between ticks.
var previous_position: Vector3
var current_tick: int = 0
var _spawn: Vector3

@onready var input: PlayerInput = $PlayerInput
@onready var _collider: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	_spawn = global_position
	previous_position = global_position
	input.yaw = global_rotation.y
	global_rotation = Vector3.ZERO  # The body never turns, only the look angles do.
	motor = MovementMotor.new(self, _collider, movement_tuning)


func _physics_process(_delta: float) -> void:
	simulate_tick(input.sample(current_tick))


func simulate_tick(command: InputCommand) -> void:
	previous_position = global_position
	motor.simulate(command)
	current_tick += 1


func respawn() -> void:
	motor.teleport(_spawn)
	previous_position = _spawn
