class_name PenView
extends Node3D
## The third weapon in the right hand: the pen or the butterfly knife, up to the
## mouth for a hit, the smoke after it, and twirling. Everything follows from
## the ticks in WeaponData, so other players look the same.
## Only reads the simulation and never changes it.

## Poses as [middle of the fist, where the mouthpiece points, where the knuckles
## point], in camera space.
const REST: Array[Vector3] = [Vector3(0.175, -0.175, -0.40), Vector3(-0.42, 0.80, -0.42), Vector3(0.55, 0.0, -0.80)]
const KNIFE_REST: Array[Vector3] = [Vector3(0.175, -0.185, -0.40), Vector3(-0.30, 0.86, -0.42), Vector3(0.80, 0.0, -0.60)]
## Held up to the eyes with its flat side for a twirl.
const KNIFE_SHOW: Array[Vector3] = [Vector3(0.125, -0.135, -0.40), Vector3(-0.16, 0.98, -0.12), Vector3(0.96, 0.0, -0.28)]
## The way it points at the mouth. Where the fist is then follows from how long it is.
const AT_MOUTH: Array[Vector3] = [Vector3(-0.44, 0.12, 0.88), Vector3(-0.30, 0.90, -0.10)]
const MOUTH: Vector3 = Vector3(0.005, -0.082, -0.085)
## Down beside the leg while climbing.
const CLIMB: Array[Vector3] = [Vector3(0.26, -0.52, -0.30), Vector3(-0.1, 0.4, -0.9), Vector3(0.5, -0.6, -0.4)]
const REST_ELBOW: Vector3 = ArmView.RIGHT_ELBOW
const MOUTH_ELBOW: Vector3 = Vector3(0.36, -0.44, -0.20)
## From the middle of the fist to the mouthpiece.
const PEN_REACH: float = 0.198
const KNIFE_REACH: float = 0.196
## The fist holds the knife this far below its middle, so the hinge is free.
const KNIFE_UP: float = 0.027
## As in art/pen.py.
const PIVOT: float = 0.0083
const TOP: float = 0.048
## Turns the button of the pen towards the player.
const BUTTON_TURN: float = deg_to_rad(-125.0)
## At the mouth it is on top.
const BUTTON_UP: float = deg_to_rad(-235.0)
## The pen is thinner than the grip was made for, so it lies further back in the palm.
const PEN_BACK: float = 0.012
const DRAW_TIME: float = 0.42

## The smoke leaves the mouth this long after the health came.
const EXHALE_AFTER: float = 0.22
const EXHALE_TIME: float = 0.85
const PUFF_EVERY: float = 0.028
const PUFF_LIFE: float = 1.9
const PUFF_SPEED: float = 2.7
const PUFF_DRAG: float = 1.9
const MOST_PUFFS: int = 64

## 0 to 1: at the mouth.
var raised: float = 0.0
## 0 to 1: the fingers have let go.
var fingers: float = 0.0
## Where the right arm comes from, in camera space.
var elbow: Vector3 = REST_ELBOW
## Where the right hand goes, in the world.
var hand_place: Transform3D

## The grip fits the katana's handle, this far below its guard.
var _hand: Transform3D
var _was_tick: int = 0
var _was_flip: int = 0
## Counts up from taking it out.
var _drawn: float = DRAW_TIME
## Seconds since the health came. Goes on when it is put away.
var _since_hit: float = 100.0
var _next_puff: float = 0.0
var _puffs: Array[Puff] = []

static var _puff_mesh: Mesh = BulletEffects.shape(QuadMesh.new(), preload("res://weapons/effects/smoke.gdshader"))

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _camera: Camera3D = _view.get_node(^"Camera3D")
@onready var _weapon: WeaponView = get_parent()
@onready var _model: Node3D = $Model
@onready var _plain: Node3D = $Model/Plain
@onready var _knife: Node3D = $Model/Butterfly


class Puff:
	extends RefCounted
	var node: MeshInstance3D
	var at: Vector3
	var speed: Vector3
	var age: float = 0.0
	var size: float


func _ready() -> void:
	_hand = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.085, -0.0044)) * (_view.get_node(^"Camera3D/Arms") as ArmView).right_poses[&"katana"].hand
	_plain.position.z = PEN_BACK
	_knife.position.y = KNIFE_UP
	for still: NodePath in [^"Handle", ^"Button", ^"Light"]:
		(_knife.get_node(still) as Node3D).position = Vector3(0.0, TOP, -PIVOT)


