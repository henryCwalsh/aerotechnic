class_name DebugOverlay
extends CanvasLayer
## Minimal speed and state readout. Step 2 grows this into the full overlay.

@export var player: Player

@onready var _label: Label = $Label


func _process(_delta: float) -> void:
	var motor := player.motor
	_label.text = "%5.1f m/s   %s" % [
		MovementMotor.flatten(motor.data.velocity).length(), motor.state_name()]
