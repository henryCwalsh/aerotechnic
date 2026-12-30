class_name TargetDummy
extends CharacterBody3D
## A target with health, the same size as a standing player.

@export var tuning: DummyTuning
@export var strafes: bool = false

var _start: Vector3
var _previous_position: Vector3
var _direction: float = 1.0
var _heal_ticks: int = 0
var _respawn_ticks: int = 0
var _flash: float = 0.0
var _material: StandardMaterial3D

@onready var health: HealthComponent = $Health
@onready var _body: MeshInstance3D = $Body
@onready var _label: Label3D = $Label3D
@onready var _collider: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group(&"dummies")
	_start = global_position
	_previous_position = _start
	_material = StandardMaterial3D.new()
	_body.material_override = _material
	health.reset(tuning.max_health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)


func _physics_process(_delta: float) -> void:
	simulate_tick()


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
	_body.global_position = shown + Vector3.UP * 0.9
	_label.global_position = shown + Vector3.UP * 2.15
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	_material.albedo_color = Color(0.72, 0.42, 0.32).lerp(Color.WHITE, _flash)
	_label.text = _status()


## Text shown above the head.
func _status() -> String:
	return "%d" % ceili(health.current)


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
	_heal_ticks = Ticks.from_seconds(tuning.heal_delay)


func _on_died() -> void:
	_respawn_ticks = Ticks.from_seconds(tuning.respawn_time)
	_heal_ticks = 0
	hide()
	_collider.disabled = true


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
