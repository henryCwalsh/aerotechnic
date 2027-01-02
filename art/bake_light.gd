extends SceneTree
## Works out how light bounces around in each map, and hangs the lamps. Run it
## after a change to a map or to its mood, from the project folder:
##   godot --headless --path . -s art/bake_light.gd -- [map ...]
## A quick look with fewer rays: add "fast". Writes world/moods/<map>_light.res,
## and one more for each other weather of the map.

const MAPS: Array[String] = ["arena", "twin_keeps", "spire", "foundry", "slipstream", "skyring", "thornwick", "brutal", "azulejo",
	"monolith", "paperwest", "inkwash", "afterglow", "mirage", "sunken", "neon",
	"thornwick_open", "thornwick_bomb", "brutal_open", "brutal_bomb", "neon_open", "neon_bomb"]
## Metres between two samples, and rays for each.
const CELL: float = 0.75
const RAYS: int = 96
const COARSE_CELL: float = 2.0
const COARSE_RAYS: int = 48
## The volume reaches this far above the walls.
const ABOVE: float = 3.0
## Rooms: a roof between these heights, over at least this many square metres.
const ROOF_FROM: float = 2.2
const ROOF_TO: float = 7.5
const LEAST_ROOM: float = 16.0
const LAMP_GAP: float = 6.0
const LAMP_REACH: float = 12.0
## Metres between two heights that rain can fall to.
const HEIGHT_CELL: float = 0.25
const DRIP_GAP: float = 0.45
const MOST_DRIPS: int = 700
## Only edges this far above what is below them drip.
const LEAST_DRIP: float = 1.6
## Share of the light that comes back from the solids of a map with its own model.
const MODEL_PAINT: Vector3 = Vector3(0.32, 0.30, 0.28)

## Radius of the door of a washing machine, and its light by the material it has.
const DRUM: float = 0.16
const DRUMS: Dictionary[String, Color] = {"neon_cyan": Color(0.35, 0.85, 1.0), "neon_violet": Color(0.66, 0.45, 1.0), "window_dark": Color(0.22, 0.26, 0.32)}

var _space: PhysicsDirectSpaceState3D
var _mood: MapMood
var _sun: Vector3
var _sunlight: Vector3
var _lamplight: Vector3
var _lamps: PackedVector3Array
var _glows: PackedVector3Array
var _glowlights: PackedVector3Array
var _glow_reaches: PackedFloat32Array
var _paints: Dictionary[int, Vector3] = {}
var _ways: PackedVector3Array

# The volume being worked out, and the one before it.
var _origin: Vector3
var _cell: float
var _count: Vector3i
var _light: PackedVector3Array
var _side: PackedVector3Array
var _open: PackedFloat32Array
var _buried: PackedByteArray
var _old: Dictionary = {}


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var words := OS.get_cmdline_user_args()
	var fast := "fast" in words
	var maps: Array = MAPS.filter(func(map: String) -> bool: return map in words)
	for map: String in (maps if maps else MAPS):
		for weather: int in Atmosphere.WEATHERS.size():
			var title := Atmosphere.weather_title(map, weather)
			if weather == 0 or title != map:
				await _bake(map, title, fast)
	quit()


