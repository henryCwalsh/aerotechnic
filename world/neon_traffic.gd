class_name NeonTraffic
extends Node3D
## What moves in the city around Neon Ward: lanes of flying lights, a few craft, cars
## on the two elevated roads, a monorail, and two big holograms far away. Only for show.
##
## Use: put world/neon_traffic.tscn in the map as a child named "Traffic", at the origin
## and not turned. Nothing else is needed. It has no script work per frame, no lights,
## no shadows and nothing solid: every kind is one MultiMesh that its shader moves.
##
## The lanes, the roads and the rail stand in art/maps/neon_skyline.py as well, which
## keeps the towers out of them. Change both.

const MOVER: Shader = preload("res://world/neon_traffic.gdshader")
const GLOBE: Shader = preload("res://world/neon_globe.gdshader")
const ADVERT: String = "res://models/maps/materials/hologram.tres"

## Where the flying lanes start and end.
const LANES: Array[Array] = [
	[Vector3(-66, 66, -420), Vector3(-66, 66, 420)],
	[Vector3(100, 78, 420), Vector3(100, 78, -420)],
	[Vector3(-420, 88, -98), Vector3(420, 88, -98)],
	[Vector3(420, 72, 112), Vector3(-420, 72, 112)],
	[Vector3(-300, 128, 330), Vector3(330, 128, -250)],
]
## The elevated roads and the two avenues, at the height of the lamps of the cars.
const ROADS: Array[Array] = [
	[Vector3(-84, 42.8, -436), Vector3(-84, 42.8, 436)],
	[Vector3(-436, 33.8, -118), Vector3(436, 33.8, -118)],
	[Vector3(0, 0.6, -74), Vector3(0, 0.6, -176)],
	[Vector3(0, 0.6, 76), Vector3(0, 0.6, 180)],
]
const RAIL: Array[Vector3] = [Vector3(50, 24, -428), Vector3(50, 24, 428)]
const TRAINS: int = 2
const CARS: int = 6
const CAR_LENGTH: float = 14.0

const TO: Color = Color(1.0, 0.94, 0.82)
const FRO: Color = Color(1.0, 0.36, 0.2)
const HULLS: Array[Color] = [Color(0.5, 0.52, 0.6), Color(0.62, 0.34, 0.42), Color(0.3, 0.5, 0.56), Color(0.66, 0.56, 0.32)]
## More than the meshes are ever moved, so that they are never left out by mistake.
const ALL: AABB = AABB(Vector3(-460, -10, -460), Vector3(920, 200, 920))

var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.seed = 2077
	_add_lights()
	_add_craft()
	_add_trains()
	_add_advert(Vector3(150, 88, 72), 64.0, 2)
	_add_globe(Vector3(-211, 122, 12), 21.0)


# --- What flies and drives ---

func _add_lights() -> void:
	var places: Array[Transform3D] = []
	var moves: Array[Color] = []
	var colors: Array[Color] = []
	for lane: Array in LANES:
		for way: int in 2:
			_fill(lane, way, 24, Vector2(6.0, 3.5), 5.0, Vector2(13, 17), places, moves, colors)
	for road: Array in ROADS:
		for way: int in 2:
			var long := (road[1] as Vector3).distance_to(road[0])
			_fill(road, way, int(long / 20.0), Vector2(1.6, 0.0), 3.0, Vector2(15, 17), places, moves, colors)
	_add_kind(_light_mesh(), places, moves, colors, 1.0)


func _add_craft() -> void:
	var places: Array[Transform3D] = []
	var moves: Array[Color] = []
	var colors: Array[Color] = []
	for lane: Array in LANES:
		for way: int in 2:
			_fill(lane, way, 5, Vector2(5.0, 3.0), 5.0, Vector2(11, 15), places, moves, colors)
	for i: int in colors.size():
		colors[i] = HULLS[_random.randi() % HULLS.size()]
	_add_kind(_craft_mesh(), places, moves, colors, 0.0)


func _add_trains() -> void:
	var places: Array[Transform3D] = []
	var moves: Array[Color] = []
	var colors: Array[Color] = []
	var long := RAIL[0].distance_to(RAIL[1])
	for train: int in TRAINS:
		for car: int in CARS:
			places.append(Transform3D(Basis.looking_at(RAIL[1] - RAIL[0]), RAIL[0]))
			moves.append(Color(float(train) / TRAINS + car * (CAR_LENGTH + 0.6) / long, 21.0 / long, long, 1.0))
			colors.append(Color(0.55, 0.58, 0.66))
	_add_kind(_car_mesh(), places, moves, colors, 0.0)


## Spreads things along a lane. way 1 goes back on the other side. apart: how far
## they stray to the side and upwards, half: how far the two ways are from the middle.
func _fill(lane: Array, way: int, count: int, apart: Vector2, half: float, speeds: Vector2,
		places: Array[Transform3D], moves: Array[Color], colors: Array[Color]) -> void:
	var from: Vector3 = lane[way]
	var to: Vector3 = lane[1 - way]
	var turned := Basis.looking_at(to - from)
	var long := from.distance_to(to)
	# One speed for all of a lane, or they would drive through each other.
	var speed := _random.randf_range(speeds.x, speeds.y)
	for i: int in count:
		var aside := half + _random.randf_range(-0.5, 0.5) * apart.x
		places.append(Transform3D(turned, from + turned.x * aside + Vector3.UP * _random.randf_range(-0.5, 0.5) * apart.y))
		moves.append(Color((i + _random.randf_range(0.0, 0.8)) / count, speed / long, long, _random.randf_range(0.8, 1.25)))
		colors.append(TO if way == 0 else FRO)


