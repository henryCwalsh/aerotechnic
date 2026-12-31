@tool
class_name SurfRamp
extends StaticBody3D
## A ridge with two sides that are too steep to stand on, following a line of
## points. Steer into a side to surf along it. Only plain shapes: final art later.

const GRID: Shader = preload("res://world/graybox_grid.gdshader")

## Off where a map has a look of its own, and this is only what you bump into.
@export var shown: bool = true:
	set(value):
		shown = value
		_rebuild()
## The top edge, from start to end.
@export var line: PackedVector3Array = [Vector3.ZERO, Vector3(0, -2, -10)]:
	set(value):
		line = value
		_rebuild()
## How far each side reaches out and down. 4 to 5.7 is 55 degrees.
@export var side_width: float = 4.0:
	set(value):
		side_width = maxf(value, 0.1)
		_rebuild()
@export var side_height: float = 5.7:
	set(value):
		side_height = maxf(value, 0.1)
		_rebuild()
@export var color: Color = Color(0.45, 0.62, 0.72):
	set(value):
		color = value
		_rebuild()

var _mesh: MeshInstance3D
var _collider: CollisionShape3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_collider = CollisionShape3D.new()
	add_child(_mesh)
	add_child(_collider)
	_rebuild()


func _rebuild() -> void:
	if _mesh == null or line.size() < 2:
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)  # Flat faces.
	var cuts: Array[PackedVector3Array] = []
	for i: int in line.size():
		cuts.append(_cut(i))
	for i: int in cuts.size() - 1:
		for side: int in 3:
			var next := (side + 1) % 3
			_add(tool, [cuts[i][side], cuts[i + 1][side], cuts[i + 1][next]])
			_add(tool, [cuts[i][side], cuts[i + 1][next], cuts[i][next]])
	_add(tool, [cuts[0][0], cuts[0][1], cuts[0][2]])
	_add(tool, [cuts[-1][0], cuts[-1][2], cuts[-1][1]])
	tool.generate_normals()
	var mesh := tool.commit()
	_mesh.mesh = mesh
	# One surface without inner walls, so nothing catches at full speed.
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(mesh.get_faces())
	_collider.shape = shape
	_mesh.visible = shown
	if not shown:
		return
	var material := ShaderMaterial.new()
	material.shader = GRID
	material.set_shader_parameter(&"base_color", color)
	_mesh.material_override = material


## The top, right and left corner of the ridge at one point of the line.
func _cut(i: int) -> PackedVector3Array:
	var before := _flat(line[i] - line[maxi(i - 1, 0)])
	var after := _flat(line[mini(i + 1, line.size() - 1)] - line[i])
	var way := (before + after).normalized()
	# Wider in a bend, so that both sides keep their angle.
	var wider := 1.0 / maxf(0.5, way.dot(after if after != Vector3.ZERO else before))
	var right := way.cross(Vector3.UP) * side_width * wider
	var down := Vector3.DOWN * side_height
	return [line[i], line[i] + right + down, line[i] - right + down]


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z).normalized()


static func _add(tool: SurfaceTool, corners: Array[Vector3]) -> void:
	for corner: Vector3 in corners:
		tool.add_vertex(corner)
