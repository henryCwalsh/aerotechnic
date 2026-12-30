class_name SwordView
extends Node3D
## Moves the katana: rest, block, cuts and putting it away.
## Only reads the simulation and never changes it.
##
## A cut swings the blade around a circle in one flat, slanted plane, with the
## cutting edge always facing the way it travels. All of it is a pure function
## of time, so later the hands can follow the same motion.

## Poses as [position, rotation in degrees].
const REST: Array[Vector3] = [Vector3(-0.01, 0.055, -0.03), Vector3(-35, 0, 12)]
const BLOCK: Array[Vector3] = [Vector3(0.12, 0.02, -0.12), Vector3(-10, 0, 72)]
## The right forearm turned up for the injector, with the blade out of its way.
const INJECT: Array[Vector3] = [Vector3(-0.31, 0.04, -0.04), Vector3(-30, 40, 40)]
## Down beside the leg while climbing.
const CLIMB: Array[Vector3] = [Vector3(0.10, -0.32, 0.06), Vector3(-80, 0, 35)]
const AWAY: Array[Vector3] = [Vector3(0.1, -0.75, 0.1), Vector3(-60, 0, 25)]

## Where a broken block throws the blade: up and out to the side.
const BROKEN: Array[Vector3] = [Vector3(0.05, -0.01, 0.05), Vector3(-2, -12, -30)]
const BROKEN_TIME: float = 0.34

## On the model: between the two hands, and the blade from guard to tip.
const GRIP: Vector3 = Vector3(0, -0.12, 0)
const BLADE_BASE: Vector3 = Vector3(0, 0.22, 0.006)
const BLADE_TIP: Vector3 = Vector3(0, 0.71, 0.049)

## Blade angle in the cutting plane. 90 is straight up, 0 points ahead.
const RAISED_ANGLE: float = 122.0
const LOW_ANGLE: float = -21.0
## The arms swing through less than the blade does.
const ARMS_RAISED: float = 66.0
const ARMS_LOW: float = -25.0
const ARM_LENGTH: float = 0.36
## How far the plane leans from upright, to the side the cut starts on.
const PLANE_LEAN: float = 30.0
## Turns the plane towards the side the cut ends on, so the blade sweeps across
## the view instead of pointing straight away from you.
const PLANE_TURN: float = 36.0
## Around where the arms swing, in camera space, for a cut from the right.
const SHOULDERS: Vector3 = Vector3(0.16, -0.2, -0.24)

## A new cut this soon after the last one comes from the other side.
const CHAIN_TIME: float = 0.35
const TRAIL_SECONDS: float = 0.05
const TRAIL_STEPS: int = 20

## Which way the camera should lean, from -1 to 1.
var tilt: float = 0.0
## 1 while the left arm is needed for a cut, easing back to 0 after.
var left_arm_busy: float = 0.0
## 1 at the bottom of a cut, where the elbows are up beside the body.
var elbows_up: float = 0.0

var _side: float = 1.0  # 1 cuts from the upper right, -1 from the upper left.
var _cutting: bool = false
var _start: Transform3D
var _idle_time: float = 10.0
## How far the drawn cut is behind the real one because of the hit pause.
var _lag: float = 0.0
var _pause_left: float = 0.0
## Time left of being knocked aside.
var _broken: float = 0.0
var _jolt_side: float = 1.0
var _trail_strength: float = 0.0
var _trail_time: float = 0.0
var _trail_mesh: ImmediateMesh = ImmediateMesh.new()

@onready var _player: Player = owner
@onready var _model: Node3D = $Model
@onready var _trail: MeshInstance3D = $"../SwordTrail"
@onready var _inject: InjectMotion = (get_parent() as WeaponView).inject
@onready var _climb: ClimbMotion = (get_parent() as WeaponView).climb
@onready var _view: PlayerView = _player.get_node(^"PlayerView")