## title is the one of the mood. Most maps have only one, named after them.
func _bake(map_title: String, title: String, fast: bool) -> void:
	var began := Time.get_ticks_msec()
	var map := (load("res://world/%s.tscn" % map_title) as PackedScene).instantiate()
	# The invisible walls for players would keep the light out.
	for rig: Node in map.get_children().filter(func(one: Node) -> bool: return one.name == &"TestRig" or one is SkyWalls):
		map.remove_child(rig)
		rig.free()
	_mood = load("res://world/moods/%s.tres" % title)
	var made := MapLight.new()
	made.made_from = MapLight.fingerprint(map, _mood)
	root.add_child(map)
	for i: int in 3:
		await physics_frame
	_space = root.world_3d.direct_space_state
	_sun = _mood.sun_way()
	_sunlight = _vector(_mood.sun_color) * _mood.sun_energy
	_lamplight = _vector(_mood.lamp_color) * _mood.lamp_energy
	_take_glows(MapGlows.of(map))
	_paints.clear()
	var bounds := AABB()
	for body: Node in map.find_children("*", "StaticBody3D", true, false):
		if &"color" in body:
			_paints[body.get_instance_id()] = _vector(Surfaces.paint(body.color)) if not body is HullBlock and (not &"shown" in body or body.shown) else MODEL_PAINT
			for mesh: Node in body.get_children():
				if mesh is MeshInstance3D:
					var box: AABB = mesh.global_transform * mesh.get_aabb()
					bounds = bounds.merge(box) if bounds.has_volume() else box
	bounds = AABB(Vector3(bounds.position.x, -0.4, bounds.position.z), Vector3(bounds.size.x, 0.0, bounds.size.z))
	bounds.size.y = _wall_height(map) + ABOVE
	_find_rooms(bounds, made)
	made.lamps.append_array(_mood.more_lamps)
	_lamps = made.lamps if _mood.lamp_energy > 0.0 else PackedVector3Array()
	_old = {}
	for step: int in 2:
		_measure(bounds, COARSE_CELL, COARSE_RAYS)
	_measure(bounds, 1.6 if fast else CELL, 40 if fast else RAYS)
	made.origin = _origin
	made.size = Vector3(_count) * _cell
	_lift_corners()
	_write(made)
	if _mood.rain > 0.0:
		_find_heights(made)
	made.lamps = _lamps
	_find_drums(map, made)
	ResourceSaver.save(made, "res://world/moods/%s_light.res" % title, ResourceSaver.FLAG_COMPRESS)
	print("%s: %s cells, %d lamps, %d rooms, %.0f s" % [title, _count, made.lamps.size(), made.rooms.size(), (Time.get_ticks_msec() - began) / 1000.0])
	map.queue_free()
	await process_frame


## The top of the highest block that stands on the ground or near it.
func _wall_height(map: Node) -> float:
	var top := 6.0
	for block: Node in map.find_children("*", "StaticBody3D", true, false):
		if block is GrayboxBlock and Surfaces.kind_of(block.color) != Surfaces.Kind.MARKER:
			top = maxf(top, block.global_position.y + block.size.y)
	return minf(top, 24.0)


func _take_glows(glows: MapGlows) -> void:
	_glows.clear()
	_glowlights.clear()
	_glow_reaches.clear()
	if glows == null or _mood.glow_energy <= 0.0:
		return
	for i: int in glows.spots.size():
		var color := glows.colors[i]
		_glows.append(glows.to_global(glows.spots[i]))
		_glowlights.append(_vector(Color(color, 1.0)) * color.a * _mood.glow_energy)
		_glow_reaches.append(MapGlows.reach(color.a))


# --- Light ---

