class_name TargetDummy
extends CharacterBody3D
## A target with health, the same size as a standing player.

const ARMS: PackedScene = preload("res://models/arms.tscn")
const COLOR: Color = Color(0.72, 0.42, 0.32)

@export var tuning: DummyTuning
@export var strafes: bool = false

var _start: Vector3
var _previous_position: Vector3
var _direction: float = 1.0
var _heal_ticks: int = 0
var _respawn_ticks: int = 0
var _flash: float = 0.0
var _fallen: FallenBody
var _burning: BurnView = BurnView.new()

@onready var health: HealthComponent = $Health
@onready var _body: BodyModel = BodyModel.new()
@onready var _arms: Node3D = ARMS.instantiate() as Node3D
@onready var _right_arm: Skeleton3D = _arms.get_node(^"RightRig/Skeleton3D")
@onready var _left_arm: Skeleton3D = _arms.get_node(^"LeftRig/Skeleton3D")
@onready var _label: Label3D = $Label3D
@onready var _collider: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group(&"dummies")
	_start = global_position
	_previous_position = _start
	add_child(_body)
	_body.add_child(_arms)
	WorldLook.apply(_arms)
	_body.wear(_arms)
	BodyModel.rest_fingers(_right_arm)
	BodyModel.rest_fingers(_left_arm)
	_body.add_child(_burning)
	_burning.health = health
	health.reset(tuning.max_health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)


func _physics_process(_delta: float) -> void:
	simulate_tick()
	health.burn_tick()


func simulate_tick() -> void:
	_previous_position = global_position
	if not health.is_alive():
		_respawn_ticks -= 1
		if _respawn_ticks <= 0:
			_respawn()
		return
	if _heal_ticks > 0:
		_heal_ticks -= 1
		if _heal_ticks == 0:
			health.reset(tuning.max_health)
	if strafes:
		_strafe()


func set_tuning(new_tuning: DummyTuning) -> void:
	tuning = new_tuning
	if health.is_alive():
		health.reset(tuning.max_health)


func _process(delta: float) -> void:
	# Smooth the visuals between ticks. The body itself only moves in ticks.
	var shown := _previous_position.lerp(global_position, Engine.get_physics_interpolation_fraction())
	_body.global_position = shown
	_body.rotation.y = _facing()
	_burning.velocity = velocity
	_body.animate(delta, velocity * _body.global_basis, BodyModel.STAND_HEIGHT, true, false, _pitch())
	_pose_arms()
	_label.global_position = shown + Vector3.UP * 2.15
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	_body.paint(COLOR, _flash)
	_label.text = _status()


## Which way the body turns, and how far up it looks. Relative to this node.
func facing_yaw() -> float:
	return global_rotation.y + _facing()


func _facing() -> float:
	return 0.0


func _pitch() -> float:
	return 0.0


## Arms hang beside the body.
func _pose_arms() -> void:
	_body.hold(_right_arm, 1, _body.idle_hand(1), _body.elbow_way(1, 0.12))
	_body.hold(_left_arm, -1, _body.idle_hand(-1), _body.elbow_way(-1, 0.12))


## What falls with the body.
func _weapon() -> Node3D:
	return null


## Text shown above the head. Never the health: hits show their own numbers.
func _status() -> String:
	return ""


## Moves side to side along its own X axis, turning around at walls and players.
func _strafe() -> void:
	var axis := global_basis.x
	var offset := (global_position - _start).dot(axis)
	if absf(offset) >= tuning.strafe_distance and signf(offset) == _direction:
		_direction = -_direction
	velocity = velocity.move_toward(
			axis * _direction * tuning.strafe_speed, tuning.strafe_acceleration * Ticks.DELTA)
	if move_and_collide(velocity * Ticks.DELTA):
		_direction = -_direction
		velocity = Vector3.ZERO


func _on_damaged(_amount: float) -> void:
	_flash = 1.0
	_body.jolt()
	_heal_ticks = Ticks.from_seconds(tuning.heal_delay)


func _on_died() -> void:
	_respawn_ticks = Ticks.from_seconds(tuning.respawn_time)
	_heal_ticks = 0
	release(velocity)
	_collider.disabled = true


## The same three as RemoteBody, to try the final kill alone.
func hold(_at: Vector3) -> void:
	if is_instance_valid(_fallen) and _fallen.is_fresh():
		_fallen.free()
	_flash = 0.0
	_body.paint(COLOR, 0.0)
	show()


func release(way: Vector3) -> FallenBody:
	_fallen = FallenBody.drop(_body, way, COLOR, _weapon())
	hide()
	return _fallen


func let_go() -> void:
	pass


func _respawn() -> void:
	# Wait if a player is standing in the way.
	global_position = _start
	_previous_position = _start
	velocity = Vector3.ZERO
	if test_move(global_transform.translated(Vector3.UP * 0.05), Vector3.ZERO):
		return
	_collider.disabled = false
	health.reset(tuning.max_health)
	show()