func _ready() -> void:
	transform = _pose(REST)
	_trail.mesh = _trail_mesh
	await _player.ready
	_player.weapons.swung.connect(_on_swung)
	_player.weapons.bullet_blocked.connect(_on_bullet_blocked)
	_player.weapons.block_broken.connect(func() -> void: _broken = BROKEN_TIME)
	_player.weapons.melee_hit.connect(
			func(_hit: MeleeHit) -> void: _pause_left = _view.tuning.slash_hit_pause)


func _process(delta: float) -> void:
	if _player.weapons.data == null:
		return
	var data := _player.weapons.data
	var in_hand := data.kit == WeaponHolder.Kit.SWORD
	# Leaving the sword: drop it out of view during the first half of the swap.
	var leaving := not in_hand and _is_leaving(data)
	if in_hand and not visible:
		transform = _pose(AWAY)
	visible = in_hand or leaving
	if data.blocking or data.swing_tick == 0 or not in_hand:
		_cutting = false
	_broken = 0.0 if _cutting or data.blocking or not in_hand else maxf(0.0, _broken - delta)
	if _cutting:
		_idle_time = 0.0
		_follow_cut(data, delta)
	else:
		_idle_time += delta
		_pause_left = 0.0
		_lag = 0.0
		var goal := REST
		var speed := 16.0
		if data.blocking:
			goal = BLOCK
			speed = 30.0
		elif leaving:
			goal = AWAY
			speed = 14.0
		elif _climb.stowed:
			goal = CLIMB
			speed = 22.0
		elif _inject.offered > 0.5:
			goal = INJECT
			speed = 24.0
		elif _broken > 0.0:
			goal = BROKEN
			speed = 24.0
		transform = transform.interpolate_with(_pose(goal), 1.0 - exp(-speed * delta))
		_trail_strength = move_toward(_trail_strength, 0.0, delta * (60.0 if leaving else 20.0))
		tilt = lerpf(tilt, 0.0, 1.0 - exp(-12.0 * delta))
		elbows_up = lerpf(elbows_up, 0.0, 1.0 - exp(-speed * delta))
	left_arm_busy = lerpf(left_arm_busy, 1.0 if _cutting else 0.0, 1.0 - exp(-(20.0 if _cutting else 9.0) * delta))
	_draw_trail()


## True while the last weapon is still on its way down.
func _is_leaving(data: WeaponData) -> bool:
	var half := Ticks.from_seconds(_player.player_tuning.kit_swap_time) / 2
	return data.previous_kit == WeaponHolder.Kit.SWORD and data.swap_ticks > half


## A bullet knocks the blade back a little, to the other side every time. It
## springs back into the block by itself.
func _on_bullet_blocked() -> void:
	if _cutting:
		return
	_jolt_side = -_jolt_side
	transform.origin += Vector3(0.012 * _jolt_side, -0.012, 0.045)
	transform.basis = Basis.from_euler(Vector3(0.10, 0.07 * _jolt_side, 0.13 * _jolt_side)) * transform.basis


func _on_swung() -> void:
	var chained := _idle_time < CHAIN_TIME
	_side = -_side if chained else 1.0
	_start = transform
	_cutting = true
	_lag = 0.0
	_pause_left = 0.0


func _follow_cut(data: WeaponData, delta: float) -> void:
	var real := (data.swing_tick - 1 + Engine.get_physics_interpolation_fraction()) * Ticks.DELTA
	# The pause waits until the blade is where the enemy would be.
	if _pause_left > 0.0 and real - _lag >= _contact_time():
		_lag += minf(delta, _pause_left)
		_pause_left -= delta
	else:
		_lag *= exp(-9.0 * delta)
	var time := maxf(0.0, real - _lag)
	transform = cut_pose(time, _side, _start)
	tilt = _side * _tilt_at(time)
	elbows_up = elbows_share(time)
	_trail_time = time
	_trail_strength = 1.0


# --- The cut ---

## The sword at any moment of a swing. start is where it was when it began.
func cut_pose(time: float, side: float, start: Transform3D) -> Transform3D:
	var tuning := _player.weapons.sword.tuning
	var raise := smoothstep(0.0, tuning.windup_time * 0.85, time)
	var back := _return_share(time)
	var pose := _on_arc(cut_share(time), side)
	if raise < 1.0:
		pose = start.interpolate_with(pose, raise)
	if back > 0.0:
		pose = pose.interpolate_with(_pose(REST), back)
	return pose


