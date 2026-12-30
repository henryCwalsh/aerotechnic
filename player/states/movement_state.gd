class_name MovementState
extends RefCounted
## Base class for movement states. States hold no data of their own:
## everything that must persist between ticks lives in MoveData.


func enter(_motor: MovementMotor, _command: InputCommand) -> void:
	pass


## Simulates one tick and returns the StateId to use next.
func tick(_motor: MovementMotor, _command: InputCommand) -> int:
	return MovementMotor.StateId.AIR
