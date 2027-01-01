class_name MagicView
extends HandsView
## The grimoire: the open book on the left palm, and the right hand that throws
## its fire. The flame at the fingers is as big as the spell is ready. Other
## players look the same, because everything starts with the cast itself.
## Only reads the simulation and never changes it.

## Poses of the right hand, see HandsView.hand_at().
const READY: Array[Vector3] = [Vector3(0.205, -0.235, -0.42), Vector3(-0.72, 0.66, -0.10), Vector3(-0.28, 0.62, -0.85), Vector3(0.32, -0.52, -0.02)]
const CAST: Array[Vector3] = [Vector3(0.155, -0.190, -0.58), Vector3(-0.12, -0.22, -1.0), Vector3(-0.18, 1.0, -0.35), Vector3(0.33, -0.44, -0.12)]
## The book in camera space, and how far it is tilted to the reader.
const BOOK_AT: Vector3 = Vector3(-0.175, -0.265, -0.42)
const BOOK_TURN: Vector3 = Vector3(36.0, 10.0, -4.0)
const BOOK_ELBOW: Vector3 = Vector3(-0.26, -0.58, -0.02)
## Where the flame stands, in the space of the hand.
const FLAME_AT: Vector3 = Vector3(-0.012, -0.062, -0.105)
const FINGERTIPS: Vector3 = Vector3(0.0, -0.02, -0.17)
const FLAME_SIZE: float = 0.80

const THRUST_TIME: float = 0.05
const HOLD_UNTIL: float = 0.17
const BACK_AT: float = 0.46
const OPEN_TIME: float = 0.38
const SHUT_TIME: float = 0.13
## Seconds between two pages while nothing happens.
const PAGES: Vector2 = Vector2(4.5, 8.5)
const DIM: float = 0.50

const LEFT: ArmPose = preload("res://models/arm_poses/book_left.tres")
const CUPPED: ArmPose = preload("res://models/arm_poses/fire_right.tres")
const THROWN: ArmPose = preload("res://models/arm_poses/cast_right.tres")

## Seconds since the last cast. Goes on while it is put away.
var _since: float = 100.0
var _open: float = 0.0
var _next_page: float = PAGES.x
## 0 to 1: sunk out of view, because the left hand has something else to do.
var _sunk: float = 0.0
var _thrust: float = 0.0
var _time: float = 0.0

@onready var book: GrimoireModel = $Model
@onready var flame: Flame = $Flame
@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _weapon: WeaponView = get_parent()


func _ready() -> void:
	left_hangs = false
	flame.strength = 0.0
	await _player.ready
	_player.weapons.bolt_cast.connect(_on_cast)
	_player.health.died.connect(func() -> void: _since = 100.0)


## The book was just put away and shuts. The next weapon waits that long.
func is_leaving(data: WeaponData) -> bool:
	return (visible and data.previous_kit == WeaponHolder.Kit.GRIMOIRE and data.kit != WeaponHolder.Kit.GRIMOIRE
			and data.swap_ticks > Ticks.from_seconds(_player.player_tuning.kit_swap_time) / 2)


## Called by WeaponView every frame, before the arms.
func pose(in_hand: bool, leaving: bool, delta: float) -> void:
	_since += delta
	if in_hand and not visible:
		_open = 0.0
		_play($Page, 0.9)
		_next_page = randf_range(PAGES.x, PAGES.y)
	visible = in_hand
	if not in_hand:
		flame.strength = 0.0
		return
	_time += delta
	var was_open := _open
	_open = move_toward(_open, 0.0 if leaving else 1.0, delta / (SHUT_TIME if leaving else OPEN_TIME))
	if leaving and was_open == 1.0:
		_play($Shut)
	book.open = smoothstep(0.0, 1.0, _open)
	_next_page -= delta
	if _next_page <= 0.0:
		_turn_page(0.5, 0.8)
	var away := _player.abilities.data.harpoon != AbilityData.Harpoon.STOWED
	_sunk = lerpf(_sunk, maxf(1.0 if away else 0.0, maxf(_weapon.smoke.hand, _weapon.climb.hand)), 1.0 - exp(-16.0 * delta))
	# Others would see it hang in the air meanwhile.
	book.visible = not (_view.is_remote and _sunk > 0.5)
	_place_book()
	_place_hand()
	_burn()


func close_fingers(right_fingers: HandFingers, left_fingers: HandFingers) -> void:
	left_fingers.start(LEFT, &"")
	right_fingers.start(CUPPED, &"")
	right_fingers.mix(THROWN, _thrust)


func _place_book() -> void:
	# It gives way to the cast, and breathes.
	var kick := _thrust * 0.018
	var at := BOOK_AT + Vector3(0.0, 0.0025 * sin(_time * 1.7) - kick * 0.6 - 0.42 * _sunk, kick)
	# Shut, its back lies in the palm and it leans on the fingers.
	var turn := Basis.from_euler((BOOK_TURN + Vector3(-5.0 * _thrust, 0.0, 0.0)) * (PI / 180.0))
	book.transform = Transform3D(turn, at - WeaponView.REST)
	left = book.transform * LEFT.hand
	left_elbow = BOOK_ELBOW - WeaponView.REST + Vector3(0.0, -0.2 * _sunk, 0.0)


func _place_hand() -> void:
	_thrust = smoothstep(-0.03, THRUST_TIME, _since) * (1.0 - smoothstep(HOLD_UNTIL, BACK_AT, _since))
	_between(READY, CAST, _thrust)
	right.origin += Vector3(0.002 * sin(_time * 1.3), 0.003 * sin(_time * 1.9 + 1.0), 0.0) * (1.0 - _thrust)
	# A last push, then it springs back a little too far.
	var push := clampf(_since / HOLD_UNTIL, 0.0, 1.0)
	right.origin += Vector3(0.0, 0.0, -0.022 * sin(push * PI)) + Vector3(0.006, -0.016, 0.018) * sin(clampf(inverse_lerp(HOLD_UNTIL, BACK_AT * 1.5, _since), 0.0, 1.0) * PI)
	tight = _thrust


func _burn() -> void:
	var full := _player.weapons.grimoire.tuning.cooldown
	var ready_share := smoothstep(0.28, 1.0, _since / full)
	flame.strength = ready_share * _open
	flame.transform = Transform3D(Basis.from_scale(Vector3.ONE * FLAME_SIZE), right * FLAME_AT)
	flame.wind = (_player.motor.data.velocity * -0.05).limit_length(0.5)
	# The runes blaze with the cast and then fill up again with the flame.
	var blaze := 1.0 - smoothstep(0.0, 0.5, _since)
	book.glow = clampf(maxf(blaze, DIM * ready_share + 0.05 * sin(_time * 2.3)), 0.0, 1.0) * _open


func _turn_page(seconds: float, volume: float) -> void:
	book.turn_page(seconds)
	_play($Page, 1.0 + 0.15 * volume)
	_next_page = randf_range(PAGES.x, PAGES.y)


func _on_cast(shot: ShotResult) -> void:
	_since = 0.0
	_play($Cast)
	if not visible:
		return
	_turn_page(0.32, 1.0)
	# The hand is there from the next frame on, and the fire leaves it now.
	FireEffects.bolt(self, global_transform * (hand_at(CAST) * FINGERTIPS), shot.to, shot.hit_something)
	if shot.hit_something:
		WorldSounds.at(Sounds.of(&"fire_land"), shot.to, -5.0, 6.0, randf_range(0.95, 1.05))
