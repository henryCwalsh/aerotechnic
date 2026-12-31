class_name BulletEffects
## Tracers, impacts and explosions, shared by every weapon. Visual only.

const TRACER_TIME: float = 0.16
## Faint on purpose.
const TRACER_STRENGTH: float = 0.34
const TRACER_WIDTH: float = 0.009
## A tracer starts this far out, where the flash ends.
const TRACER_GAP: float = 0.7
const IMPACT_TIME: float = 0.32
const GUST_TIME: float = 0.7
const GUST_HEIGHT: float = 4.5
const RING_TIME: float = 0.55
const PUFFS: int = 9
const DUST_TIME: float = 1.4
const DUST_NEAR: float = 1.6
const MOST_DUSTS: int = 8
const DUST_FAR: float = 45.0
## By Surfaces.Kind.
const DUSTS: Array[Color] = [Color(0.80, 0.78, 0.75), Color(0.60, 0.61, 0.63), Color(0.72, 0.58, 0.42), Color(0.60, 0.60, 0.62)]
const MARK_TIME: float = 30.0
const MOST_MARKS: int = 120

## Every effect of a kind shares one mesh and one material. Making new ones for
## each bullet costs time in the middle of a fight.
static var _tracer: Mesh = shape(BoxMesh.new(), preload("res://weapons/effects/tracer.gdshader"))
static var _impact: Mesh = shape(QuadMesh.new(), preload("res://weapons/effects/impact.gdshader"))
static var _dust: Mesh = shape(QuadMesh.new(), preload("res://weapons/effects/dust.gdshader"))
static var _mark: Mesh = shape(QuadMesh.new(), preload("res://weapons/effects/bullet_mark.gdshader"))
static var _fireball: Mesh = shape(SphereMesh.new(), preload("res://weapons/effects/fireball.gdshader"))
static var _gust: Mesh = shape(_tube(), preload("res://weapons/effects/updraft.gdshader"))
static var _ring: Mesh = shape(_flat(), preload("res://weapons/effects/ring.gdshader"))
static var _dusts: Array[MeshInstance3D] = []
static var _marks: Array[MeshInstance3D] = []


static func show(parent: Node3D, muzzle: Vector3, shot: ShotResult, silent: bool = false) -> void:
	var length := muzzle.distance_to(shot.to) - TRACER_GAP
	if length > 0.5 and GameSettings.is_on(GameSettings.BULLET_TRAILS):
		_show_tracer(parent, muzzle.move_toward(shot.to, TRACER_GAP), shot.to)
	var kind := _surface(parent, shot)
	if not silent:
		WorldSounds.bullet(muzzle, shot, kind)
	if shot.damage > 0.0:
		BloodEffects.spray(parent, shot.to, shot.to - shot.from, shot.damage, shot.headshot)
	if shot.hit_something and GameSettings.is_on(GameSettings.IMPACTS):
		_show_impact(parent, muzzle, shot, kind)


## A ball of fire that grows to radius, so you can see how far it reached.
static func explode(parent: Node3D, center: Vector3, radius: float, seconds: float) -> void:
	CameraFeel.blast(parent, center, clampf(radius / 4.0, 0.4, 1.0))
	var fire := add(parent, _fireball)
	fire.set_instance_shader_parameter(&"seed", randf() * 50.0)
	fire.global_position = center
	fire.scale = Vector3.ONE * 0.5
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 6.0
	light.omni_range = radius * 2.5
	light.light_volumetric_fog_energy = 0.0  # Short lights leave trails in it.
	light.top_level = true
	fire.add_child(light)
	light.global_position = center
	var tween := fire.create_tween().set_parallel()
	tween.tween_property(fire, ^"scale", Vector3.ONE * radius * 2.0, seconds * 0.7) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_method(_set_value.bind(fire, &"age"), 0.0, 1.0, seconds)
	tween.tween_property(light, ^"light_energy", 0.0, seconds * 0.6)
	tween.chain().tween_callback(fire.queue_free)


## Wind rushing up from the floor around feet.
static func updraft(parent: Node3D, feet: Vector3) -> void:
	var gust := add(parent, _gust)
	gust.set_instance_shader_parameter(&"seed", randf() * 10.0)
	gust.global_position = feet + Vector3.UP * GUST_HEIGHT * 0.5
	var tween := gust.create_tween()
	tween.tween_method(_set_value.bind(gust, &"age"), 0.0, 1.0, GUST_TIME)
	tween.tween_callback(gust.queue_free)


