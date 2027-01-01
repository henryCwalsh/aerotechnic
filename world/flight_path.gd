class_name FlightPath
extends MeshInstance3D
## Draws where a ball that flies by itself is going, also through walls: the
## route it is on in gold, and the one after that in white. Each ends in a
## diamond. Works for any BallFlight.

const NOW: Color = Color(1.0, 0.72, 0.2, 0.9)
const NEXT: Color = Color(0.9, 0.95, 1.0, 0.45)
## Metres between two points of the ribbon.
const STEP: float = 2.0
## Half as wide as this share of the distance, so it looks the same everywhere.
const WIDTH: float = 0.0022
const DIAMOND: float = 0.014

static var _shared: ShaderMaterial

var _mesh: ImmediateMesh = ImmediateMesh.new()


func _init() -> void:
	if _shared == null:
		_shared = ShaderMaterial.new()
		_shared.shader = preload("res://models/flight_path.gdshader")
	mesh = _mesh
	material_override = _shared
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false


## Every frame. from is where the ball is.
func draw(from: Vector3, route: PackedVector3Array, next_route: PackedVector3Array) -> void:
	_mesh.clear_surfaces()
	var camera := get_viewport().get_camera_3d()
	visible = camera != null and not route.is_empty()
	if not visible:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if not next_route.is_empty():
		_draw_line(camera, route[-1], next_route, NEXT)
	_draw_line(camera, from, route, NOW)
	_mesh.surface_end()


func _draw_line(camera: Camera3D, from: Vector3, places: PackedVector3Array, color: Color) -> void:
	var eye := camera.global_position
	# Dashes are counted from the end, so they stand still while the ball flies.
	var left := from.distance_to(places[0])
	for i: int in places.size() - 1:
		left += places[i].distance_to(places[i + 1])
	var at := from
	for place: Vector3 in places:
		var length := at.distance_to(place)
		var parts := maxi(1, ceili(length / STEP))
		for i: int in parts:
			_add_part(eye, at.lerp(place, float(i) / parts), at.lerp(place, (i + 1.0) / parts),
					left - length * i / parts, left - length * (i + 1.0) / parts, color)
		left -= length
		at = place
	_add_diamond(camera, at, color)


func _add_part(eye: Vector3, a: Vector3, b: Vector3, left_a: float, left_b: float, color: Color) -> void:
	var way := b - a
	var side_a := way.cross(eye - a).normalized() * maxf(0.012, eye.distance_to(a) * WIDTH)
	var side_b := way.cross(eye - b).normalized() * maxf(0.012, eye.distance_to(b) * WIDTH)
	_add_square([a - side_a, a + side_a, b + side_b, b - side_b], [left_a, left_a, left_b, left_b], color)


func _add_diamond(camera: Camera3D, at: Vector3, color: Color) -> void:
	var size := maxf(0.15, camera.global_position.distance_to(at) * DIAMOND)
	var up := camera.global_basis.y * size
	var side := camera.global_basis.x * size * 0.7
	_add_square([at + up, at + side, at - up, at - side], [0.0, 0.0, 0.0, 0.0], color)


func _add_square(corners: Array[Vector3], left: Array[float], color: Color) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		_mesh.surface_set_color(color)
		_mesh.surface_set_uv(Vector2(left[i], 0.0))
		_mesh.surface_add_vertex(corners[i])