func elbows_share(time: float) -> float:
	return cut_share(time) * (1.0 - _return_share(time))


## 0 = still in the cut, 1 = back at rest.
func _return_share(time: float) -> float:
	return smoothstep(_cut_end() + 0.05, _player.weapons.sword.tuning.swing_time, time)


## 0 = raised, 1 = all the way down. Fast through the middle, then settling.
func cut_share(time: float) -> float:
	var windup := _player.weapons.sword.tuning.windup_time
	var share := clampf(inverse_lerp(windup * 0.7, _cut_end(), time), 0.0, 1.0)
	return 1.0 - pow(1.0 - share * share * (3.0 - 2.0 * share), 1.35)


## World directions of the blade and its cutting edge, for a sword pose.
func blade_direction(pose: Transform3D) -> Vector3:
	return pose.basis * _model.basis * Vector3.UP


func edge_direction(pose: Transform3D) -> Vector3:
	return pose.basis * _model.basis * Vector3.FORWARD


func blade_point(pose: Transform3D, point: Vector3) -> Vector3:
	return pose * _model.transform * point


func _cut_end() -> float:
	var tuning := _player.weapons.sword.tuning
	return tuning.windup_time + tuning.active_time * 1.35


func _contact_time() -> float:
	var tuning := _player.weapons.sword.tuning
	return tuning.windup_time + tuning.active_time * 0.5


func _on_arc(share: float, side: float) -> Transform3D:
	var turn := Basis(Vector3.UP, deg_to_rad(PLANE_TURN) * side)
	var lean := deg_to_rad(PLANE_LEAN) * side
	var ahead := turn * Vector3.FORWARD
	var up := turn * Vector3(sin(lean), cos(lean), 0.0)
	var angle := deg_to_rad(lerpf(RAISED_ANGLE, LOW_ANGLE, share))
	var arms := deg_to_rad(lerpf(ARMS_RAISED, ARMS_LOW, share))
	var blade := ahead * cos(angle) + up * sin(angle)
	var edge := ahead * sin(angle) - up * cos(angle)
	var hands := SHOULDERS * Vector3(side, 1, 1) + (ahead * cos(arms) + up * sin(arms)) * ARM_LENGTH
	var turned := Basis(blade.cross(-edge), blade, -edge) * _model.basis.inverse()
	return Transform3D(turned, hands - WeaponView.REST - turned * (_model.transform * GRIP))


func _tilt_at(time: float) -> float:
	var windup := _player.weapons.sword.tuning.windup_time
	return smoothstep(windup * 0.8, windup * 1.7, time) * (1.0 - smoothstep(_cut_end(), _cut_end() + 0.2, time))


static func _pose(pose: Array[Vector3]) -> Transform3D:
	var turn := pose[1] * (PI / 180.0)
	return Transform3D(Basis.from_euler(turn), pose[0])


# --- The trail ---

## A thin sheet where the blade was during the last moments of the cut.
func _draw_trail() -> void:
	_trail_mesh.clear_surfaces()
	var newest := minf(_trail_time, _cut_end())
	var oldest := maxf(_trail_time - TRAIL_SECONDS, _player.weapons.sword.tuning.windup_time * 0.85)
	var alpha := _view.tuning.slash_trail_opacity * _trail_strength
	_trail.visible = visible and alpha > 0.01 and oldest < newest
	if not _trail.visible:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in TRAIL_STEPS + 1:
		var share := float(i) / TRAIL_STEPS
		var pose := cut_pose(lerpf(oldest, newest, share), _side, _start)
		_trail_mesh.surface_set_color(Color(1, 1, 1, 0.0))
		_trail_mesh.surface_add_vertex(blade_point(pose, BLADE_BASE.lerp(BLADE_TIP, 0.3)))
		_trail_mesh.surface_set_color(Color(1, 1, 1, alpha * share * share))
		_trail_mesh.surface_add_vertex(blade_point(pose, BLADE_TIP))
	_trail_mesh.surface_end()
