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

## The first cut comes down from the upper right. The next one starts where it
## ended and sweeps back up to the right, which is where the first one starts.
## Angles in the cutting plane: 90 is up in the plane, 0 points ahead.
## lean tips the plane from upright to the right; turn turns it to the left.
const DOWN_CUT: Dictionary = {lean = 43.0, turn = 25.0, blade = [104.0, 2.0], arms = [55.0, -24.0],
	shoulders = Vector3(0.0, -0.32, -0.33)}
const BACK_CUT: Dictionary = {lean = 46.0, turn = 14.0, blade = [-52.0, 56.0], arms = [-8.0, 48.0],
	shoulders = Vector3(0.22, -0.30, -0.15)}
const ARM_LENGTH: float = 0.36

## Right and left elbow in camera space: at rest, and when a cut starts and ends.
const REST_ELBOWS: Array[Vector3] = [ArmView.RIGHT_ELBOW, ArmView.LEFT_ELBOW]
## Chosen so that no wrist has to bend past its limit.
const DOWN_ELBOWS: Array[Array] = [[Vector3(0.15, -0.46, -0.15), Vector3(-0.18, -0.40, -0.15)],
	[Vector3(0.12, -0.43, -0.15), Vector3(0.20, -0.45, -0.08)]]
const BACK_ELBOWS: Array[Array] = [[Vector3(0.15, -0.35, -0.04), Vector3(0.10, -0.67, -0.15)],
	[Vector3(0.10, -0.40, -0.15), Vector3(0.05, -0.58, -0.15)]]
const STAB_ELBOWS: Array[Array] = [[Vector3(0.46, -0.37, 0.06), Vector3(0.0, -0.40, 0.22)],
	[Vector3(0.36, -0.37, -0.17), Vector3(-0.09, -0.40, 0.01)]]

## A stab as [between the hands, where the blade points, its edge]: drawn back to
## the hip, then straight through the crosshair.
const STAB_BACK: Array[Vector3] = [Vector3(0.21, -0.34, -0.32), Vector3(0.0, -0.04, -2.0), Vector3(0.03, -1, 0)]
const STAB_OUT: Array[Vector3] = [Vector3(0.10, -0.33, -0.54), Vector3(0.0, -0.02, -2.4), Vector3(0.09, -1, 0)]
## Shares of the time after the strike: the blade stays in, then comes out.
const STAB_HOLD: float = 0.35

## A new cut this soon after the last one comes from the other side.
const CHAIN_TIME: float = 0.35
const TRAIL_SECONDS: float = 0.05
const TRAIL_STEPS: int = 20

## Which way the camera should lean, from -1 to 1.
var tilt: float = 0.0
## 1 while the left arm is needed for a cut, easing back to 0 after.
var left_arm_busy: float = 0.0
## Where the arms come from, right and left, in camera space.
var elbows: Array[Vector3] = REST_ELBOWS.duplicate()

var _side: float = 1.0  # 1 cuts down from the right, -1 back up from the left.
var _stabbing: bool = false
var _cutting: bool = false
## Runs while the cut comes from a dash and not from a swing, otherwise below 0.
var _dash_time: float = -1.0
var _start: Transform3D
var _start_elbows: Array[Vector3] = REST_ELBOWS.duplicate()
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
	_player.weapons.stabbed.connect(_on_stabbed)
	_player.weapons.dash_cut.connect(_on_dash_cut)
	_player.weapons.bullet_blocked.connect(_on_bullet_blocked)
	_player.weapons.block_broken.connect(func() -> void: _broken = BROKEN_TIME)
	_player.weapons.melee_hit.connect(
			func(hit: MeleeHit) -> void:
				if hit.dash:
					return  # Straight on.
				_pause_left = _view.tuning.stab_hit_pause if hit.stab else _view.tuning.slash_hit_pause)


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
	if _dash_time >= 0.0:
		_dash_time += delta
		if _dash_time > _player.weapons.sword.tuning.swing_time:
			_dash_time = -1.0
	if data.blocking or (data.swing_tick == 0 and _dash_time < 0.0) or not in_hand:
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
		# Flows on from a cut without a jerk.
		var speed := lerpf(9.0, 16.0, smoothstep(0.0, CHAIN_TIME, _idle_time))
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
		for i: int in 2:
			elbows[i] = elbows[i].lerp(REST_ELBOWS[i], 1.0 - exp(-speed * delta))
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
	_side = -_side if chained and not _stabbing else 1.0
	_begin(false)


func _on_stabbed() -> void:
	_begin(true)


## Already in the middle of it: the blade must cross them as they go by.
func _on_dash_cut() -> void:
	if _cutting and _dash_time < 0.0:
		return
	_on_swung()
	_dash_time = _player.weapons.sword.tuning.windup_time * 0.6