func _measure(bounds: AABB, cell: float, rays: int) -> void:
	_cell = cell
	_count = Vector3i((bounds.size / cell).ceil())
	_origin = bounds.position - (Vector3(_count) * cell - bounds.size) * Vector3(0.5, 0.0, 0.5)
	var total := _count.x * _count.y * _count.z
	_light.resize(total)
	_side.resize(total)
	_open.resize(total)
	_buried.resize(total)
	_buried.fill(0)
	# Evenly over a ball.
	_ways.resize(rays)
	for i: int in rays:
		var y := 1.0 - (i + 0.5) * 2.0 / rays
		var turn := i * PI * (3.0 - sqrt(5.0))
		_ways[i] = Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y))
	var task := WorkerThreadPool.add_group_task(_measure_layer, _count.y * _count.z, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i: int in 3:
		_spread()
	_old = {"origin": _origin, "cell": _cell, "count": _count, "light": _light.duplicate(), "side": _side.duplicate()}


func _measure_layer(row: int) -> void:
	var query := PhysicsRayQueryParameters3D.new()
	var point := PhysicsPointQueryParameters3D.new()
	for x: int in _count.x:
		var at := Vector3i(x, row % _count.y, row / _count.y)
		_measure_cell(_index(at), _origin + (Vector3(at) + Vector3.ONE * 0.5) * _cell, query, point)


func _measure_cell(index: int, spot: Vector3, query: PhysicsRayQueryParameters3D, point: PhysicsPointQueryParameters3D) -> void:
	point.position = spot
	if _space.intersect_point(point, 1):
		_buried[index] = 1
		return
	var turned := Basis(Vector3.UP, fposmod(sin(index * 12.9898) * 43758.5453, 1.0) * TAU)
	var sum := Vector3.ZERO
	var lean := Vector3.ZERO
	var sky := 0.0
	var inside := 0
	for way: Vector3 in _ways:
		way = turned * way
		query.from = spot
		query.to = spot + way * 150.0
		var hit := _space.intersect_ray(query)
		var came := Vector3.ZERO
		if hit.is_empty():
			came = _vector_of(_mood.sky_at(way))
			sky += 1.0 if way.y > 0.0 else 0.0
		else:
			var normal: Vector3 = hit.normal
			if normal.dot(way) > 0.0:
				inside += 1
				continue
			var place: Vector3 = hit.position + normal * 0.02
			var sunny := normal.dot(_sun)
			if sunny > 0.0:
				query.from = place
				query.to = place + _sun * 150.0
				if _space.intersect_ray(query).is_empty():
					came = _sunlight * sunny
			came = (came + _before(place, normal)) * _paints.get(hit.collider_id, Vector3.ONE * 0.3)
		sum += came
		lean += way * _bright(came)
	if inside > _ways.size() / 3:
		_buried[index] = 1
		return
	sum /= _ways.size()
	lean *= 2.0 / _ways.size()
	for lamp: Vector3 in _lamps:
		var way := lamp + Vector3.DOWN * 0.05 - spot
		var far := way.length()
		if far > LAMP_REACH:
			continue
		way /= maxf(far, 0.01)
		query.from = spot
		query.to = lamp + Vector3.DOWN * 0.05
		if not _space.intersect_ray(query).is_empty():
			continue
		var strength := pow(1.0 - pow(far / LAMP_REACH, 4.0), 2.0) / (far * far + 0.6) * (0.25 + 0.75 * maxf(way.y, 0.0))
		var came := _lamplight * strength
		sum += came * 0.25
		lean += way * _bright(came) * 0.5
	# Signs are large, so close to one it does not get much brighter.
	for i: int in _glows.size():
		var way := _glows[i] - spot
		var far := way.length()
		var reach := _glow_reaches[i]
		if far > reach:
			continue
		way /= maxf(far, 0.01)
		query.from = spot
		query.to = _glows[i]
		if not _space.intersect_ray(query).is_empty():
			continue
		var came := _glowlights[i] * pow(1.0 - pow(far / reach, 4.0), 2.0) / (far * far + 1.5)
		sum += came * 0.25
		lean += way * _bright(came) * 0.5
	_light[index] = sum
	_side[index] = (lean / maxf(_bright(sum), 0.0001)).limit_length(1.6)
	_open[index] = sky / (_ways.size() * 0.5)


## Light on a surface, from the volume of the step before.
func _before(place: Vector3, normal: Vector3) -> Vector3:
	if _old.is_empty():
		return Vector3.ZERO
	var count: Vector3i = _old.count
	var at: Vector3 = (place + normal * float(_old.cell) * 0.6 - _old.origin) / float(_old.cell)
	var cell := Vector3i(at.floor()).clamp(Vector3i.ZERO, count - Vector3i.ONE)
	var index := (cell.z * count.y + cell.y) * count.x + cell.x
	return _old.light[index] * maxf(0.05, 1.0 + (_old.side[index] as Vector3).dot(normal))


## Spots inside walls take the light of the spots next to them, so that nothing
## dark shows at the foot of a wall.
func _spread() -> void:
	var still := _buried.duplicate()
	for z: int in _count.z:
		for y: int in _count.y:
			for x: int in _count.x:
				var index := (z * _count.y + y) * _count.x + x
				if still[index] == 0:
					continue
				var sum := Vector3.ZERO
				var lean := Vector3.ZERO
				var open := 0.0
				var found := 0
				for step: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
					var next := Vector3i(x, y, z) + step
					if next.clamp(Vector3i.ZERO, _count - Vector3i.ONE) == next and still[_index(next)] == 0:
						sum += _light[_index(next)]
						lean += _side[_index(next)]
						open += _open[_index(next)]
						found += 1
				if found:
					_light[index] = sum / found
					_side[index] = lean / found * 0.5
					_open[index] = open / found
					_buried[index] = 0


func _lift_corners() -> void:
	if _mood.least_light <= 0.0:
		return
	var tint := _vector(_mood.horizon)
	tint /= _bright(tint)
	for i: int in _light.size():
		var bright := _bright(_light[i])
		if bright < _mood.least_light:
			_light[i] += tint * (_mood.least_light - bright)
			# What is added comes from everywhere.
			_side[i] *= bright / _mood.least_light


func _write(made: MapLight) -> void:
	made.count = _count
	made.color = PackedByteArray()
	made.side = PackedByteArray()
	for z: int in _count.z:
		var color := Image.create_empty(_count.x, _count.y, false, Image.FORMAT_RGBE9995)
		var side := Image.create_empty(_count.x, _count.y, false, Image.FORMAT_RGBA8)
		for y: int in _count.y:
			for x: int in _count.x:
				var index := (z * _count.y + y) * _count.x + x
				var light := _light[index]
				color.set_pixel(x, y, Color(light.x, light.y, light.z))
				var lean := (_side[index] + Vector3.ONE * 2.0) / 4.0
				side.set_pixel(x, y, Color(lean.x, lean.y, lean.z, _open[index]))
		made.color.append_array(color.get_data())
		made.side.append_array(side.get_data())


# --- Washing machines ---

## Their doors are flat discs of this radius, made by shop() in art/maps/neon_parts.py.
## The circle through any three corners of a disc tells where its middle is.
func _find_drums(map: Node, made: MapLight) -> void:
	for part: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		for i: int in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(i)
			var color: Variant = DRUMS.get(material.resource_name) if material else null
			if color == null:
				continue
			var arrays := part.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for k: int in range(0, order.size(), 3):
				var a := part.global_transform * points[order[k]]
				var b := part.global_transform * points[order[k + 1]] - a
				var c := part.global_transform * points[order[k + 2]] - a
				var across := b.cross(c)
				if across.length_squared() < 1e-12:
					continue
				var to := (c.length_squared() * across.cross(b) + b.length_squared() * c.cross(across)) / (2.0 * across.length_squared())
				if absf(to.length() - DRUM) > 0.002 or absf(across.normalized().y) > 0.01:
					continue
				var middle := a + to
				if made.drums.any(func(one: Transform3D) -> bool: return one.origin.distance_to(middle) < DRUM):
					continue
				var out := (part.global_basis * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[order[k]]).normalized()
				made.drums.append(Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), middle + out * 0.014))
				made.drum_colors.append(color)


