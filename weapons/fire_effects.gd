class_name FireEffects
## The fire of the grimoire. Visual only. For fire that keeps burning see Flame.

const BOLT_TIME: float = 0.42
const SPLASH_TIME: float = 0.30
const SPLASH_SIZE: float = 3.4  # Times the flame in the hand.

static var _bolt: Mesh
static var _flame: PackedScene = preload("res://weapons/effects/hand_flame.tscn")


## A bolt that hits at once, from the casting hand. splash: it hit something.
static func bolt(parent: Node3D, from: Vector3, to: Vector3, splash: bool = true) -> void:
	var length := from.distance_to(to)
	if length > 0.05:
		var made := BulletEffects.add(parent, bolt_mesh())
		var way := (to - from) / length
		made.look_at_from_position(from, to, Vector3.RIGHT if absf(way.y) > 0.99 else Vector3.UP)
		made.scale = Vector3(1.0, 1.0, length)
		made.set_instance_shader_parameter(&"seed", randf())
		_let_age(made, BOLT_TIME)
	if splash:
		_splash(parent, to)


## One square with its material, shared by all bolts.
static func bolt_mesh() -> Mesh:
	if _bolt == null:
		var quad := QuadMesh.new()
		quad.subdivide_depth = 12
		quad.material = preload("res://weapons/effects/fire_bolt.tres")
		# The shader spreads it from the origin to -Z.
		quad.custom_aabb = AABB(Vector3(-0.4, -0.4, -1.0), Vector3(0.8, 0.8, 1.0))
		_bolt = quad
	return _bolt


static func _splash(parent: Node3D, at: Vector3) -> void:
	var sparks := BulletEffects.burst(parent, at, 0.9)
	sparks.set_instance_shader_parameter(&"spark_color", Color(1.0, 0.55, 0.16))
	sparks.set_instance_shader_parameter(&"dust_color", Color(0.12, 0.08, 0.06))
	sparks.set_instance_shader_parameter(&"dust", 0.35)
	_let_age(sparks, SPLASH_TIME)
	var fire: Flame = _flame.instantiate()
	fire.top_level = true
	fire.material_override = preload("res://weapons/effects/flame_world.tres")
	parent.add_child(fire)
	fire.global_position = at
	fire.scale = Vector3.ONE * SPLASH_SIZE
	var tween := fire.create_tween()
	tween.tween_property(fire, ^"strength", 0.0, SPLASH_TIME * 1.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(fire.queue_free)


static func _let_age(effect: MeshInstance3D, seconds: float) -> void:
	var tween := effect.create_tween()
	tween.tween_method(func(age: float) -> void: effect.set_instance_shader_parameter(&"age", age), 0.0, 1.0, seconds)
	tween.tween_callback(effect.queue_free)
