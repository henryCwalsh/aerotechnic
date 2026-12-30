class_name WeaponView
extends Node3D
## Placeholder weapon models, tracers, impacts and sounds.
## Only reacts to signals and never changes the simulation.

const REST: Vector3 = Vector3(0.24, -0.22, -0.45)
const TRACER_TIME: float = 0.06
const IMPACT_TIME: float = 0.4

var _kick: float = 0.0
var _lowered: float = 0.0

@onready var _player: Player = owner
@onready var _gun: Node3D = $Gun
@onready var _sword: Node3D = $Sword
@onready var _muzzle: Marker3D = $Gun/Muzzle


func _ready() -> void:
	# The player sets up its components after its children are ready.
	await _player.ready
	_player.weapons.fired.connect(_on_fired)
	_player.weapons.reload_started.connect($ReloadStart.play)
	_player.weapons.reload_finished.connect($ReloadEnd.play)
	_player.weapons.kit_swapped.connect(func(_kit: int) -> void: $Swap.play())


func _process(delta: float) -> void:
	if _player.weapons.data == null:
		return
	var data := _player.weapons.data
	_gun.visible = data.kit == WeaponHolder.Kit.GUN
	_sword.visible = data.kit == WeaponHolder.Kit.SWORD
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-18.0 * delta))
	var busy := data.reload_ticks > 0 or data.swap_ticks > 0
	_lowered = lerpf(_lowered, 1.0 if busy else 0.0, 1.0 - exp(-14.0 * delta))
	position = REST + Vector3(0.0, -0.14 * _lowered, 0.07 * _kick)
	rotation.x = deg_to_rad(3.0 * _kick - 28.0 * _lowered)


func _on_fired(shot: ShotResult) -> void:
	_kick = 1.0
	$Shot.pitch_scale = randf_range(0.96, 1.04)
	$Shot.play()
	if shot.damage > 0.0:
		($Kill if shot.killed else $Hit).play()
	_show_tracer(_muzzle.global_position, shot.to)
	if shot.hit_something:
		_show_impact(shot)


func _show_tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 1.0:
		return
	var box := BoxMesh.new()
	box.size = Vector3(0.015, 0.015, length)
	var tracer := _add_effect(box, Color(1.0, 0.93, 0.75), TRACER_TIME)
	var up := Vector3.RIGHT if absf((to - from).normalized().y) > 0.99 else Vector3.UP
	tracer.look_at_from_position((from + to) * 0.5, to, up)


func _show_impact(shot: ShotResult) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.1
	var color := Color(0.9, 0.3, 0.2) if shot.damage > 0.0 else Color(0.15, 0.15, 0.16)
	_add_effect(ball, color, IMPACT_TIME).global_position = shot.to


func _add_effect(mesh: Mesh, color: Color, seconds: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	var effect := MeshInstance3D.new()
	effect.mesh = mesh
	effect.material_override = material
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.top_level = true
	add_child(effect)
	get_tree().create_timer(seconds).timeout.connect(effect.queue_free)
	return effect