## Called by WeaponView every frame, before the arms.
func pose(in_hand: bool, delta: float) -> void:
	var data := _player.weapons.data
	if in_hand and not visible:
		_drawn = 0.0
		if _player.build.butterfly:
			_play($Open)
	visible = in_hand
	_follow_hit(data, delta)
	_blow(delta)
	if not in_hand:
		_was_flip = 0
		_stop_sounds()
		return
	_drawn += delta
	var tuning := _player.weapons.pen.tuning
	var fraction := Engine.get_physics_interpolation_fraction()
	var time := (data.pen_tick - 1 + fraction) * Ticks.DELTA if data.pen_tick > 0 else -1.0
	var full := tuning.raise_time + tuning.inhale_time
	raised = 0.0
	if time >= 0.0:
		raised = smoothstep(0.0, tuning.raise_time, time) * (1.0 - smoothstep(full + 0.03, full + tuning.lower_time, time))
	var butterfly := _player.build.butterfly
	_plain.visible = not butterfly
	_knife.visible = butterfly
	var lit := time > tuning.raise_time * 0.75 and time < full
	for one: Node3D in [_plain, _knife]:
		(one.get_node(^"Light") as Node3D).visible = lit
	var flip := (data.flip_tick - 1 + fraction) / Ticks.from_seconds(tuning.flip_time) if data.flip_tick > 0 else -1.0
	if data.flip_tick > 0 and (_was_flip == 0 or data.flip_tick < _was_flip):
		_play($Flip if butterfly else $Toss)
	_was_flip = data.flip_tick
	_place(butterfly, flip)
	# Breathing in, the hand is not quite still.
	if lit:
		_model.position += Vector3(sin(time * 23.0), cos(time * 19.0), 0.0) * 0.0006


func _place(butterfly: bool, flip: float) -> void:
	var rest := KNIFE_REST if butterfly else REST
	var place := _held(rest)
	place = place.interpolate_with(_held(CLIMB), _weapon.climb.away)
	var way := AT_MOUTH[0].normalized()
	var mouth := _held([MOUTH - way * (KNIFE_REACH if butterfly else PEN_REACH), way, AT_MOUTH[1]])
	# A little outwards on the way, or it would go through the picture.
	place = place.interpolate_with(mouth, raised).translated(Vector3(0.05, -0.03, -0.03) * sin(raised * PI))
	elbow = REST_ELBOW.lerp(MOUTH_ELBOW, raised)
	_plain.rotation.y = lerpf(BUTTON_TURN, BUTTON_UP, raised)
	fingers = 0.0
	var apart := Transform3D.IDENTITY
	if butterfly:
		place = _swing(place, flip)
	elif flip >= 0.0:
		# Up in the air, once around, and caught.
		var air := clampf(inverse_lerp(0.18, 0.78, flip), 0.0, 1.0)
		var up := 4.0 * air * (1.0 - air)
		fingers = smoothstep(0.10, 0.22, flip) * (1.0 - smoothstep(0.72, 0.82, flip))
		var dip := -0.030 * sin(clampf(flip / 0.18, 0.0, 1.0) * PI) - 0.022 * sin(clampf((flip - 0.76) / 0.24, 0.0, 1.0) * PI)
		place = place.translated(Vector3(0.0, dip, 0.0))
		apart = Transform3D(Basis(Vector3.RIGHT, -TAU * air), Vector3(0.0, 0.20 * up, -0.05 * up))
	# Local places are measured from where WeaponView holds things.
	place.origin -= WeaponView.REST
	_model.transform = place
	hand_place = _model.global_transform * _hand
	if apart != Transform3D.IDENTITY:
		_model.transform = Transform3D(place.basis, Vector3.ZERO) * Transform3D(apart.basis, Vector3.ZERO)
		_model.position = place.origin + apart.origin


## The butterfly knife opens when it is taken out, and closes and opens again
## for a twirl. Returns where the hand goes, which rolls along.
func _swing(place: Transform3D, flip: float) -> Transform3D:
	var closed := 0.0
	var moving := 0.0
	if flip >= 0.0:
		closed = smoothstep(0.02, 0.44, flip) * (1.0 - smoothstep(0.50, 0.94, flip))
		moving = sin(flip * PI)
	elif _drawn < DRAW_TIME:
		closed = 1.0 - smoothstep(0.12, 1.0, _drawn / DRAW_TIME)
		moving = 1.0 - smoothstep(0.6, 1.0, _drawn / DRAW_TIME)
	# The free handle goes first and all the way around, the blade follows.
	var blade := -PI * smoothstep(0.40, 1.0, closed)
	var handle := -TAU * smoothstep(0.0, 1.0, closed)
	fingers = 0.75 * smoothstep(0.0, 0.10, closed) * (1.0 - smoothstep(0.35, 0.6, closed))
	var hinge := Transform3D(Basis(Vector3.RIGHT, blade), Vector3(0.0, TOP, -PIVOT))
	for part: NodePath in [^"Blade", ^"Oil", ^"Glass"]:
		(_knife.get_node(part) as Node3D).transform = hinge
	(_knife.get_node(^"Swinging") as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, handle), hinge * Vector3(0.0, 0.0, 2.0 * PIVOT))
	place = place.interpolate_with(_held(KNIFE_SHOW), smoothstep(0.0, 0.45, moving))
	var roll := Basis(Vector3.BACK, 0.30 * moving * (1.0 - 2.0 * closed))
	return Transform3D(roll * place.basis, place.origin)