## A ring that runs along the floor out to radius. strength from 0 to 1 is how
## bright it is; from half on, dust is thrown up along it.
static func shockwave(parent: Node3D, center: Vector3, radius: float, strength: float) -> void:
	var ring := add(parent, _ring)
	ring.set_instance_shader_parameter(&"seed", randf() * 10.0)
	ring.set_instance_shader_parameter(&"strength", strength)
	ring.global_position = center + Vector3.UP * 0.06
	ring.scale = Vector3(radius, 1.0, radius)
	var tween := ring.create_tween()
	tween.tween_method(_set_value.bind(ring, &"age"), 0.0, 1.0, RING_TIME * (0.6 + 0.4 * strength))
	tween.tween_callback(ring.queue_free)
	if strength < 0.5:
		return
	for i: int in PUFFS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + randf() * 0.6) / PUFFS)
		var puff := add(parent, _impact)
		puff.set_instance_shader_parameter(&"seed", randf() * 10.0)
		puff.set_instance_shader_parameter(&"spark_color", Color(0.40, 0.38, 0.35))
		puff.set_instance_shader_parameter(&"dust_color", Color(0.78, 0.74, 0.66))
		puff.set_instance_shader_parameter(&"dust", 0.85 * strength)
		var from := center + way * radius * 0.15 + Vector3.UP * 0.2
		puff.global_position = from
		puff.scale = Vector3.ONE * randf_range(1.6, 2.4)
		var fly := puff.create_tween().set_parallel()
		fly.tween_property(puff, ^"global_position", from + way * radius * 0.6 + Vector3.UP * randf_range(0.2, 0.7), RING_TIME) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		fly.tween_method(_set_value.bind(puff, &"age"), 0.15, 1.0, RING_TIME * randf_range(0.9, 1.2))
		fly.chain().tween_callback(puff.queue_free)


## Sparks and dust for its owner to color and to let age from 0 to 1.
static func burst(parent: Node3D, at: Vector3, size: float) -> MeshInstance3D:
	var made := add(parent, _impact)
	made.global_position = at
	made.scale = Vector3.ONE * size
	made.set_instance_shader_parameter(&"seed", randf() * 10.0)
	return made


## A faint line that stays until its owner takes it away.
static func new_trail(parent: Node3D) -> MeshInstance3D:
	var trail := add(parent, _tracer)
	trail.set_instance_shader_parameter(&"strength", TRACER_STRENGTH)
	return trail


static func stretch_trail(trail: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var steep := absf((to - from).normalized().y) > 0.99
	trail.look_at_from_position((from + to) * 0.5, to, Vector3.RIGHT if steep else Vector3.UP)
	trail.scale = Vector3(TRACER_WIDTH, TRACER_WIDTH, from.distance_to(to))


static func _show_tracer(parent: Node3D, from: Vector3, to: Vector3) -> void:
	var tracer := new_trail(parent)
	stretch_trail(tracer, from, to)
	var fade := tracer.create_tween()
	fade.tween_method(_set_value.bind(tracer, &"strength"), TRACER_STRENGTH, 0.0, TRACER_TIME) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	fade.tween_callback(tracer.queue_free)


static func _show_impact(parent: Node3D, muzzle: Vector3, shot: ShotResult, kind: Surfaces.Kind) -> void:
	var out := shot.normal if shot.normal.length() > 0.5 else (muzzle - shot.to).normalized()
	var spark := Color(1.0, 0.80, 0.45)
	var dust := Color(0.62, 0.62, 0.64)
	var size := 0.75
	# Whatever hits your own body is right in front of the camera.
	var camera := parent.get_viewport().get_camera_3d()
	var away := camera.global_position.distance_to(shot.to) if camera else INF
	if away < 1.0 and (shot.damage > 0.0 or shot.blocked):
		return
	if shot.damage > 0.0:
		if GameSettings.is_on(GameSettings.BLOOD):
			spark = Color(0.62, 0.03, 0.03)
			dust = Color(0.36, 0.02, 0.02)
			size = 0.55
	elif shot.blocked:
		spark = Color(0.80, 0.92, 1.0)
		size = 1.1
	else:
		_leave_mark(parent, shot.to, out)
		dust = DUSTS[kind]
		if kind == Surfaces.Kind.METAL:
			size = 0.95  # Longer sparks.
		elif kind == Surfaces.Kind.WOOD:
			spark = Color(0.78, 0.58, 0.36)  # Splinters.
		_leave_dust(parent, shot.to + out * 0.12, dust)
	var impact := add(parent, _impact)
	impact.global_position = shot.to + out * 0.06
	impact.scale = Vector3.ONE * size * clampf(away, 0.25, 1.0)  # Up close it would hide the wall.
	impact.set_instance_shader_parameter(&"seed", randf() * 10.0)
	impact.set_instance_shader_parameter(&"spark_color", spark)
	impact.set_instance_shader_parameter(&"dust_color", dust)
	impact.set_instance_shader_parameter(&"dust", 0.0 if shot.blocked else 0.55)
	var tween := impact.create_tween()
	tween.tween_method(_set_value.bind(impact, &"age"), 0.0, 1.0, IMPACT_TIME)
	tween.tween_callback(impact.queue_free)


## The surface a bullet hit. Concrete if it hit no part of the map.
static func _surface(parent: Node3D, shot: ShotResult) -> Surfaces.Kind:
	if not shot.hit_something or shot.damage > 0.0 or shot.blocked or not parent.is_inside_tree():
		return Surfaces.Kind.CONCRETE
	var way := (shot.to - shot.from).normalized() * 0.15
	var hit := parent.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(shot.to - way, shot.to + way, Projectiles.WORLD_MASK))
	return Surfaces.kind_at(hit.collider) if hit else Surfaces.Kind.CONCRETE


