class_name Beams
extends RefCounted
## Light that hangs in the air of a map: shafts below its lamps and a coloured haze
## before its signs. Soft cards that turn to the eye, all in one draw call. The same
## on every quality, and so faint that a player behind one stays as easy to see.

## A glow that is nearly white or warm white is a lamp, and shines downwards.
const LAMP_COLORS: Array[Color] = [Color(0.75, 0.88, 1.0), Color(1.0, 0.75, 0.45)]
## Shafts end over the heads of whoever walks below.
const SHORTEST: float = 1.7
const LONGEST: float = 5.5


static func make(mood: MapMood, light: MapLight, glows: MapGlows) -> MultiMeshInstance3D:
	var spots: Array[Vector3] = []
	var colors: Array[Color] = []
	# Width, height and whether it is a shaft.
	var shapes: Array[Color] = []
	for spot: Vector3 in light.lamps:
		spots.append(spot + Vector3.DOWN * 0.1)
		colors.append(mood.lamp_color)
		shapes.append(Color(2.6, SHORTEST, 1.0))
	if glows:
		for i: int in glows.spots.size():
			var color := glows.colors[i]
			var strong := sqrt(color.a)
			spots.append(glows.to_global(glows.spots[i]))
			colors.append(Color(color, 1.0))
			if LAMP_COLORS.any(func(one: Color) -> bool: return one.is_equal_approx(Color(color, 1.0))):
				var long := clampf(spots[-1].y * 0.6, SHORTEST, LONGEST)
				shapes.append(Color(long * 1.1 + 0.8, long, 1.0))
			else:
				shapes.append(Color(5.0 * strong, 4.6 * strong, 0.0))
	var look := ShaderMaterial.new()
	look.shader = preload("res://world/atmosphere/beam.gdshader")
	look.set_shader_parameter(&"strength", mood.beams)
	look.set_shader_parameter(&"grain", Surfaces.GRAIN)
	var quad := QuadMesh.new()
	quad.material = look
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = spots.size()
	for i: int in spots.size():
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
		many.set_instance_color(i, colors[i].srgb_to_linear())
		many.set_instance_custom_data(i, shapes[i])
	many.custom_aabb = AABB(light.origin, light.size).grow(6.0)
	var shown := MultiMeshInstance3D.new()
	shown.name = "Beams"
	shown.multimesh = many
	# Neither the wet street nor guns mirror them.
	shown.layers = Rain.LAYER
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.top_level = true
	return shown
