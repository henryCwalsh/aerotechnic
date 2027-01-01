class_name DaggerView
extends HandsView
## The dagger of the melee key, the same with every weapon: what was in the hands
## drops out of sight, the right hand comes up with the dagger, stabs and goes
## back down, and the weapon returns. Everything follows from dagger_tick, so
## other players look the same. Only reads the simulation and never changes it.

## Poses as [middle of the fist, where the blade points, where its edge faces,
## the elbow], in camera space.
const LOW: Array[Vector3] = [Vector3(0.30, -0.56, -0.22), Vector3(-0.10, 0.75, -0.65), Vector3(-1.0, 0.0, 0.0), Vector3(0.38, -0.86, 0.10)]
const BACK: Array[Vector3] = [Vector3(0.245, -0.190, -0.34), Vector3(-0.50, 0.42, -1.0), Vector3(-1.0, -0.15, 0.3), Vector3(0.42, -0.50, 0.03)]
const OUT: Array[Vector3] = [Vector3(0.125, -0.150, -0.56), Vector3(-0.46, 0.36, -1.0), Vector3(-1.0, -0.05, 0.3), Vector3(0.36, -0.44, -0.18)]
## The fist in the space of the model.
const FIST_AT: Vector3 = Vector3(0.0, -0.080, 0.0)
const HOLD: ArmPose = preload("res://models/arm_poses/katana_right.tres")

## Seconds: until the weapon is down, and how long it needs to come back up.
const WEAPON_DOWN: float = 0.08
const WEAPON_UP: float = 0.13
const STRIKE: float = 0.05

## True while the dagger is in the hand and the weapon is not to be seen.
var out: bool = false
## 0 to 1: how far down the weapon is, while it can be seen.
var away: float = 0.0

@onready var _model: Node3D = $Model
@onready var _player: Player = owner


func _ready() -> void:
	_hang_left()
	tight = 1.0
	await _player.ready
	_player.weapons.dagger_drawn.connect(func() -> void: _play($Draw))


func close_fingers(right_fingers: HandFingers, left_fingers: HandFingers) -> void:
	super(right_fingers, left_fingers)
	right_fingers.start(HOLD, &"katana")


## Called by WeaponView every frame, before it places anything.
func follow(delta: float) -> void:
	var tick := _player.weapons.data.dagger_tick
	var tuning := _player.weapons.dagger.tuning
	var time := (tick - 1 + Engine.get_physics_interpolation_fraction()) * Ticks.DELTA
	var back := tuning.stab_time - WEAPON_UP
	out = tick > 0 and time >= WEAPON_DOWN and time < back
	visible = out
	if tick == 0:
		away = move_toward(away, 0.0, delta / WEAPON_UP)  # Cut short, it still comes up from below.
		return
	away = smoothstep(0.0, WEAPON_DOWN, time) if time < back else 1.0 - smoothstep(back, tuning.stab_time, time)
	if not out:
		return
	var struck := tuning.windup_time + tuning.active_time
	var drawn := smoothstep(WEAPON_DOWN - 0.03, tuning.windup_time - 0.03, time)
	# Fast out, and it stays there while it can hit.
	var share := clampf((time - tuning.windup_time) / STRIKE, 0.0, 1.0)
	share = 1.0 - (1.0 - share) * (1.0 - share)
	var gone := smoothstep(struck, back, time)
	_hold(_mix(_mix(_mix(LOW, BACK, drawn), OUT, share), LOW, gone))


func _hold(now: Array[Vector3]) -> void:
	var along := now[1].normalized()
	var front := (now[2] - along * now[2].dot(along)).normalized()
	var turn := Basis(along.cross(-front), along, -front)
	_model.transform = Transform3D(turn, now[0] - WeaponView.REST - turn * FIST_AT)
	right = _model.transform * HOLD.hand
	right_elbow = now[3] - WeaponView.REST


static func _mix(from: Array[Vector3], to: Array[Vector3], share: float) -> Array[Vector3]:
	return [from[0].lerp(to[0], share), from[1].normalized().slerp(to[1].normalized(), share),
			from[2].normalized().slerp(to[2].normalized(), share), from[3].lerp(to[3], share)]
