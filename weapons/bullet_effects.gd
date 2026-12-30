class_name BulletEffects
## Tracers and impacts, shared by every gun. Visual only.

const TRACER_TIME: float = 0.07
## A tracer starts this far out, where the flash ends.
const TRACER_GAP: float = 0.7
const IMPACT_TIME: float = 0.4


static func show(parent: Node3D, muzzle: Vector3, shot: ShotResult) -> void:
	var length := muzzle.distance_to(shot.to) - TRACER_GAP
	if length > 0.5:
		var start := muzzle.move_toward(shot.to, TRACER_GAP)
		var box := BoxMesh.new()
		box.size = Vector3(0.012, 0.012, length)
		var tracer := _add(parent, box, Color(1.0, 0.93, 0.75), TRACER_TIME)
		var steep := absf((shot.to - muzzle).normalized().y) > 0.99
		tracer.look_at_from_position(
				(start + shot.to) * 0.5, shot.to, Vector3.RIGHT if steep else Vector3.UP)
	# Marks on your own body would sit right in front of the camera.
	var camera := parent.get_viewport().get_camera_3d()
	var in_your_face := camera != null and camera.global_position.distance_to(shot.to) < 1.0
	if shot.hit_something and not in_your_face:
		var color := Color(0.15, 0.15, 0.16)
		if shot.damage > 0.0:
			color = Color(0.9, 0.3, 0.2)
		elif shot.blocked:
			color = Color(0.6, 0.8, 0.95)
		var ball := SphereMesh.new()
		ball.radius = 0.05
		ball.height = 0.1
		_add(parent, ball, color, IMPACT_TIME).global_position = shot.to


static func _add(parent: Node3D, mesh: Mesh, color: Color, seconds: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var effect := MeshInstance3D.new()
	effect.mesh = mesh
	effect.material_override = material
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.top_level = true
	parent.add_child(effect)
	var fade := effect.create_tween()
	fade.tween_property(material, ^"albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fade.tween_callback(effect.queue_free)
	return effect
