class_name RemoteBody
extends Node3D
## Placeholder body for other players: torso, head, name and health.
## Only reads the simulation and never changes it.

const FLASH_TIME: float = 0.15

var color: Color = Color.WHITE
var id: int = 0

var _flash: float = 0.0
var _height: float = 1.8
var _material: StandardMaterial3D = StandardMaterial3D.new()
var _torso: MeshInstance3D
var _head: Node3D
var _label: Label3D

@onready var _player: Player = get_parent()


func _ready() -> void:
	top_level = true
	_material.roughness = 0.8
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.27
	capsule.height = 1.42
	_torso = _part(capsule, _material, self)
	_head = Node3D.new()
	add_child(_head)
	var skull := SphereMesh.new()
	skull.radius = 0.15
	skull.height = 0.32
	_part(skull, _material, _head)
	# Shows where they look.
	var visor := BoxMesh.new()
	visor.size = Vector3(0.22, 0.07, 0.1)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.06, 0.07, 0.09)
	glass.roughness = 0.2
	_part(visor, glass, _head).position = Vector3(0, 0.02, -0.11)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.004
	_label.font_size = 56
	_label.outline_size = 14
	add_child(_label)
	await _player.ready
	_player.health.damaged.connect(func(_amount: float) -> void: _flash = FLASH_TIME)


func _process(delta: float) -> void:
	var alive := _player.health.is_alive()
	visible = alive
	(_player.get_node(^"PlayerView") as Node3D).visible = alive
	var share := Engine.get_physics_interpolation_fraction()
	global_position = _player.previous_position.lerp(_player.global_position, share)
	rotation.y = _player.input.yaw
	_height = lerpf(_height, _player.motor.data.body_height, 1.0 - exp(-14.0 * delta))
	var torso_height := _height - 0.38
	_torso.scale.y = torso_height / 1.42
	_torso.position = Vector3(0, torso_height * 0.5, 0.0)
	_head.position = Vector3(0, _height - 0.17, 0.03)
	_head.rotation.x = _player.input.pitch * 0.7
	_label.position = Vector3(0, _height + 0.25, 0)
	_label.text = "%s\n%d" % [Net.name_of(id), ceili(_player.health.current)]
	_flash = maxf(0.0, _flash - delta)
	_material.albedo_color = color.lerp(Color.WHITE, _flash / FLASH_TIME)


func _part(mesh: Mesh, material: Material, parent: Node3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	parent.add_child(part)
	return part
