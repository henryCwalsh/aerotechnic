class_name PenView
extends Node3D
## The third weapon in the right hand: the pen or the butterfly knife, up to the
## mouth for a hit, the smoke after it, and twirling. Everything follows from
## the ticks in WeaponData, so other players look the same.
## Only reads the simulation and never changes it.

## Poses as [middle of the fist, where the mouthpiece points, the elbow], in
## camera space. The knuckles always face away from the elbow, so the wrist
## never breaks to the side.
const REST: Array[Vector3] = [Vector3(0.165, -0.185, -0.41), Vector3(-0.20, 0.97, -0.06), Vector3(0.30, -0.44, -0.04)]
## The way it points at the mouth, and the elbow then. Where the fist is follows from how long it is.
const AT_MOUTH: Array[Vector3] = [Vector3(-0.30, 0.25, 0.92), Vector3(0.40, -0.41, -0.32)]
const MOUTH: Vector3 = Vector3(0.005, -0.082, -0.085)
## Down beside the leg while climbing.
const CLIMB: Array[Vector3] = [Vector3(0.26, -0.52, -0.30), Vector3(-0.1, 0.4, -0.9), Vector3(0.34, -0.80, -0.05)]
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
## The knife turns around here over the open palm, and that far in front of it.
const SPIN_AT: Vector3 = Vector3(0.0, 0.050, 0.0)
const SPIN_OFF: Vector3 = Vector3(-0.050, 0.008, -0.026)
## A trick that is cut short goes back to the fist in this time.
const CUT_SHORT: float = 0.16

## The smoke leaves the mouth this long after breathing in.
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
## The same for each finger alone, in the order of HandFingers.Finger.
var lifted: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]
## Where the right hand goes and where its arm comes from. In the space of this
## node, so they stay with the pen wherever the body's movement takes it.
var hand: Transform3D
var elbow: Vector3

## How the hand holds each one, from its own middle of the fist.
var _pen_hand: Transform3D
var _knife_hand: Transform3D
var _was_tick: int = 0
var _was_flip: int = 0
var _motion: KnifeMotion = KnifeMotion.new()
## Where it was when the trick was cut short, and seconds since then.
var _before: KnifeMotion = KnifeMotion.new()
var _since_cut: float = CUT_SHORT
## Counts up from taking it out.
var _drawn: float = 10.0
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
	var grips := (_view.get_node(^"Camera3D/Arms") as ArmView).right_poses
	_pen_hand = grips[&"pen"].hand
	_knife_hand = grips[&"butterfly"].hand.translated(Vector3(0.0, KNIFE_UP, 0.0))
	_knife.position.y = KNIFE_UP
	for still: NodePath in [^"Handle", ^"Button", ^"Light"]:
		(_knife.get_node(still) as Node3D).position = Vector3(0.0, TOP, -PIVOT)


## Called by WeaponView every frame, before the arms.
func pose(in_hand: bool, delta: float) -> void:
	var data := _player.weapons.data
	if in_hand and not visible:
		_drawn = 0.0
		_since_cut = CUT_SHORT
		if _player.build.butterfly:
			$Open.play()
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
	var flip := (data.flip_tick - 1 + fraction) / tuning.flip_ticks(butterfly) if data.flip_tick > 0 else -1.0
	if data.flip_tick > 0 and (_was_flip == 0 or data.flip_tick < _was_flip):
		if butterfly:
			$Flip.play()  # Always as fast as the trick.
		else:
			_play($Toss)
	var cut := data.flip_tick == 0 and _was_flip > 0 and _was_flip < tuning.flip_ticks(butterfly) - 2
	if cut or data.flip_tick > 0 and _was_flip == 0 and _drawn < KnifeMotion.length(KnifeMotion.OPENING):
		_before = _motion.copy()
		_since_cut = 0.0
		$Open.stop()
	if cut:
		$Flip.stop()
	_was_flip = data.flip_tick
	_place(butterfly, flip, delta)
	# Breathing in, the hand is not quite still.
	if lit:
		_model.position += Vector3(sin(time * 23.0), cos(time * 19.0), 0.0) * 0.0006


