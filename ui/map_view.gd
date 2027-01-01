class_name MapView
extends Control
## A part of a map from above with signs on it. The small map, the big one and the
## preview in the settings are all one of these. It knows nothing about the game:
## whoever owns it sets what it shows, and calls show_now().

enum Icon { YOU, MATE, ENEMY, RING, BALL, FLAG, LETTER, TAG, CROWN, BOMB, CARRIER }

const GROUND: Shader = preload("res://ui/minimap.gdshader")
## Half the size of each sign at a size of 1, on a screen 900 high.
const SIZES: Dictionary[int, float] = {
	Icon.YOU: 7.0, Icon.MATE: 5.5, Icon.ENEMY: 6.0, Icon.RING: 6.0, Icon.BALL: 4.5, Icon.FLAG: 6.5, Icon.LETTER: 6.5,
	Icon.TAG: 5.0, Icon.CROWN: 6.0, Icon.BOMB: 5.5, Icon.CARRIER: 9.5,
}
const NAME_LETTERS: float = 12.0
## Seconds until the picture of another floor is there.
const FADE: float = 0.18


## Something on the map.
class Thing:
	extends RefCounted
	var icon: Icon
	## Where its feet are.
	var place: Vector3
	var color: Color
	## Which way it looks, for those who do.
	var yaw: float = 0.0
	## A letter, or the name below it.
	var text: String = ""

	func _init(what: Icon, at: Vector3, shown: Color, looks: float = 0.0, words: String = "") -> void:
		icon = what
		place = at
		color = shown
		yaw = looks
		text = words


var picture: MapPicture:
	set(value):
		picture = value
		level = 0
		_fresh = 1.0
		_show_pictures(0, 0)
## The floor that is shown, see MapPicture.
var level: int = 0
## What is in the middle, and the height that the others are compared with.
var middle: Vector3 = Vector3.ZERO
var feet: float = 0.0
## From the left end to the right.
var meters: float = 50.0
## Clockwise, in radians. 0 has north, which is -Z, at the top.
var turn: float = 0.0
var is_round: bool = true
var opacity: float = 0.7
## Pixels for a unit on a screen 900 high, and the size of the signs besides that.
var unit: float = 1.0
var icon_size: float = 1.0
var names: bool = false
var other_floor: float = 2.5
## Drawn in this order.
var things: Array[Thing] = []

var _ground: ColorRect = ColorRect.new()
var _signs: Control = Control.new()
var _look: ShaderMaterial = ShaderMaterial.new()
var _fresh: float = 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look.shader = GROUND
	_ground.material = _look
	for part: Control in [_ground, _signs]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_signs.draw.connect(_draw_signs)


## Shows everything as it is set now.
func show_now(delta: float) -> void:
	if picture == null or size.x < 1.0:
		return
	_fresh = minf(1.0, _fresh + delta / FADE)
	var pixel := meters / size.x
	_look.set_shader_parameter(&"middle", picture.share_of(middle))
	_look.set_shader_parameter(&"across", Vector2(size.x * pixel, 0.0).rotated(-turn) / picture.area.size)
	_look.set_shader_parameter(&"down", Vector2(0.0, size.y * pixel).rotated(-turn) / picture.area.size)
	_look.set_shader_parameter(&"area", size)
	_look.set_shader_parameter(&"edge", 1.2 * unit)
	_look.set_shader_parameter(&"is_round", is_round)
	_look.set_shader_parameter(&"opacity", opacity)
	_look.set_shader_parameter(&"fresh", _fresh)
	_signs.queue_redraw()


## The floor for whoever has their feet at this height.
func follow_floor(height: float, in_air: bool) -> void:
	var wanted := picture.floor_at(height, level, in_air)
	if wanted != level:
		_show_pictures(level, wanted)
		level = wanted
		_fresh = 0.0


func _show_pictures(before: int, now: int) -> void:
	if picture:
		_look.set_shader_parameter(&"before", picture.pictures[before])
		_look.set_shader_parameter(&"now", picture.pictures[now])


