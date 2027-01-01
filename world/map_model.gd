@tool
class_name MapModel
extends Node3D
## The look of a map: puts the materials on the model below it, by the names that
## the model's surfaces have. The solid part of a map is separate and not drawn.

const MATERIALS: String = "res://models/maps/materials/%s.tres"
## Wet floors mirror at most this many signs, the strongest. Each costs a little.
const MOST_MIRRORED: int = 40

## Off for what is far away.
@export var shadows: bool = true

## Kept here, because the shaders do not keep it alive.
static var _list: ImageTexture


func _ready() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		# The lamps skip this layer: their light on the map is worked out ahead of time.
		part.layers = GrayboxBlock.LAYER
		if not shadows:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i: int in part.mesh.get_surface_count():
			var name_of := part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i, load(MATERIALS % name_of) as Material)
	var glows := get_parent().get_node_or_null(^"Glows") as MapGlows
	if glows:
		_mirror(glows)


## Tells wet.gdshaderinc where the signs are: place and strength in the first row of
## a picture, colour in the second.
static func _mirror(glows: MapGlows) -> void:
	var order: Array = range(mini(glows.spots.size(), glows.colors.size()))
	order.sort_custom(func(a: int, b: int) -> bool: return glows.colors[a].a > glows.colors[b].a or (glows.colors[a].a == glows.colors[b].a and a < b))
	order = order.slice(0, MOST_MIRRORED)
	RenderingServer.global_shader_parameter_set(&"glow_count", float(order.size()))
	if order.is_empty():
		return
	var list := Image.create_empty(order.size(), 2, false, Image.FORMAT_RGBAF)
	for i: int in order.size():
		var spot := glows.transform * glows.spots[order[i]]
		var color := glows.colors[order[i]].srgb_to_linear()
		list.set_pixel(i, 0, Color(spot.x, spot.y, spot.z, color.a))
		list.set_pixel(i, 1, color)
	_list = ImageTexture.create_from_image(list)
	RenderingServer.global_shader_parameter_set(&"glow_list", _list)
