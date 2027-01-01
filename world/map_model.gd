@tool
class_name MapModel
extends Node3D
## The look of a map: puts the materials on the model below it, by the names that
## the model's surfaces have. The solid part of a map is separate and not drawn.

const MATERIALS: String = "res://models/maps/materials/%s.tres"
## Wet floors mirror at most this many signs, the strongest. Each costs a little.
const MOST_MIRRORED: int = 40
## Parts named Clutter: goods, clips, hinges. They show up to this far from the middle of
## a part, throw no shadow, and are on visual layer 11, so that a mirror can leave them
## out. From there on the part named Far takes over, with a few plain boxes. What is
## named Beyond is out of reach, on the roofs around, and throws no shadow either. Nor
## does Flat: signs, lamps, and what is painted on the street.
const CLUTTER_LAYER: int = 1 << 10
const CLUTTER_RANGE: float = 28.0

## Off for what is far away.
@export var shadows: bool = true

## Kept here, because the shaders do not keep it alive.
static var _list: ImageTexture


func _ready() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		# The lamps skip this layer: their light on the map is worked out ahead of time.
		part.layers = GrayboxBlock.LAYER if shadows else GrayboxBlock.LAYER | FloorMirror.MODEL_LAYER
		if not shadows or part.name.begins_with("Beyond") or part.name.begins_with("Flat"):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i: int in part.mesh.get_surface_count():
			var name_of := part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i, load(MATERIALS % name_of) as Material)
		if part.name.begins_with("Clutter"):
			_show_near(part, part.get_parent().get_node_or_null(NodePath(part.name.replace("Clutter", "Far"))) as MeshInstance3D)
	var glows := get_parent().get_node_or_null(^"Glows") as MapGlows
	if glows:
		_mirror(glows)


static func _show_near(near: MeshInstance3D, far: MeshInstance3D) -> void:
	near.layers = CLUTTER_LAYER
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.visibility_range_end = CLUTTER_RANGE
	if far == null:
		return
	# The range counts from the middle of the bounds. With the same bounds both change
	# at the same moment.
	near.custom_aabb = near.mesh.get_aabb().merge(far.mesh.get_aabb())
	far.custom_aabb = near.custom_aabb
	far.visibility_range_begin = CLUTTER_RANGE
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
