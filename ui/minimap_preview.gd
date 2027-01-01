class_name MinimapPreview
extends Control
## The minimap of the settings as it looks in the game, in a made-up round: you run in
## circles, sometimes fast, with two teammates and a place to go to, and an enemy
## fires now and then. It sits in the corner that was picked.

const HIGH: float = 344.0
const EDGE: float = 12.0
## Seconds to run around once, and how far from the middle of the map.
const ROUND: float = 14.0
const RADIUS: float = 13.0
## For this part of each round you are fast.
const FAST: Vector2 = Vector2(0.45, 0.8)
const FIRES_EVERY: float = 3.0
const SKY: Color = Color(0.60, 0.65, 0.72)
const FLOOR: Color = Color(0.40, 0.44, 0.50)

var view: MapView = MapView.new()
var _time: float = 0.0
var _fast: float = 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	view.other_floor = Minimap.TUNING.other_floor


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if view.picture == null:
		view.picture = MapPicture.of(Maps.scene_of(Net.map))
		if view.picture == null:
			view.picture = MapPicture.of(Maps.scene_of(0))
	_time += delta
	view.visible = GameSettings.is_on(GameSettings.MINIMAP)
	if view.picture == null or not view.visible:
		return
	var side := GameSettings.value(GameSettings.MINIMAP_SIZE)
	var free := size - Vector2.ONE * (side + EDGE * 2.0)
	var corner := GameSettings.choice(GameSettings.MINIMAP_CORNER) as Minimap.Corner
	view.size = Vector2.ONE * side
	view.position = Vector2.ONE * EDGE + free * Vector2(1.0 if corner in [Minimap.Corner.TOP_RIGHT, Minimap.Corner.BOTTOM_RIGHT] else 0.0,
			1.0 if corner in [Minimap.Corner.BOTTOM_LEFT, Minimap.Corner.BOTTOM_RIGHT] else 0.0)
	Minimap.take_settings(view)
	var lap := fposmod(_time / ROUND, 1.0)
	_fast = Minimap.zoom_out(_fast, Minimap.TUNING.fast_full if lap > FAST.x and lap < FAST.y else 0.0, delta)
	view.meters = GameSettings.value(GameSettings.MINIMAP_ZOOM) * lerpf(1.0, Minimap.TUNING.fast_zoom, _fast)
	var at := _on_circle(lap, RADIUS)
	# Runs clockwise and looks that way.
	var yaw := -TAU * lap - PI * 0.5
	view.middle = at
	view.turn = yaw if GameSettings.choice(GameSettings.MINIMAP_TURNING) == Minimap.Turning.WITH_YOU else 0.0
	view.things = _things(at, yaw, lap)
	view.show_now(delta)


func _things(at: Vector3, yaw: float, lap: float) -> Array[MapView.Thing]:
	var mate := MatchRules.TEAM_COLORS[2].lightened(0.3)
	var all: Array[MapView.Thing] = [
		MapView.Thing.new(MapView.Icon.LETTER, _on_circle(0.1, 9.0), Color.WHITE, 0.0, "A"),
		MapView.Thing.new(MapView.Icon.FLAG, _on_circle(0.6, 60.0), MatchRules.TEAM_COLORS[1].lightened(0.3)),
		MapView.Thing.new(MapView.Icon.MATE, _on_circle(lap + 0.07, RADIUS + 5.0), mate, yaw - 0.5, "Ann"),
		MapView.Thing.new(MapView.Icon.MATE, _on_circle(0.35 + 0.02 * sin(_time), 7.0) + Vector3.UP * 4.0, mate, _time * 0.6, "Ben"),
	]
	var left := Minimap.TUNING.fired_time - fposmod(_time, FIRES_EVERY)
	if left > 0.0:
		all.append(MapView.Thing.new(MapView.Icon.ENEMY, _on_circle(lap + 0.2, RADIUS + 4.0), Color(Minimap.ENEMY, minf(1.0, left / Minimap.TUNING.fired_fade))))
	all.append(MapView.Thing.new(MapView.Icon.YOU, at, Color.WHITE, yaw))
	return all


## Clockwise from the north.
func _on_circle(lap: float, radius: float) -> Vector3:
	var middle := view.picture.area.get_center()
	return Vector3(middle.x + sin(TAU * lap) * radius, 0.0, middle.y - cos(TAU * lap) * radius)


func _draw() -> void:
	var horizon := size.y * 0.62
	draw_rect(Rect2(0.0, 0.0, size.x, horizon), SKY)
	draw_rect(Rect2(0.0, horizon, size.x, size.y - horizon), FLOOR)