## Where a place in the world is on this control, even if that is outside of it.
func spot_of(place: Vector3) -> Vector2:
	return size * 0.5 + Vector2(place.x - middle.x, place.z - middle.z).rotated(turn) * size.x / meters


## Brings a spot in so that there is this much room around it, straight towards the
## middle: on the edge it is still in the right direction.
func held_in(spot: Vector2, room: float) -> Vector2:
	var half := size * 0.5 - Vector2.ONE * room
	var way := spot - size * 0.5
	if is_round:
		return size * 0.5 + way.limit_length(half.x)
	var share := minf(1.0, minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001)))
	return size * 0.5 + way * share


## 1 for something clearly above, -1 for below and 0 for the same floor.
func floor_sign(place: Vector3) -> int:
	return int(signf(place.y - feet)) if absf(place.y - feet) > other_floor else 0


func half_of(icon: Icon) -> float:
	return SIZES[icon] * icon_size * unit


# --- Drawing ---

func _draw_signs() -> void:
	if picture == null:
		return
	for thing: Thing in things:
		_draw_thing(thing)


func _draw_thing(thing: Thing) -> void:
	var half := half_of(thing.icon)
	var spot := spot_of(thing.place)
	var at := held_in(spot, half + 2.0 * unit)
	var outside := not at.is_equal_approx(spot)
	if outside:
		# With room for the sign that points on.
		at = held_in(spot, half + 7.0 * unit)
		var way := (spot - at).normalized()
		MapIcons.shape(_signs, MapIcons.UP, at + way * (half + 3.5 * unit), 3.2 * unit, thing.color, way.angle() + PI * 0.5)
	match thing.icon:
		Icon.YOU, Icon.MATE:
			MapIcons.shape(_signs, MapIcons.ARROW, at, half, thing.color, turn - thing.yaw)
		Icon.ENEMY:
			MapIcons.shape(_signs, MapIcons.DIAMOND, at, half, thing.color)
		Icon.RING, Icon.CARRIER:
			MapIcons.ring(_signs, at, half, thing.color)
		Icon.BALL:
			MapIcons.dot(_signs, at, half, thing.color)
		Icon.FLAG:
			MapIcons.shape(_signs, MapIcons.FLAG, at, half, thing.color)
		Icon.LETTER:
			MapIcons.letter(_signs, at, half, thing.text, thing.color)
		Icon.TAG:
			MapIcons.shape(_signs, MapIcons.TAG, at, half, thing.color)
		Icon.CROWN:
			MapIcons.shape(_signs, MapIcons.CROWN, at, half, thing.color)
		Icon.BOMB:
			MapIcons.dot(_signs, at, half, thing.color)
			_signs.draw_circle(at, half * 0.42, Color(MapIcons.INK, thing.color.a), true, -1.0, true)
	var other := floor_sign(thing.place) if thing.icon not in [Icon.YOU, Icon.CARRIER] else 0
	if other:
		var beside := (half + 4.5 * unit) * (1.0 if at.x < size.x * 0.5 or not outside else -1.0)
		MapIcons.shape(_signs, MapIcons.UP, at + Vector2(beside, -other * half * 0.5), 3.4 * unit * maxf(1.0, icon_size * 0.8), Color(Color.WHITE, thing.color.a), 0.0 if other > 0 else PI)
	if names and thing.icon == Icon.MATE and thing.text:
		var letters := roundi(NAME_LETTERS * unit * clampf(icon_size, 0.9, 1.4))
		var wide := MapIcons.width(thing.text, letters) * 0.5 + 3.0 * unit
		var line := at.y + half + letters * 0.95
		if line > size.y - 3.0 * unit:
			line = at.y - half - letters * 0.35
		MapIcons.write(_signs, Vector2(clampf(at.x, minf(wide, size.x * 0.5), maxf(size.x - wide, size.x * 0.5)), line), thing.text, letters, Color(thing.color.lightened(0.4), 1.0))
