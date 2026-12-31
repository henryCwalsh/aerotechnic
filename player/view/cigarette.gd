class_name Cigarette
extends Node3D
## The cigarette in the left hand: burns down behind the ember, keeps its ash
## until it lets go, and blows the smoke out afterwards. Only for show.

## The far end of the ash hangs down this much, in metres.
const DROOP: float = 0.013

var _ash: Array[MeshInstance3D] = []
var _rest: Array[Transform3D] = []
## Ash that has not dropped yet.
var _has_ash: bool = false
var _smoke: Node3D

@onready var _player: Player = owner
@onready var _paper: MeshInstance3D = $Paper
@onready var _ember: MeshInstance3D = $Ember


func _ready() -> void:
	for i: int in SmokeMotion.CHUNKS:
		_ash.append(get_node("Ash%d" % (i + 1)) as MeshInstance3D)
		_rest.append(_ash[i].transform)
	_smoke = SmokeEffects.tip_smoke()
	_ember.add_child(_smoke)


## Called every frame by the arms, which are at camera.
func follow(motion: SmokeMotion, arms_shown: bool, camera: Transform3D) -> void:
	var on := arms_shown and motion.shown
	if _has_ash and (motion.let_go or not on):
		_drop(motion, camera)
	if on and not visible:
		visible = true
		_smoke.call(&"set_strength", 0.0)
	visible = on
	if not on:
		_smoke.call(&"set_strength", 0.0)
		return
	global_transform = (camera * motion.place()).scaled_local(Vector3.ONE * SmokeMotion.SIZE)
	if motion.burnt > 0.02 and not motion.let_go:
		_has_ash = true
	var front := SmokeMotion.PAPER * (1.0 - motion.burnt)
	_paper.visible = motion.burnt < 0.995
	_paper.scale.z = maxf(0.004, 1.0 - motion.burnt)
	_ember.visible = not motion.let_go
	_ember.position = Vector3(0, 0, -SmokeMotion.FILTER - front)
	_ember.set_instance_shader_parameter(&"glow", lerpf(0.35, 1.0, motion.pull))
	_smoke.call(&"set_strength", 0.0 if motion.let_go or motion.up < 0.98 else 0.3 + 0.7 * motion.pull)
	for i: int in _ash.size():
		var piece := _ash[i]
		var middle := -_rest[i].origin.z - SmokeMotion.FILTER
		piece.visible = _has_ash and middle > front - 0.004
		if not piece.visible:
			continue
		# Bends more the longer it gets, and wobbles when the puff stops.
		var free := maxf(0.0, middle - front) / SmokeMotion.PAPER
		var wobble := 1.0 + 0.5 * sin(motion.time * 34.0) * (motion.out + 0.3 * motion.pull)
		var down := DROOP * free * free * wobble
		var turn := Basis(Vector3.RIGHT, -2.0 * DROOP * free / SmokeMotion.PAPER * wobble)
		var grow := smoothstep(-0.004, 0.006, middle - front)
		piece.transform = Transform3D(turn * _rest[i].basis.scaled(Vector3.ONE * lerpf(0.6, 1.0, grow)), _rest[i].origin + Vector3.DOWN * down)


## The whole column comes off at once, and out comes the smoke.
func _drop(motion: SmokeMotion, camera: Transform3D) -> void:
	_has_ash = false
	var pieces: Array[MeshInstance3D] = []
	for piece: MeshInstance3D in _ash:
		if piece.visible:
			pieces.append(piece)
	if is_inside_tree() and not pieces.is_empty():
		SmokeEffects.drop_ash(self, pieces, _player.motor.data.velocity)
	for piece: MeshInstance3D in _ash:
		piece.visible = false
	if motion.burnt < 0.9:
		return  # Put away before it was finished.
	var first_person := not (_player.get_node(^"PlayerView") as PlayerView).is_remote
	SmokeEffects.exhale(self, camera * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.09, -0.12)), first_person)
	$Exhale.call(&"play")
