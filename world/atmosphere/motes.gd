class_name Motes
extends GPUParticles3D
## Dust that hangs in the air around the camera and shows up in the light. Small
## and faint, and none right in front of the eye.

const REACH: Vector3 = Vector3(9.0, 4.0, 9.0)


func set_up(mood: MapMood) -> void:
	amount = maxi(mood.motes, 1)
	visible = mood.motes > 0
	lifetime = 9.0
	preprocess = 9.0
	local_coords = false
	fixed_fps = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(-REACH * 1.5, REACH * 3.0)
	top_level = true
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = REACH
	way.direction = Vector3(1.0, 0.1, 0.4)
	way.spread = 60.0
	way.initial_velocity_min = 0.03
	way.initial_velocity_max = 0.16
	way.gravity = Vector3(0.0, -0.01, 0.0)
	way.scale_min = 0.5
	way.scale_max = 1.4
	process_material = way
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.012
	var look := ShaderMaterial.new()
	look.shader = preload("res://world/atmosphere/mote.gdshader")
	look.set_shader_parameter(&"color", mood.mote_color)
	quad.material = look
	draw_pass_1 = quad


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_position = camera.global_position
