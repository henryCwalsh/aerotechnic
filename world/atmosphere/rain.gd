class_name Rain
extends Node3D
## Rain around the camera: streaks, splashes where they land and drips from
## edges. The graphics card works out where every drop is, so it costs the
## processor nothing. Under a roof there is none. Thin enough to hide nobody,
## and the same on every quality.

## Not one that the reflections of guns look at.
const LAYER: int = 1 << 2
const STREAKS: int = 12000
const SPLASHES: int = 2600
## Around the camera, in metres.
const STREAK_SPACE: Vector3 = Vector3(24.0, 14.0, 24.0)
const SPLASH_SPACE: Vector3 = Vector3(20.0, 0.0, 20.0)


func set_up(mood: MapMood, light: MapLight) -> void:
	top_level = true
	var heights := light.heights_picture()
	_add(preload("res://world/atmosphere/rain.gdshader"), heights, roundi(STREAKS * mood.rain), STREAK_SPACE)
	_add(preload("res://world/atmosphere/splash.gdshader"), heights, roundi(SPLASHES * mood.rain), SPLASH_SPACE)
	if light.drips.is_empty():
		return
	var drips := _add(preload("res://world/atmosphere/drip.gdshader"), heights, light.drips.size(), Vector3.ZERO)
	for i: int in light.drips.size():
		drips.set_instance_transform(i, Transform3D(Basis.IDENTITY, light.drips[i]))
		drips.set_instance_custom_data(i, Color(light.drip_falls[i], fposmod(i * 0.618034, 1.0), 0.0))


## The shaders place the corners themselves, by the number of the piece.
func _add(shader: Shader, heights: Texture2D, count: int, space: Vector3) -> MultiMesh:
	var look := ShaderMaterial.new()
	look.shader = shader
	look.set_shader_parameter(&"heights", heights)
	look.set_shader_parameter(&"space", space)
	var quad := QuadMesh.new()
	quad.material = look
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = space == Vector3.ZERO
	many.mesh = quad
	many.instance_count = count
	many.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.layers = LAYER
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	return many
