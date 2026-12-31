class_name Surfaces
extends RefCounted
## What the plain blocks of a map are made of. The maps only give colours; this
## turns a colour into a surface, which decides how it looks and how it sounds.
## Free of Net and of the player, so tools and tests can use it.

enum Kind { CONCRETE, METAL, WOOD, MARKER }

const GRID: Shader = preload("res://world/graybox_grid.gdshader")
const GRAIN: Texture2D = preload("res://world/atmosphere/grain.png")
const GRAIN_NORMAL: Texture2D = preload("res://world/atmosphere/grain_normal.png")


## Yellow is where a grapple holds. Light blue is sheet metal, sand is timber and
## everything else is concrete.
static func kind_of(color: Color) -> Kind:
	if color.s < 0.09:
		return Kind.CONCRETE
	var hue := color.h * 360.0
	if hue > 40.0 and hue < 60.0 and color.s > 0.4:
		return Kind.MARKER
	if hue > 180.0 and hue < 212.0 and color.s > 0.2:
		return Kind.METAL
	if hue > 25.0 and hue < 45.0 and color.s > 0.25:
		return Kind.WOOD
	return Kind.CONCRETE


## The colour it is painted in. Quieter than the plan colours in the maps, so
## that players, grapple points and the core stand out.
static func paint(color: Color) -> Color:
	match kind_of(color):
		Kind.MARKER:
			return Color.from_hsv(0.125, 0.82, 0.84)
		Kind.METAL:
			return Color.from_hsv(color.h, color.s * 0.95, color.v * 0.66)
		Kind.WOOD:
			return Color.from_hsv(color.h, color.s * 0.95, color.v * 0.78)
	if color.s < 0.09:
		return Color.from_hsv(color.h, color.s, color.v * 0.92)
	return Color.from_hsv(color.h, minf(color.s * 1.15, 1.0), color.v * 0.72)


## box is the full size of a block, or zero for a shape without square edges.
static func material(color: Color, box: Vector3 = Vector3.ZERO) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = GRID
	made.set_shader_parameter(&"base_color", paint(color))
	made.set_shader_parameter(&"kind", kind_of(color))
	made.set_shader_parameter(&"half_size", box * 0.5)
	made.set_shader_parameter(&"grain", GRAIN)
	made.set_shader_parameter(&"grain_normal", GRAIN_NORMAL)
	return made


## What was hit or stepped on. Things that are no part of a map are concrete.
static func kind_at(thing: Object) -> Kind:
	return kind_of(thing.color) if thing is GrayboxBlock or thing is LaunchRamp or thing is SurfRamp or thing is HullBlock else Kind.CONCRETE