static func _leave_dust(parent: Node3D, at: Vector3, color: Color) -> void:
	var camera := parent.get_viewport().get_camera_3d()
	if camera == null:
		return
	# Right in front of your eyes, or many at once, it would be a white wall.
	var away := camera.global_position.distance_to(at)
	_dusts = _dusts.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not one.is_queued_for_deletion())
	if away < DUST_NEAR or away > DUST_FAR:
		return
	if _dusts.size() >= MOST_DUSTS:
		_dusts.pop_front().queue_free()
	var dust := add(parent, _dust)
	_dusts.append(dust)
	dust.set_instance_shader_parameter(&"strength", smoothstep(DUST_NEAR, DUST_NEAR * 3.0, away))
	dust.global_position = at
	dust.scale = Vector3.ONE * randf_range(0.5, 0.75)
	dust.set_instance_shader_parameter(&"seed", randf() * 50.0)
	dust.set_instance_shader_parameter(&"dust_color", color)
	var tween := dust.create_tween()
	tween.tween_method(_set_value.bind(dust, &"age"), 0.0, 1.0, DUST_TIME)
	tween.tween_callback(dust.queue_free)


static func _leave_mark(parent: Node3D, at: Vector3, out: Vector3) -> void:
	# The wall keeps it, not the gun.
	var scene := parent.get_tree().current_scene
	var mark := add(scene if scene else parent, _mark)
	mark.look_at_from_position(at + out * 0.004, at - out, Vector3.RIGHT if absf(out.y) > 0.99 else Vector3.UP)
	mark.scale = Vector3.ONE * randf_range(0.20, 0.28)
	mark.set_instance_shader_parameter(&"seed", randf() * 50.0)
	var tween := mark.create_tween()
	tween.tween_method(_set_value.bind(mark, &"strength"), 1.0, 0.0, 1.5).set_delay(MARK_TIME - 1.5)
	tween.tween_callback(mark.queue_free)
	_marks = _marks.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not one.is_queued_for_deletion())
	if _marks.size() >= MOST_MARKS:
		_marks.pop_front().queue_free()
	_marks.append(mark)


static func _set_value(value: float, effect: MeshInstance3D, title: StringName) -> void:
	effect.set_instance_shader_parameter(title, value)


static func _tube() -> CylinderMesh:
	var tube := CylinderMesh.new()
	tube.height = GUST_HEIGHT
	tube.top_radius = 1.5
	tube.bottom_radius = 0.9
	tube.cap_top = false
	tube.cap_bottom = false
	return tube


## From -1 to 1, lying on the floor.
static func _flat() -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	return plane


## A mesh that is drawn with one of the effect shaders.
static func shape(mesh: PrimitiveMesh, shader: Shader) -> Mesh:
	var material := ShaderMaterial.new()
	material.shader = shader
	mesh.material = material
	return mesh


## Puts one effect into the world.
static func add(parent: Node, mesh: Mesh) -> MeshInstance3D:
	var effect := MeshInstance3D.new()
	effect.mesh = mesh
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.top_level = true
	parent.add_child(effect)
	return effect
