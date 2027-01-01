class_name MapLight
extends Resource
## What art/bake_light.gd worked out for one map: how much light reaches every
## spot in it, where its rooms are and where the lamps hang.

@export var origin: Vector3
@export var size: Vector3
## Samples along x, y and z.
@export var count: Vector3i
## See light_volume.gdshaderinc. RGBE9995 and RGBA8.
@export var color: PackedByteArray
@export var side: PackedByteArray
## Middle of the underside of each lamp.
@export var lamps: PackedVector3Array
@export var rooms: Array[AABB]
## How high the topmost thing is over every spot, in half floats. Rain ends
## there. Only for maps where it can rain. Row by row along x, over the same
## ground as the samples.
@export var heights: PackedByteArray
@export var heights_count: Vector2i
## Edges that water drips from, and how far it falls there.
@export var drips: PackedVector3Array
@export var drip_falls: PackedFloat32Array
## The doors of washing machines in the map's model, looking out along Z, and the
## colour of the light in them.
@export var drums: Array[Transform3D]
@export var drum_colors: PackedColorArray
## Of the map and the mood it was made from. See fingerprint().
@export var made_from: int


func color_picture() -> ImageTexture3D:
	return _picture(color, Image.FORMAT_RGBE9995)


func side_picture() -> ImageTexture3D:
	return _picture(side, Image.FORMAT_RGBA8)


func heights_picture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(heights_count.x, heights_count.y, false, Image.FORMAT_RH, heights))


## Something is above this place, and keeps the rain off it.
func is_covered(place: Vector3) -> bool:
	if heights.is_empty():
		return false
	var at := Vector2i(((Vector2(place.x, place.z) - Vector2(origin.x, origin.z)) / Vector2(size.x, size.z) * Vector2(heights_count)).floor())
	if at.clamp(Vector2i.ZERO, heights_count - Vector2i.ONE) != at:
		return false
	return heights.decode_half((at.y * heights_count.x + at.x) * 2) > place.y + 0.3


func _picture(data: PackedByteArray, format: Image.Format) -> ImageTexture3D:
	var layers: Array[Image] = []
	var length := count.x * count.y * 4
	for z: int in count.z:
		layers.append(Image.create_from_data(count.x, count.y, false, format, data.slice(z * length, (z + 1) * length)))
	var picture := ImageTexture3D.new()
	picture.create(format, count.x, count.y, count.z, false, layers)
	return picture


## Changes when the shape or colour of the map changes, or its light.
static func fingerprint(map: Node, mood: MapMood) -> int:
	var parts := PackedStringArray()
	for block: Node in map.find_children("*", "StaticBody3D", true, false):
		if block is GrayboxBlock:
			parts.append("%s %s %s %s" % [_place(map, block), block.kind, block.size, block.color.to_html()])
		elif block is LaunchRamp:
			parts.append("%s %s %s %s %s %s" % [_place(map, block), block.width, block.height, block.lip_degrees, block.top, block.color.to_html()])
		elif block is SurfRamp:
			parts.append("%s %s %s %s %s" % [_place(map, block), block.line, block.side_width, block.side_height, block.color.to_html()])
		elif block is HullBlock:
			parts.append("%s %s" % [_place(map, block), block.points])
		elif block.get_script() == null:
			for part: Node in block.get_children():
				if part is CollisionShape3D and part.shape is ConcavePolygonShape3D:
					parts.append("%s %s" % [_place(map, block), part.shape.get_faces()])
	parts.sort()
	for value: Variant in [mood.zenith, mood.horizon, mood.below, mood.haze, mood.clouds, mood.cloud_color, mood.sun_glow,
			mood.sun_glow_strength, mood.sky_light, mood.sun_side, mood.sun_height, mood.sun_color, mood.sun_energy,
			mood.lamp_color, mood.lamp_energy]:
		parts.append(str(value))
	if mood.more_lamps:
		parts.append(str(mood.more_lamps))
	# Only where there are any, so that the other maps keep their number.
	var glows := MapGlows.of(map)
	if glows:
		parts.append("%.2v %s %s" % [glows.position, glows.spots, glows.colors])
		parts.append(str(mood.glow_energy))
	if mood.city_glow_strength > 0.0:
		parts.append("%s %s %s" % [mood.city_glow, mood.city_glow_strength, mood.city_glow_height])
	if mood.least_light > 0.0:
		parts.append("%s" % mood.least_light)
	return "\n".join(parts).hash()


## Works before the map is in the tree too.
static func _place(map: Node, block: Node3D) -> String:
	var place := block.transform
	var above := block.get_parent()
	while above and above != map:
		if above is Node3D:
			place = (above as Node3D).transform * place
		above = above.get_parent()
	return "%.2v %.2v %.2v" % [place.origin, place.basis.x, place.basis.z]
