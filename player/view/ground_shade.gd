class_name GroundShade
extends Decal
## The soft dark spot under a body. The sun only draws shadows where it shines,
## so this keeps people on the ground in the shade and indoors too. It gets
## fainter the higher they are. Only on the map, never on people or guns.

const WIDE: float = 1.25
## From this far above the feet to this far below them, in meters.
const REACH: Vector2 = Vector2(0.35, 1.6)
const DARK: float = 0.62

static var _spot: GradientTexture2D


func _init() -> void:
	if _spot == null:
		var fade := Gradient.new()
		fade.offsets = [0.0, 0.3, 0.65, 1.0]
		fade.colors = [Color(0, 0, 0, 1.0), Color(0, 0, 0, 0.72), Color(0, 0, 0, 0.2), Color(0, 0, 0, 0.0)]
		_spot = GradientTexture2D.new()
		_spot.gradient = fade
		_spot.fill = GradientTexture2D.FILL_RADIAL
		_spot.fill_from = Vector2(0.5, 0.5)
		_spot.fill_to = Vector2(1.0, 0.5)
		_spot.width = 64
		_spot.height = 64
	texture_albedo = _spot
	modulate = Color(1, 1, 1, DARK)
	size = Vector3(WIDE, REACH.x + REACH.y, WIDE)
	position.y = (REACH.x - REACH.y) * 0.5
	upper_fade = 0.02
	lower_fade = 1.0
	normal_fade = 0.5
	cull_mask = GrayboxBlock.LAYER
	distance_fade_enabled = true
	distance_fade_begin = 45.0
	distance_fade_length = 15.0