## The moments when something is heard, and when the smoke starts.
func _follow_hit(data: WeaponData, delta: float) -> void:
	var tuning := _player.weapons.pen.tuning
	var works := tuning.works_at()
	_since_hit += delta
	if data.pen_tick > 0:
		var lights := Ticks.from_seconds(tuning.raise_time * 0.75)
		if data.pen_tick >= lights and data.pen_tick < works and (_was_tick < lights or _was_tick > data.pen_tick):
			$Inhale.play()
		if data.pen_tick >= works and _was_tick > 0 and _was_tick < works:
			_since_hit = 0.0
			_next_puff = EXHALE_AFTER
			$Inhale.stop()
	_was_tick = data.pen_tick


# --- Smoke ---

func _blow(delta: float) -> void:
	if not _player.health.is_alive():
		_since_hit = 100.0
	if _since_hit >= EXHALE_AFTER and _since_hit - delta < EXHALE_AFTER:
		$Exhale.play()
	while _next_puff <= _since_hit and _next_puff < EXHALE_AFTER + EXHALE_TIME:
		if _since_hit < 5.0:
			_puff((_next_puff - EXHALE_AFTER) / EXHALE_TIME)
		_next_puff += PUFF_EVERY
	for puff: Puff in _puffs:
		puff.age += delta
		puff.speed *= exp(-PUFF_DRAG * delta)
		puff.speed.y += 0.22 * delta
		puff.at += puff.speed * delta
		var share := puff.age / PUFF_LIFE
		if share >= 1.0:
			puff.node.queue_free()
			continue
		puff.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * puff.size * (0.12 + 1.0 * sqrt(share))), puff.at)
		puff.node.set_instance_shader_parameter(&"age", share)
	_puffs = _puffs.filter(func(puff: Puff) -> bool: return puff.age < PUFF_LIFE)


## share goes from 0 to 1 over the breath. It starts strong and thins out.
func _puff(share: float) -> void:
	if _puffs.size() >= MOST_PUFFS:
		return
	var look := _camera.global_basis.orthonormalized()
	var puff := Puff.new()
	puff.node = MeshInstance3D.new()
	puff.node.mesh = _puff_mesh
	puff.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.node.top_level = true
	add_child(puff.node)
	puff.at = _camera.global_position + look * Vector3(0.0, -0.10, -0.16)
	var spread := Vector3(randfn(0.0, 0.10), randfn(0.0, 0.07), 0.0)
	var way := look * (Vector3(0.0, -0.10, -1.0) + spread)
	puff.speed = way * PUFF_SPEED * lerpf(1.0, 0.45, share) * randf_range(0.8, 1.15) + _player.motor.data.velocity * 0.85
	puff.size = randf_range(0.42, 0.72)
	puff.node.set_instance_shader_parameter(&"seed", randf() * 40.0)
	# Your own smoke must not hide who you are fighting.
	puff.node.set_instance_shader_parameter(&"strength", lerpf(1.0, 0.5, share) * (0.6 if _view.is_remote else 0.34))
	puff.node.set_instance_shader_parameter(&"age", 0.0)
	puff.node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.05), puff.at)
	_puffs.append(puff)


# --- Helpers ---

func _play(sound: Node) -> void:
	sound.set(&"pitch_scale", randf_range(0.96, 1.04))
	sound.call(&"play")


func _stop_sounds() -> void:
	if $Inhale.playing:
		$Inhale.stop()


## The model with the fist here, and the mouthpiece and the knuckles pointing these ways.
static func _held(pose_now: Array[Vector3]) -> Transform3D:
	var along := pose_now[1].normalized()
	var front := (pose_now[2] - along * pose_now[2].dot(along)).normalized()
	return Transform3D(Basis(along.cross(-front), along, -front), pose_now[0])
