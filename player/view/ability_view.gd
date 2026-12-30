class_name AbilityView
extends Node3D
## Placeholder grapple rope and ability sounds.
## Only reads the simulation and never changes it.

const HAND: Vector3 = Vector3(-0.25, -0.25, -0.4)

@onready var _player: Player = owner
@onready var _rope: MeshInstance3D = $Rope


func _ready() -> void:
	await _player.ready
	_player.abilities.dashed.connect($Dash.play)
	_player.abilities.grapple_fired.connect($Grapple.play)
	_player.abilities.grapple_missed.connect($GrappleMiss.play)
	_player.abilities.blinked.connect($Blink.play)
	_player.abilities.blink_failed.connect($GrappleMiss.play)
	# The jet sound is made to repeat without a gap.
	var jet := $Hover.stream as AudioStreamWAV
	jet.loop_mode = AudioStreamWAV.LOOP_FORWARD
	jet.loop_end = roundi(jet.get_length() * jet.mix_rate)


func _process(_delta: float) -> void:
	if _player.motor == null:
		return
	var hovering := _player.motor.data.state == MovementMotor.StateId.HOVER
	if hovering != $Hover.playing:
		$Hover.playing = hovering
	_rope.visible = _player.motor.data.state == MovementMotor.StateId.GRAPPLE
	if not _rope.visible:
		return
	var hand := to_global(HAND)
	var point := _player.abilities.data.grapple_point
	var length := maxf(hand.distance_to(point), 0.01)
	var steep := absf((point - hand).normalized().y) > 0.99
	_rope.look_at_from_position((hand + point) * 0.5, point, Vector3.RIGHT if steep else Vector3.UP)
	_rope.scale = Vector3(1.0, 1.0, length)
