@tool
class_name LaunchRamp
extends StaticBody3D
## A ramp that curves from the floor to almost upright. Run into it fast and it
## throws you up. Rises towards -Z like the other ramps. The origin is the
## center of the bottom edge at the back. Only plain shapes: final art later.

const GRID: Shader = preload("res://world/graybox_grid.gdshader")
## Degrees between two flat strips. Small enough to feel round.
const STEP: float = 5.0

## Off where a map has a look of its own, and this is only what you bump into.
@export var shown: bool = true:
	set(value):
		shown = value
		_rebuild()
@export var width: float = 4.0:
	set(value):
		width = maxf(value, 0.5)
		_rebuild()
@export var height: float = 3.0:
	set(value):
		height = maxf(value, 0.5)
		_rebuild()
## How steep it is at the top. Closer to 90 throws you straighter up.
@export_range(50.0, 82.0) var lip_degrees: float = 80.0:
	set(value):
		lip_degrees = value
		_rebuild()
## Depth of the flat edge behind the curve.
@export var top: float = 0.4:
	set(value):
		top = maxf(value, 0.05)
		_rebuild()
@export var color: Color = Color(0.72, 0.62, 0.48):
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


## The outline from the foot to the top, as (distance from the back, height).
func outline() -> PackedVector2Array:
	var lip := deg_to_rad(lip_degrees)
	var radius := height / (1.0 - cos(lip))
	var steps := maxi(4, roundi(lip_degrees / STEP))
	var points := PackedVector2Array()
	for i: int in steps + 1:
		var angle := lip * i / steps
		points.append(Vector2(top + radius * (sin(lip) - sin(angle)), radius * (1.0 - cos(angle))))
	points.append(Vector2(0.0, height))
	return points


func _rebuild() -> void:
	if _mesh == null:
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var side := Vector3.RIGHT * width * 0.5
	var points := outline()
	for i: int in points.size() - 1:
		var low := Vector3(0, points[i].y, points[i].x)
		var high := Vector3(0, points[i + 1].y, points[i + 1].x)
		var low_floor := Vector3(0, 0, low.z)
		var high_floor := Vector3(0, 0, high.z)
		_quad(tool, low - side, high - side, high + side, low + side)
		_quad(tool, low_floor + side, low + side, high + side, high_floor + side)
		_quad(tool, high_floor - side, high - side, low - side, low_floor - side)
	var roof := Vector3.UP * height
	_quad(tool, side, roof + side, roof - side, -side)
	tool.generate_normals()
	var mesh := tool.commit()
	_mesh.mesh = mesh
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


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for corner: Vector3 in [a, b, c, a, c, d]:
		tool.add_vertex(corner)
