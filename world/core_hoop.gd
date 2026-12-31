@tool
class_name CoreHoop
extends StaticBody3D
## A goal of Core Run: an upright ring in the air. The origin is its middle, and
## you go through it along its own Z.

const COLORS: Array[Color] = [Color(1.0, 0.16, 0.10), Color(0.10, 0.38, 1.0)]
## How far the glow reaches out of the ring.
const GLOW: float = 1.1
const CLAMPS: int = 8
## Seconds until a flash is down to a third.
const FLASH_TIME: float = 0.75

## Every hoop shares these. The colours are set per mesh.
static var _rim_material: ShaderMaterial = _material(preload("res://models/core_rim.gdshader"))
static var _film_material: ShaderMaterial = _material(preload("res://models/core_film.gdshader"))
static var _clamp_material: StandardMaterial3D = _plain()

## The side that defends it. 1 is red, 2 is blue.
@export var team: int = 1:
	set(value):
		team = value
		_rebuild()
## Of the opening, without the rim.
@export var radius: float = 2.6:
	set(value):
		radius = maxf(value, 0.5)
		_rebuild()
@export var rim: float = 0.22:
	set(value):
		rim = maxf(value, 0.05)
		_rebuild()

var _mesh: MeshInstance3D
var _clamps: MeshInstance3D
var _film: MeshInstance3D
var _collider: CollisionShape3D
var _flash: float = 0.0


func _enter_tree() -> void:
	add_to_group(&"core_hoops")


func _ready() -> void:
	_mesh = _add_mesh(_rim_material)
	_clamps = _add_mesh(_clamp_material)
	_film = _add_mesh(_film_material)
	_film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_collider = CollisionShape3D.new()
	add_child(_collider)
	set_process(false)
	_rebuild()


## Only runs while it flashes.
func _process(delta: float) -> void:
	_flash *= exp(-delta / FLASH_TIME)
	if _flash < 0.01:
		_flash = 0.0
		set_process(false)
	_show_flash()


## Lights up in this colour and fades out again. 1 is a goal, 2 a big one.
func flash(color: Color, strength: float) -> void:
	if _mesh == null:
		return
	_flash = maxf(_flash, strength)
	for part: MeshInstance3D in [_mesh, _film]:
		part.set_instance_shader_parameter(&"flash_color", color)
	_show_flash()
	set_process(true)


## True if going straight between two points in the world leads through the ring.
## spare makes the opening wider, for bodies that only have to fit through.
func is_passed(from: Vector3, to: Vector3, spare: float = 0.0) -> bool:
	var a := global_transform.affine_inverse() * from
	var b := global_transform.affine_inverse() * to
	if (a.z > 0.0) == (b.z > 0.0):
		return false
	var at := a.lerp(b, a.z / (a.z - b.z))
	return Vector2(at.x, at.y).length() <= radius + spare


func _rebuild() -> void:
	if _mesh == null:
		return
	var ring := _torus(48, 10)
	_collider.shape = ring.create_trimesh_shape()
	_collider.rotation.x = PI * 0.5
	_mesh.mesh = _torus(96, 20)
	_mesh.rotation.x = PI * 0.5
	_clamps.mesh = _clamp_ring()
	var square := QuadMesh.new()
	var reach := radius + rim * 2.0 + GLOW
	square.size = Vector2.ONE * reach * 2.0
	_film.mesh = square
	_film.set_instance_shader_parameter(&"reach", reach)
	_film.set_instance_shader_parameter(&"radius", radius)
	_film.set_instance_shader_parameter(&"rim", rim)
	for part: MeshInstance3D in [_mesh, _film]:
		part.set_instance_shader_parameter(&"color", COLORS[0] if team == 1 else COLORS[1])


func _show_flash() -> void:
	for part: MeshInstance3D in [_mesh, _film]:
		part.set_instance_shader_parameter(&"flash", _flash)


func _torus(rings: int, segments: int) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.inner_radius = radius
	ring.outer_radius = radius + rim * 2.0
	ring.rings = rings
	ring.ring_segments = segments
	return ring


## Plain blocks that hold the ring together, all in one mesh.
func _clamp_ring() -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = Vector3(rim * 1.75, rim * 1.5, rim * 2.35)
	var tool := SurfaceTool.new()
	for i: int in CLAMPS:
		var turn := Basis(Vector3.BACK, TAU * (i + 0.5) / CLAMPS)
		tool.append_from(box, 0, Transform3D(turn, turn * Vector3.RIGHT * (radius + rim * 1.25)))
	return tool.commit()


func _add_mesh(material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.material_override = material
	add_child(part)
	return part


static func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


static func _plain() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.30, 0.31, 0.33)
	material.roughness = 0.6
	return material
