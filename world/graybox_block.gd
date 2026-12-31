@tool
class_name GrayboxBlock
extends StaticBody3D
## A gray box or ramp with collision. Set the size in the inspector instead of
## scaling the node. The origin is the center of the bottom face.

enum Kind { BOX, RAMP }

## Render layer of the blocks, next to the normal one. The lamps skip it,
## because their light on the map is worked out ahead of time.
const LAYER: int = 1 << 9

## Off where a map has a look of its own, and this is only what you bump into.
@export var shown: bool = true:
	set(value):
		shown = value
		_rebuild()
@export var kind: Kind = Kind.BOX:
	set(value):
		kind = value
		_rebuild()
## Ramps rise towards -Z, the direction an unrotated player faces.
@export var size: Vector3 = Vector3.ONE:
	set(value):
		size = value.max(Vector3.ONE * 0.05)
		_rebuild()
@export var color: Color = Color(0.55, 0.56, 0.58):
	set(value):
		color = value
		_rebuild()

var _mesh: MeshInstance3D
var _collider: CollisionShape3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.layers = GrayboxBlock.LAYER
	_collider = CollisionShape3D.new()
	add_child(_mesh)
	add_child(_collider)
	_rebuild()


func _rebuild() -> void:
	if _mesh == null:
		return
	var center := Vector3.UP * size.y * 0.5
	if kind == Kind.BOX:
		var box := BoxMesh.new()
		box.size = size
		var shape := BoxShape3D.new()
		shape.size = size
		_mesh.mesh = box
		_mesh.transform = Transform3D(Basis.IDENTITY, center)
		_collider.shape = shape
		_collider.position = center
	else:
		var prism := PrismMesh.new()
		prism.left_to_right = 0.0
		prism.size = Vector3(size.z, size.y, size.x)
		_mesh.mesh = prism
		# The prism is tallest at its own -X. Turn that towards -Z.
		_mesh.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), center)
		var x := size.x * 0.5
		var z := size.z * 0.5
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array([
			Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(-x, 0, -z),
			Vector3(x, 0, -z), Vector3(-x, size.y, -z), Vector3(x, size.y, -z)])
		_collider.shape = shape
		_collider.position = Vector3.ZERO
	_mesh.visible = shown
	if shown:
		_mesh.material_override = Surfaces.material(color, size if kind == Kind.BOX else Vector3.ZERO)
