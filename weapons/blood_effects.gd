class_name BloodEffects
## Blood of whoever is hit: drops fly out of the spot that was hit, along the
## way of the bullet or blade, and splat on what they meet. Visual only, and
## every computer works it out by itself from the hit.

const DROPS: int = 34
const LIFE: float = 0.6
## The hit shape is wider than the drawn body, which starts this much deeper.
const BODY_DEPTH: float = 0.22
## How far it flies, straight at first and then falling.
const STRAIGHT: float = 2.0
const FALLING: float = 4.0
const FLIGHT_SPEED: float = 11.0
## Half as wide as far.
const SPREAD: float = 0.22
const MOST_STRETCH: float = 3.2
const STAY: float = 20.0
const FADE: float = 2.0
const MOST_SPLATS: int = 70
const WORLD: int = 1

static var _drops: Mesh = _new_drops()
static var _splat: Mesh = BulletEffects.shape(QuadMesh.new(), preload("res://weapons/effects/blood_splat.gdshader"))
static var _splats: Array[MeshInstance3D] = []


## ticks is how much health it took. strong hits, like those to the head, spray more.
static func spray(parent: Node3D, at: Vector3, way: Vector3, ticks: float, strong: bool = false) -> void:
	if way.length() < 0.01 or not GameSettings.is_on(GameSettings.BLOOD):
		return
	way = way.normalized()
	var amount := clampf(0.3 + ticks * 0.25 + (0.2 if strong else 0.0), 0.3, 1.0)
	var from := at + way * BODY_DEPTH
	var scene := parent.get_tree().current_scene
	var owner: Node = scene if scene else parent
	# Your own would only hide the view.
	var camera := parent.get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(at) > 1.0:
		_fly(owner, from, way, amount)
	# A pellet takes little and mostly leaves one splat, a sniper rifle many.
	var splats := clampi(floori(ticks * 1.6 + (1.0 if strong else 0.0) + randf() + 0.35), 0, 6)
	for i: int in splats:
		_land(owner, parent, from, way, i == 0, amount)


static func _fly(owner: Node, from: Vector3, way: Vector3, amount: float) -> void:
	var drops := BulletEffects.add(owner, _drops)
	drops.look_at_from_position(from, from + way, Vector3.RIGHT if absf(way.y) > 0.99 else Vector3.UP)
	drops.set_instance_shader_parameter(&"seed", randf() * 50.0)
	drops.set_instance_shader_parameter(&"amount", amount)
	drops.set_instance_shader_parameter(&"life", LIFE)
	var tween := drops.create_tween()
	tween.tween_method(_set_value.bind(drops, &"age"), 0.0, LIFE, LIFE)
	tween.tween_callback(drops.queue_free)


## Follows one drop until it meets something. The first one flies the straightest.
static func _land(owner: Node, parent: Node3D, from: Vector3, way: Vector3, straight: bool, amount: float) -> void:
	var space := parent.get_world_3d().direct_space_state
	var aside := Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)) * SPREAD * (0.3 if straight else 1.0)
	var flying := (way + aside).normalized()
	var bend := from + flying * STRAIGHT
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, bend, WORLD))
	if hit.is_empty():
		flying = (flying + Vector3.DOWN * randf_range(0.35, 0.8)).normalized()
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(bend, bend + flying * FALLING, WORLD))
	if hit.is_empty() or (hit.normal as Vector3).length() < 0.5:
		return
	var out: Vector3 = hit.normal
	var at: Vector3 = hit.position
	# The flatter it comes in, the longer it gets.
	var along := flying.slide(out)
	var flat := along.length() > 0.05
	along = along.normalized() if flat else out.cross(Vector3.RIGHT if absf(out.y) > 0.9 else Vector3.UP).normalized().rotated(out, randf() * TAU)
	var stretch := clampf(1.0 / maxf(absf(flying.dot(out)), 0.01), 1.0, MOST_STRETCH)
	var wide := randf_range(0.26, 0.44) * (0.7 + 0.6 * amount) * (1.25 if straight else 0.8) / sqrt(stretch)
	var side := out.cross(along)
	# Nothing may hang over an edge.
	while not _fits(space, at, along * wide * stretch, side * wide, out):
		wide *= 0.6
		if wide < 0.06:
			return
	var splat := BulletEffects.add(owner, _splat)
	splat.global_transform = Transform3D(Basis(along * wide * stretch * 2.0, side * wide * 2.0, out), at + out * randf_range(0.005, 0.009))
	splat.set_instance_shader_parameter(&"seed", randf() * 50.0)
	splat.set_instance_shader_parameter(&"grown", 0.0)
	if absf(out.y) < 0.7:
		var down := Vector2(along.dot(Vector3.DOWN) / stretch, -side.dot(Vector3.DOWN))  # The picture has Y down.
		splat.set_instance_shader_parameter(&"down", down.normalized())
	splat.hide()
	var tween := splat.create_tween()
	tween.tween_interval(from.distance_to(at) / FLIGHT_SPEED)
	tween.tween_callback(splat.show)
	tween.tween_method(_set_value.bind(splat, &"grown"), 0.0, 0.5, 0.09)
	tween.tween_method(_set_value.bind(splat, &"grown"), 0.5, 1.0, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_method(_set_value.bind(splat, &"strength"), 1.0, 0.0, FADE).set_delay(STAY - FADE)
	tween.tween_callback(splat.queue_free)
	_splats = _splats.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not one.is_queued_for_deletion())
	if _splats.size() >= MOST_SPLATS:
		_splats.pop_front().queue_free()
	_splats.append(splat)


## Whether there is wall or floor under every side of it.
static func _fits(space: PhysicsDirectSpaceState3D, at: Vector3, along: Vector3, side: Vector3, out: Vector3) -> bool:
	for corner: Vector2 in [Vector2(0.95, 0), Vector2(-0.8, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
		var there := at + along * corner.x + side * corner.y
		# Inside something else counts, since nobody sees it there.
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(there + out * 0.03, there - out * 0.05, WORLD)).is_empty():
			var inside := PhysicsPointQueryParameters3D.new()
			inside.position = there + out * 0.03
			inside.collision_mask = WORLD
			if space.intersect_point(inside, 1).is_empty():
				return false
	return true


static func _set_value(value: float, effect: MeshInstance3D, title: StringName) -> void:
	effect.set_instance_shader_parameter(title, value)


## All drops in one mesh: eight flat faces each, with their number in UV.
static func _new_drops() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in DROPS:
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					var points: Array[Vector3] = [Vector3(x, 0, 0), Vector3(0, y, 0), Vector3(0, 0, z)]
					if x * y * z > 0.0:  # So that every face looks outward.
						points.reverse()
					for point: Vector3 in points:
						tool.set_normal(Vector3(x, y, z).normalized())
						tool.set_uv(Vector2(i, 0))
						tool.add_vertex(point)
	var material := ShaderMaterial.new()
	material.shader = preload("res://weapons/effects/blood_drops.gdshader")
	tool.set_material(material)
	var mesh := tool.commit()
	mesh.custom_aabb = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)  # The shader moves them.
	return mesh