# --- Rain ---

## What lies open to the sky, for the rain to land on, and the edges that drip.
func _find_heights(made: MapLight) -> void:
	var query := PhysicsRayQueryParameters3D.new()
	var wide := roundi(made.size.x / HEIGHT_CELL)
	var long := roundi(made.size.z / HEIGHT_CELL)
	var heights := PackedFloat32Array()
	heights.resize(wide * long)
	for z: int in long:
		for x: int in wide:
			query.from = Vector3(made.origin.x + (x + 0.5) / wide * made.size.x, 80.0, made.origin.z + (z + 0.5) / long * made.size.z)
			query.to = query.from + Vector3.DOWN * 120.0
			var hit := _space.intersect_ray(query)
			heights[z * wide + x] = hit.position.y if hit else -1000.0
	made.heights_count = Vector2i(wide, long)
	made.heights = PackedByteArray()
	made.heights.resize(heights.size() * 2)
	for i: int in heights.size():
		made.heights.encode_half(i * 2, heights[i])
	var drips := PackedVector3Array()
	var falls := PackedFloat32Array()
	for z: int in range(1, long - 1):
		for x: int in range(1, wide - 1):
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var high := heights[z * wide + x]
				var low := heights[(z + step.y) * wide + x + step.x]
				if high - low < LEAST_DRIP or low < -100.0:
					continue
				var out := Vector3(step.x, 0.0, step.y)
				var inside := Vector3(made.origin.x + (x + 0.5) * HEIGHT_CELL, high - 0.03, made.origin.z + (z + 0.5) * HEIGHT_CELL)
				query.from = inside + out * HEIGHT_CELL
				query.to = inside
				var edge := _space.intersect_ray(query)
				if edge.is_empty():
					continue
				# Down a wall it runs instead of dripping.
				query.from += Vector3.DOWN * 0.9
				query.to = query.from - out * HEIGHT_CELL * 2.0
				if _space.intersect_ray(query):
					continue
				var spot: Vector3 = edge.position + out * 0.03
				var close := false
				for other: Vector3 in drips.slice(-60):
					close = close or other.distance_squared_to(spot) < DRIP_GAP * DRIP_GAP
				if not close:
					drips.append(spot)
					falls.append(spot.y - low)
	# Evenly fewer if there are too many.
	var kept := mini(drips.size(), MOST_DRIPS)
	made.drips = PackedVector3Array()
	made.drip_falls = PackedFloat32Array()
	for i: int in kept:
		var index := i * drips.size() / kept
		made.drips.append(drips[index])
		made.drip_falls.append(falls[index])