## grow: how much of its size a thing keeps far away, so that a light never gets
## thinner than a pixel and flickers.
func _add_kind(mesh: Mesh, places: Array[Transform3D], moves: Array[Color], colors: Array[Color], grow: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = MOVER
	material.set_shader_parameter(&"grow", grow)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = places.size()
	for i: int in places.size():
		many.set_instance_transform(i, places[i])
		many.set_instance_custom_data(i, moves[i])
		many.set_instance_color(i, colors[i])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = material
	shown.custom_aabb = ALL
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(shown)


# --- Shapes. They look to -Z. Alpha of a corner's colour is how much it shines: 0 takes
# the colour of the hull, 1 its own ---

func _light_mesh() -> Mesh:
	var tool := _start()
	_box(tool, Vector3(0, 0, 0), Vector3(0.26, 0.12, 0.34), Color(1, 1, 1, 0.9))
	_box(tool, Vector3(0, 0, 0.75), Vector3(0.14, 0.07, 1.2), Color(1, 1, 1, 0.22))
	return tool.commit()


func _craft_mesh() -> Mesh:
	var tool := _start()
	var hull := Color(1, 1, 1, 0)
	_box(tool, Vector3(0, 0, 0), Vector3(2.6, 0.9, 6.4), hull, 0.62)
	_box(tool, Vector3(0, 0.8, 0.5), Vector3(2.0, 0.8, 3.4), Color(0.25, 0.28, 0.35, 0), 0.5)
	_box(tool, Vector3(0, 0.95, 2.9), Vector3(4.2, 0.12, 0.7), hull)
	for side: float in [-1.0, 1.0]:
		_box(tool, Vector3(side * 1.7, -0.2, 1.9), Vector3(1.0, 0.7, 2.2), hull)
		_box(tool, Vector3(side * 1.7, -0.62, 1.9), Vector3(0.7, 0.14, 1.7), Color(0.35, 0.85, 1.0, 1))
		_box(tool, Vector3(side * 0.55, 0.0, -3.25), Vector3(0.4, 0.2, 0.14), Color(1.0, 0.95, 0.85, 1))
		_box(tool, Vector3(side * 0.9, 0.1, 3.25), Vector3(0.7, 0.2, 0.14), Color(1.0, 0.25, 0.12, 1))
	return tool.commit()


func _car_mesh() -> Mesh:
	var tool := _start()
	var hull := Color(1, 1, 1, 0)
	_box(tool, Vector3(0, 0.75, 0), Vector3(3.3, 1.3, CAR_LENGTH), hull)
	_box(tool, Vector3(0, 3.0, 0), Vector3(3.3, 0.7, CAR_LENGTH), hull)
	_box(tool, Vector3(0, 2.0, 0), Vector3(3.1, 1.3, CAR_LENGTH - 0.6), Color(1.0, 0.86, 0.62, 0.55))
	for i: int in 7:
		_box(tool, Vector3(0, 2.0, (i - 3) * CAR_LENGTH / 6.3), Vector3(3.25, 1.3, 0.35), hull)
	_box(tool, Vector3(0, 0.62, 0), Vector3(3.4, 0.14, CAR_LENGTH), Color(0.2, 0.9, 1.0, 0.8))
	return tool.commit()


func _start() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## nose: how much of its width and height is left at the front.
func _box(tool: SurfaceTool, middle: Vector3, size: Vector3, color: Color, nose: float = 1.0) -> void:
	tool.set_color(color)
	for axis: int in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var one := Vector3.ZERO
			one[(axis + 1) % 3] = side
			var two := Vector3.ZERO
			two[(axis + 2) % 3] = 1.0
			tool.set_normal(out)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var spot := (out + one * corner.x + two * corner.y) * size * 0.5
				if spot.z < 0.0:
					spot *= Vector3(nose, nose, 1.0)
				tool.add_vertex(middle + spot)


# --- Holograms ---

## A see-through advert, bent a little around the map. cell: which of the four.
func _add_advert(middle: Vector3, wide: float, cell: int) -> void:
	var tool := _start()
	var high := wide * 9.0 / 16.0
	var corner := Vector2(cell % 2, cell / 2) * 0.5
	var steps := 12
	for i: int in steps:
		for at: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var u := (i + at.x) / steps
			var bend := (u - 0.5) * 0.7
			tool.set_uv(corner + Vector2(u, at.y) * 0.5)
			tool.set_color(Color.WHITE)
			tool.set_normal(Vector3(-sin(bend), 0, cos(bend)))
			tool.add_vertex(Vector3(sin(bend) * wide / 0.7, (0.5 - at.y) * high, (1.0 - cos(bend)) * wide / 0.7))
	var shown := _show(tool.commit(), load(ADVERT) as Material)
	shown.position = middle
	shown.rotation.y = atan2(-middle.x, -middle.z)


## A turning globe with a ring around it, in the round hole of the Hive.
func _add_globe(middle: Vector3, radius: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = GLOBE
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 32
	ball.rings = 16
	_show(ball, material).position = middle
	var tool := _start()
	var steps := 48
	for i: int in steps:
		for at: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var turn := TAU * (i + at.x) / steps
			tool.set_uv(Vector2((i + at.x) / steps, at.y))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(sin(turn), 0, cos(turn)) * radius * lerpf(1.3, 1.65, at.y))
	var ring := material.duplicate() as ShaderMaterial
	ring.set_shader_parameter(&"flat_ring", true)
	var shown := _show(tool.commit(), ring)
	shown.position = middle
	shown.rotation = Vector3(0.35, 0.0, 0.3)


func _show(mesh: Mesh, material: Material) -> MeshInstance3D:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.material_override = material
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(shown)
	return shown
