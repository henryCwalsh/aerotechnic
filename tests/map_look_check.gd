extends SceneTree
## Compares what you see of a map with what you bump into. Shoots rays from
## everywhere you can stand and lists the places where the two are apart:
##   Godot --headless --path . -s tests/map_look_check.gd -- thornwick
## SOLID BUT NOT SEEN is an invisible wall. SEEN BUT NOT SOLID is something you walk
## and shoot through: fine for a chain or a flag, not for a table or a post.

const RAYS: int = 90
const FAR: float = 40.0
## Closer than this counts as the same place.
const CLOSE: float = 0.12

var _meshes: Array[Array] = []  # [TriangleMesh, bounds, corners]


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	root.get_node(^"Net").started = true
	var scene := (load("res://world/%s.tscn" % OS.get_cmdline_user_args()[0]) as PackedScene).instantiate()
	root.add_child(scene)
	for i: int in 3:
		await physics_frame
	for part: MeshInstance3D in scene.get_node(^"Look").find_children("*", "MeshInstance3D", true, false):
		var faces := part.global_transform * part.mesh.get_faces()
		# In small pieces, or a ray has to try all of a part.
		var bins: Dictionary[Vector3i, PackedVector3Array] = {}
		for i: int in range(0, faces.size(), 3):
			var bin := Vector3i(((faces[i] + faces[i + 1] + faces[i + 2]) / 18.0).floor())
			if not bins.has(bin):
				bins[bin] = PackedVector3Array()
			bins[bin].append_array([faces[i], faces[i + 1], faces[i + 2]])
		for bin: Vector3i in bins:
			var mesh := TriangleMesh.new()
			mesh.create_from_faces(bins[bin])
			var bounds := AABB(bins[bin][0], Vector3.ZERO)
			for point: Vector3 in bins[bin]:
				bounds = bounds.expand(point)
			_meshes.append([mesh, bounds.grow(0.01), bins[bin]])
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var half: Vector2 = (scene.get_node(^"SkyWalls") as SkyWalls).half_size - Vector2.ONE * 1.5
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var unseen: Dictionary[Vector3i, Array] = {}
	var ghosts: Dictionary[Vector3i, Array] = {}
	var stands := 0
	var rays := 0
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 45000 and stands < 900:
		var over := Vector3(random.randf_range(-half.x, half.x), random.randf_range(1.0, 26.0), random.randf_range(-half.y, half.y))
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 40.0, 1))
		if floor_hit.is_empty() or floor_hit.normal.y < 0.7:
			continue
		var eyes: Vector3 = floor_hit.position + Vector3.UP * random.randf_range(0.4, 1.7)
		var ball := PhysicsShapeQueryParameters3D.new()
		ball.shape = SphereShape3D.new()
		(ball.shape as SphereShape3D).radius = 0.35
		ball.transform.origin = eyes
		ball.collision_mask = 1
		if space.intersect_shape(ball, 1):
			continue
		stands += 1
		for i: int in RAYS:
			var way := Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, eyes + way * FAR, 1))
			var solid: float = eyes.distance_to(hit.position) if hit else FAR
			var seen := _seen(eyes, way, minf(FAR, solid + 4.0))
			rays += 1
			# At a flat angle a small gap in depth is a long way along the ray.
			var slack := CLOSE / maxf(0.08, absf(way.dot(hit.normal))) if hit else 0.5
			if hit and seen > solid + slack and not hit.collider is CoreHoop:
				_note(unseen, hit.position, (hit.collider as Node).name, seen - solid)
			elif seen < solid - slack:
				_note(ghosts, eyes + way * seen, "", solid - seen)
	print("%d places, %d rays" % [stands, rays])
	_list("SOLID BUT NOT SEEN", unseen, rays)
	_list("SEEN BUT NOT SOLID", ghosts, rays)
	quit()


func _seen(from: Vector3, way: Vector3, most: float) -> float:
	var nearest := most
	for one: Array in _meshes:
		var bounds: AABB = one[1]
		if bounds.has_point(from) or bounds.intersects_segment(from, from + way * nearest) != null:
			var start := from
			# Past the backs of faces: nobody sees those. The normal that comes with a hit
			# always points at whoever asks, so the corners have to tell.
			for i: int in 20:
				var hit := (one[0] as TriangleMesh).intersect_ray(start, way)
				if not hit or from.distance_to(hit.position) >= nearest:
					break
				var corners: PackedVector3Array = one[2]
				var at: int = hit.face_index * 3
				if (corners[at + 1] - corners[at]).cross(corners[at + 2] - corners[at]).dot(way) > 0.0:
					nearest = from.distance_to(hit.position)
					break
				start = hit.position + way * 0.002
	return nearest


func _note(places: Dictionary[Vector3i, Array], at: Vector3, what: String, apart: float) -> void:
	var cell := Vector3i((at / 2.0).floor())
	if not places.has(cell):
		places[cell] = [0, at, what, 0.0]
	places[cell][0] += 1
	places[cell][3] = maxf(places[cell][3], apart)


func _list(title: String, places: Dictionary[Vector3i, Array], rays: int) -> void:
	var all := places.values()
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var sum := 0
	for one: Array in all:
		sum += one[0]
	print("%s: %.2f%% of rays, %d places" % [title, 100.0 * sum / maxi(1, rays), all.size()])
	for one: Array in all.slice(0, 30):
		print("  %3d x near %s  %s  up to %.2f m apart" % [one[0], (one[1] as Vector3).snapped(Vector3.ONE * 0.1), one[2], one[3]])