func _begin(stab: bool) -> void:
	_dash_time = -1.0
	_stabbing = stab
	_start = transform
	_start_elbows = elbows.duplicate()
	_cutting = true
	_lag = 0.0
	_pause_left = 0.0


func _follow_cut(data: WeaponData, delta: float) -> void:
	var real := (data.swing_tick - 1 + Engine.get_physics_interpolation_fraction()) * Ticks.DELTA
	if _dash_time >= 0.0:
		real = _dash_time
	# The pause waits until the blade is where the enemy would be.
	if _pause_left > 0.0 and real - _lag >= (_stab_contact() if _stabbing else _contact_time()):
		_lag += minf(delta, _pause_left)
		_pause_left -= delta
	else:
		_lag *= exp(-9.0 * delta)
	var time := maxf(0.0, real - _lag)
	if _stabbing:
		transform = stab_pose(time, _start)
		elbows = stab_elbows(time, _start_elbows)
		tilt = 0.0
		_trail_strength = 0.0
		return
	transform = cut_pose(time, _side, _start)
	elbows = cut_elbows(time, _side, _start_elbows)
	tilt = _side * _tilt_at(time)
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


func cut_elbows(time: float, side: float, start: Array[Vector3]) -> Array[Vector3]:
	var raise := smoothstep(0.0, _player.weapons.sword.tuning.windup_time * 0.85, time)
	return _between_elbows(DOWN_ELBOWS if side > 0.0 else BACK_ELBOWS, start, raise, cut_share(time), _return_share(time))


static func _between_elbows(cut: Array[Array], start: Array[Vector3], raise: float, share: float, back: float) -> Array[Vector3]:
	var now: Array[Vector3] = []
	for i: int in 2:
		var begun := start[i].lerp(cut[0][i], raise)
		now.append(begun.lerp(cut[1][i], share).lerp(REST_ELBOWS[i], back))
	return now


## 0 = still in the cut, 1 = back at rest. The next cut can start before it is
## back, and then picks the blade up where it is.
func _return_share(time: float) -> float:
	return smoothstep(_cut_end() + 0.08, _player.weapons.sword.tuning.swing_time + 0.22, time)


# --- The stab ---

func stab_pose(time: float, start: Transform3D) -> Transform3D:
	var pose := start.interpolate_with(_stab_at(STAB_BACK), _stab_drawn(time))
	pose = pose.interpolate_with(_stab_at(STAB_OUT), stab_share(time))
	return pose.interpolate_with(_pose(REST), _stab_return(time))


func stab_elbows(time: float, start: Array[Vector3]) -> Array[Vector3]:
	return _between_elbows(STAB_ELBOWS, start, _stab_drawn(time), stab_share(time), _stab_return(time))


func _stab_drawn(time: float) -> float:
	return smoothstep(0.0, _player.weapons.sword.tuning.stab_windup_time * 0.7, time)


## 0 = drawn back, 1 = all the way through. Starts at once and stops hard.
func stab_share(time: float) -> float:
	var tuning := _player.weapons.sword.tuning
	var share := clampf(inverse_lerp(tuning.stab_windup_time * 0.7, tuning.stab_windup_time + tuning.stab_active_time * 0.4, time), 0.0, 1.0)
	return 1.0 - pow(1.0 - share * share, 2.0)


func _stab_return(time: float) -> float:
	var tuning := _player.weapons.sword.tuning
	var struck := tuning.stab_windup_time + tuning.stab_active_time
	return smoothstep(lerpf(struck, tuning.stab_time, STAB_HOLD), tuning.stab_time, time)


func _stab_at(pose: Array[Vector3]) -> Transform3D:
	var blade := (pose[1] - pose[0]).normalized()
	return _held(pose[0], blade, (pose[2] - blade * pose[2].dot(blade)).normalized())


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


func _stab_contact() -> float:
	return _player.weapons.sword.tuning.stab_windup_time


func _on_arc(share: float, side: float) -> Transform3D:
	var cut := DOWN_CUT if side > 0.0 else BACK_CUT
	var turn := Basis(Vector3.UP, deg_to_rad(cut.turn))
	var lean := deg_to_rad(cut.lean)
	var ahead := turn * Vector3.FORWARD
	var up := turn * Vector3(sin(lean), cos(lean), 0.0)
	var angle := deg_to_rad(lerpf(cut.blade[0], cut.blade[1], share))
	var arms := deg_to_rad(lerpf(cut.arms[0], cut.arms[1], share))
	var way := signf(cut.blade[1] - cut.blade[0])
	return _held((cut.shoulders as Vector3) + (ahead * cos(arms) + up * sin(arms)) * ARM_LENGTH,
			ahead * cos(angle) + up * sin(angle), (up * cos(angle) - ahead * sin(angle)) * way)


## The sword with the hands here, and the blade and its edge pointing these ways.
func _held(hands: Vector3, blade: Vector3, edge: Vector3) -> Transform3D:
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