func _place(butterfly: bool, flip: float, delta: float) -> void:
	var now := REST
	if butterfly:
		_swing(flip, delta)
		now = [_motion.fist, _motion.along, _motion.elbow]
	now = _between(now, CLIMB, _weapon.climb.away)
	var way := AT_MOUTH[0].normalized()
	now = _between(now, [MOUTH - way * (KNIFE_REACH if butterfly else PEN_REACH), way, AT_MOUTH[1]], raised)
	# A little outwards on the way, or it would go through the picture.
	now[0] += Vector3(0.05, -0.03, -0.03) * sin(raised * PI)
	_plain.rotation.y = lerpf(BUTTON_TURN, BUTTON_UP, raised)
	var apart := Transform3D.IDENTITY
	fingers = 0.0
	if not butterfly and flip >= 0.0:
		# Up in the air, once around, and caught.
		var air := clampf(inverse_lerp(0.18, 0.78, flip), 0.0, 1.0)
		var up := 4.0 * air * (1.0 - air)
		fingers = smoothstep(0.10, 0.22, flip) * (1.0 - smoothstep(0.72, 0.82, flip))
		var dip := -0.030 * sin(clampf(flip / 0.18, 0.0, 1.0) * PI) - 0.022 * sin(clampf((flip - 0.76) / 0.24, 0.0, 1.0) * PI)
		now[0].y += dip
		apart = Transform3D(Basis(Vector3.RIGHT, -TAU * air), Vector3(0.0, 0.20 * up, -0.05 * up))
	# Local places are measured from where WeaponView holds things.
	var place := _held(now)
	place.origin -= WeaponView.REST
	elbow = now[2] - WeaponView.REST
	hand = place * (_knife_hand if butterfly else _pen_hand)
	_model.transform = place * _in_hand() if butterfly else place
	if apart != Transform3D.IDENTITY:
		_model.transform = Transform3D(place.basis, Vector3.ZERO) * Transform3D(apart.basis, Vector3.ZERO)
		_model.position = place.origin + apart.origin


## The butterfly knife opens when it is taken out, and does its trick.
func _swing(flip: float, delta: float) -> void:
	_since_cut += delta
	if flip >= 0.0:
		_motion.follow(KnifeMotion.TRICK, flip)
	elif _drawn < KnifeMotion.length(KnifeMotion.OPENING):
		_motion.follow(KnifeMotion.OPENING, _drawn / KnifeMotion.length(KnifeMotion.OPENING))
	else:
		_motion.rest()
	if _since_cut < CUT_SHORT:
		_motion.come_from(_before, smoothstep(0.0, CUT_SHORT, _since_cut))
	lifted = _motion.fingers
	var hinge := Transform3D(Basis(Vector3.RIGHT, _motion.blade), Vector3(0.0, TOP, -PIVOT))
	for part: NodePath in [^"Blade", ^"Oil", ^"Glass"]:
		(_knife.get_node(part) as Node3D).transform = hinge
	(_knife.get_node(^"Swinging") as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, _motion.handle), hinge * Vector3(0.0, 0.0, 2.0 * PIVOT))


## Where the knife is in the fist. Closed, both handles are where they are when
## it is open, so the fist closes around it just the same.
func _in_hand() -> Transform3D:
	var closed := smoothstep(0.0, 1.0, -_motion.blade / PI)
	var turning := sin(clampf(-_motion.spin / TAU, 0.0, 1.0) * PI)
	var place := SPIN_AT + SPIN_OFF * sqrt(turning) + Vector3(0.0, 0.0, 2.0 * PIVOT) * closed
	return Transform3D(Basis(Vector3.RIGHT, _motion.spin), place) * Transform3D(Basis.IDENTITY, -SPIN_AT)


## The moments when something is heard, and when the smoke starts.
func _follow_hit(data: WeaponData, delta: float) -> void:
	var tuning := _player.weapons.pen.tuning
	var works := tuning.breathes_out_at()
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
	for sound: Node in [$Inhale, $Open, $Flip]:
		if sound.get(&"playing"):
			sound.call(&"stop")


static func _between(from: Array[Vector3], to: Array[Vector3], share: float) -> Array[Vector3]:
	return [from[0].lerp(to[0], share), from[1].normalized().lerp(to[1].normalized(), share), from[2].lerp(to[2], share)]


## The model with the fist here and the mouthpiece pointing there, turned so the
## forearm comes straight out of the back of the fist.
static func _held(now: Array[Vector3]) -> Transform3D:
	var along := now[1].normalized()
	var front := now[0] - now[2]
	front = (front - along * front.dot(along)).normalized()
	return Transform3D(Basis(along.cross(-front), along, -front), now[0])