# --- Rooms and lamps ---

## Finds every floor with a roof over it, and hangs lamps under the roof.
func _find_rooms(bounds: AABB, made: MapLight) -> void:
	var query := PhysicsRayQueryParameters3D.new()
	var wide := int(bounds.size.x)
	var long := int(bounds.size.z)
	# Height of the roof over each square metre, or 0. Also of upper floors.
	for floor_from: float in [0.1, 4.2]:
		var roofs := PackedFloat32Array()
		roofs.resize(wide * long)
		for z: int in long:
			for x: int in wide:
				var foot := bounds.position + Vector3(x + 0.5, 0.0, z + 0.5)
				query.from = Vector3(foot.x, floor_from + 1.6, foot.z)
				query.to = query.from + Vector3.DOWN * 2.2
				var ground := _space.intersect_ray(query)
				if ground.is_empty() or ground.normal.y < 0.9:
					continue
				query.to = query.from + Vector3.UP * ROOF_TO
				var roof := _space.intersect_ray(query)
				if roof and roof.normal.y < -0.9 and roof.position.y - ground.position.y > ROOF_FROM \
						and roof.position.y - ground.position.y < ROOF_TO:
					roofs[z * wide + x] = roof.position.y
		_group(roofs, wide, long, bounds.position, floor_from, made)


func _group(roofs: PackedFloat32Array, wide: int, long: int, corner: Vector3, floor_y: float, made: MapLight) -> void:
	var seen := PackedByteArray()
	seen.resize(roofs.size())
	for start: int in roofs.size():
		if roofs[start] == 0.0 or seen[start]:
			continue
		var cells: Array[Vector2i] = []
		var open: Array[int] = [start]
		seen[start] = 1
		while open:
			var index: int = open.pop_back()
			var at := Vector2i(index % wide, index / wide)
			cells.append(at)
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := at + step
				if next.x < 0 or next.y < 0 or next.x >= wide or next.y >= long:
					continue
				var there := next.y * wide + next.x
				if not seen[there] and roofs[there] > 0.0 and absf(roofs[there] - roofs[start]) < 0.3:
					seen[there] = 1
					open.append(there)
		if cells.size() < LEAST_ROOM:
			continue
		var least := cells[0]
		var most := cells[0]
		for at: Vector2i in cells:
			least = Vector2i(mini(least.x, at.x), mini(least.y, at.y))
			most = Vector2i(maxi(most.x, at.x), maxi(most.y, at.y))
		var span := most - least + Vector2i.ONE
		if mini(span.x, span.y) < 3:
			continue
		var roof := roofs[start]
		made.rooms.append(AABB(corner * Vector3(1, 0, 1) + Vector3(least.x, floor_y, least.y), Vector3(span.x, roof - floor_y, span.y)))
		var across := maxi(1, roundi(span.x / LAMP_GAP))
		var along := maxi(1, roundi(span.y / LAMP_GAP))
		for i: int in across:
			for j: int in along:
				var at := Vector2(least) + Vector2((i + 0.5) / across * span.x, (j + 0.5) / along * span.y)
				var under := Vector2i(at) if Vector2i(at) in cells else Vector2i(at - Vector2.ONE * 0.1)
				if under in cells:
					# The roof of a room may have steps of a few centimetres.
					var spot := corner * Vector3(1, 0, 1) + Vector3(at.x, roofs[under.y * wide + under.x], at.y)
					if _is_flat(spot):
						made.lamps.append(spot)


## A lamp needs the whole of its length under the same roof.
func _is_flat(spot: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.new()
	for step: Vector3 in [Vector3(0.8, 0, 0), Vector3(-0.8, 0, 0), Vector3(0, 0, 0.8), Vector3(0, 0, -0.8)]:
		query.from = spot + step + Vector3.DOWN * 0.5
		query.to = query.from + Vector3.UP * 0.7
		var hit := _space.intersect_ray(query)
		if hit.is_empty() or absf(hit.position.y - spot.y) > 0.05:
			return false
	return true


func _index(at: Vector3i) -> int:
	return (at.z * _count.y + at.y) * _count.x + at.x


static func _bright(light: Vector3) -> float:
	return light.dot(Vector3(0.2126, 0.7152, 0.0722))


static func _vector(color: Color) -> Vector3:
	return _vector_of(color.srgb_to_linear())


static func _vector_of(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)
