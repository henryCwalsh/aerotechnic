class_name FootSounds
extends Node3D
## Footsteps, landings and slides, for you and for everyone you can hear.
## Crouching is silent. Only reads the simulation.

const STEP_LENGTH: float = 2.3
const QUIET_BELOW: float = 4.5
const LANDING_FROM: float = 4.0
const HEAVY_FROM: float = 11.0

var _walked: float = 0.0
var _was_grounded: bool = true
var _was_sliding: bool = false
var _was_flung: bool = false
## Time until the ramp under you is heard again.
var _surf_wait: float = 0.0
var _fall: float = 0.0

@onready var _player: Player = owner


func _physics_process(_delta: float) -> void:
	if _player.motor == null or not _player.health.is_alive():
		return
	var move := _player.motor.data
	var speed := MovementMotor.flatten(move.velocity).length()
	var slow: SlowPaceTuning = _player.abilities.slow_tuning if _player.abilities.mobility.slow_pace else null
	var sliding := move.state == MovementMotor.StateId.SLIDE
	# The power slide and the ground pound have sounds of their own, see MovesView.
	if sliding and not _was_sliding and not _player.abilities.data.power_sliding:
		_play(^"Slide", 1.0, 0.0)
	_was_sliding = sliding
	_surf_wait -= Ticks.DELTA
	if move.surf_normal != Vector3.ZERO and _surf_wait <= 0.0:
		_surf_wait = 0.45
		_play(^"Slide", clampf(0.8 + move.velocity.length() * 0.018, 0.8, 1.35), -7.0)
	if move.flung and not _was_flung:
		_play(^"Fling", clampf(0.85 + move.velocity.y * 0.02, 0.85, 1.25), 0.0)
	_was_flung = move.flung
	if move.grounded and not _was_grounded and _fall > LANDING_FROM:
		$Land.set(&"stream", Sounds.of(&"land_heavy" if _fall > HEAVY_FROM else &"land_light"))
		_play(^"Land", 1.0, lerpf(-8.0, 2.0, clampf(inverse_lerp(LANDING_FROM, 16.0, _fall), 0.0, 1.0)))
		_walked = 0.0
	_was_grounded = move.grounded
	_fall = 0.0 if move.grounded or move.state == MovementMotor.StateId.POUND else maxf(0.0, -move.velocity.y)
	if move.state in [MovementMotor.StateId.GROUND, MovementMotor.StateId.WALL_RUN] and speed > (slow.quiet_below if slow else QUIET_BELOW):
		_walked += speed * Ticks.DELTA
		var step := slow.step_length if slow else STEP_LENGTH
		if _walked >= step:
			_walked -= step
			$Step.set(&"stream", Sounds.on("step", _under(move)))
			_play(^"Step", randf_range(0.95, 1.05), randf_range(-2.0, 0.0))


## What the feet, or the wall under them, are on.
func _under(move: MoveData) -> Surfaces.Kind:
	var way := Vector3.DOWN * 0.6
	if move.state == MovementMotor.StateId.WALL_RUN:
		way = -_player.abilities.data.wall_normal * 1.0
	var from := _player.global_position + Vector3.UP * 0.3
	var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + way, MovementMotor.WORLD_MASK))
	return Surfaces.kind_at(hit.collider) if hit else Surfaces.Kind.CONCRETE


## The player is an AudioStreamPlayer for you and a 3D one for others.
func _play(sound: NodePath, pitch: float, louder: float) -> void:
	var node := get_node(sound)
	if not node.has_meta(&"volume"):
		node.set_meta(&"volume", node.get(&"volume_db"))
	node.set(&"volume_db", float(node.get_meta(&"volume")) + louder)
	node.set(&"pitch_scale", pitch)
	node.call(&"play")
