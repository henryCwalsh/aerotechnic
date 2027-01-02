class_name Minimap
extends Control
## The small map in a corner, and the large one that opens and closes with its key.
## Shows you, your team, what the mode is about, and enemies for a moment after they
## fire a gun. It only reads the game. The pictures are made ahead of time, see
## art/minimap_pictures.gd, and everyone sets it up as they like, see MinimapPage.
## Everything is measured on a screen 900 high and grows with it.

const TUNING: MinimapTuning = preload("res://tuning/minimap.tres")
enum Corner { TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT }
enum Turning { WITH_YOU, NORTH_UP }
const SIDE: float = 28.0
## From the top or the bottom in each corner. Below the speed, above the heal with the
## points for the shop, and above the rounds and the bomb. At the top right it is the
## kill feed that makes room, see feed_from.
const ENDS: Dictionary[int, float] = {Corner.TOP_LEFT: 68.0, Corner.TOP_RIGHT: 26.0, Corner.BOTTOM_LEFT: 118.0, Corner.BOTTOM_RIGHT: 148.0}
## Half of the widest thing under the score. On a narrow screen the map gets smaller.
const SCORE_HALF: float = 312.0
const LEAST_SIDE: float = 110.0
## Seconds between looking for new players.
const LOOK_EVERY: float = 0.25
const ENEMY: Color = Color(1.0, 0.30, 0.24)
const MODE_ICONS: Dictionary[int, int] = {
	MatchHud.Glyph.RING: MapView.Icon.RING, MatchHud.Glyph.BALL: MapView.Icon.BALL, MatchHud.Glyph.FLAG: MapView.Icon.FLAG,
	MatchHud.Glyph.HILL: MapView.Icon.LETTER, MatchHud.Glyph.PLAYER: MapView.Icon.CARRIER, MatchHud.Glyph.SITE_A: MapView.Icon.LETTER,
	MatchHud.Glyph.SITE_B: MapView.Icon.LETTER, MatchHud.Glyph.BOMB: MapView.Icon.BOMB, MatchHud.Glyph.TAG: MapView.Icon.TAG,
	MatchHud.Glyph.CROWN: MapView.Icon.CROWN,
}
## MatchHud puts its markers this far above the place they are about.
const LIFTS: Dictionary[int, float] = {
	MatchHud.Glyph.RING: 0.0, MatchHud.Glyph.BALL: 0.8, MatchHud.Glyph.FLAG: 2.9, MatchHud.Glyph.HILL: 2.2, MatchHud.Glyph.PLAYER: 2.6,
	MatchHud.Glyph.SITE_A: 2.4, MatchHud.Glyph.SITE_B: 2.4, MatchHud.Glyph.BOMB: 0.9, MatchHud.Glyph.TAG: 1.5, MatchHud.Glyph.CROWN: 0.7,
}
## The large map: between the score and the abilities.
const LARGE: Rect2 = Rect2(0.0, 126.0, 0.0, 638.0)
const LARGE_HEAD: float = 34.0
const LARGE_EDGE: float = 12.0
const LARGE_ICONS: float = 1.3

## Where the small map is, on a screen 900 high, and empty while there is none. The
## markers of MatchHud stay out of it.
static var covers: Rect2 = Rect2()
## From here on down there is room for the kill feed, or 0 for its usual place.
static var feed_from: float = 0.0

@export var player: Player
@export var match_hud: MatchHud
@export var scoreboard: Scoreboard
@export var menu: MultiplayerMenu
@export var abilities: BuyScreen
@export var loadout_screen: LoadoutScreen
@export var debug: CanvasLayer

var small: MapView = MapView.new()
var large: MapView = MapView.new()
## The large map is open.
var opened: bool = false

var _plate: Control = Control.new()
var _picture: MapPicture
var _title: String = ""
## Whoever can fire, by instance id, to [node, seconds left that it shows].
var _fired: Dictionary[int, Array] = {}
var _look_in: float = 0.0
## 0 to 1: how far it has zoomed out for being fast.
var _fast: float = 0.0


func _ready() -> void:
	# After the players and the cameras have been moved.
	process_priority = 50
	var scene := owner.get_parent().scene_file_path.get_file().get_basename() if owner else ""
	_picture = MapPicture.of(scene)
	for i: int in Maps.ALL.size():
		if Maps.scene_of(i) == scene:
			_title = Maps.ALL[i].name
	add_child(small)
	add_child(_plate)
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate.draw.connect(_draw_plate)
	_plate.add_child(large)
	for view: MapView in [small, large]:
		view.picture = _picture
		view.other_floor = TUNING.other_floor
	small.hide()
	_plate.hide()


func _exit_tree() -> void:
	covers = Rect2()
	feed_from = 0.0


## Esc belongs to the large map while it is open, and to the menu after that.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _plate.visible and key and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE and _is_free():
		opened = false
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"open_map") and _is_free() and _picture:
		opened = not opened
		get_viewport().set_input_as_handled()


## The game is running and no other screen is open.
func _is_free() -> bool:
	return (Net.started and not Net.rejoining and not DeathReplay.playing and not menu.is_open() and not abilities.visible
			and not loadout_screen.visible)


func _process(delta: float) -> void:
	_watch_guns(delta)
	if not _is_free():
		opened = false
	var eyes := subject()
	var seen := eyes != null and _picture != null and not scoreboard.visible
	small.visible = seen and not opened and GameSettings.is_on(GameSettings.MINIMAP)
	_plate.visible = seen and opened
	_make_room()
	if eyes and _picture:
		# Both, also while hidden: the large one must open on the floor you are on.
		for view: MapView in [small, large]:
			view.feet = _place_of(eyes).y
			view.follow_floor(view.feet, not eyes.motor.data.grounded)
	if small.visible:
		small.things = things(eyes)
		_set_up_small(eyes, delta)
		small.show_now(delta)
	elif _plate.visible:
		large.things = things(eyes)
		_set_up_large()
		large.show_now(delta)
		_plate.queue_redraw()


## Whoever the map is about: you, or the teammate you watch while you are out. Null
## while there is nobody.
func subject() -> Player:
	if not Net.started or DeathReplay.playing or player.motor == null:
		return null
	if Spectator.active:
		return Net.match_.players.get(Spectator.watched)
	return player if player.health.is_alive() else null


# --- Where it is ---

func _make_room() -> void:
	var zoom := size.y / 900.0
	if not small.visible or zoom <= 0.0:
		covers = Rect2()
		feed_from = 0.0
		return
	var corner := GameSettings.choice(GameSettings.MINIMAP_CORNER) as Corner
	covers = place_in(corner, GameSettings.value(GameSettings.MINIMAP_SIZE), size / zoom)
	if corner == Corner.TOP_LEFT:
		if GameSettings.is_on(GameSettings.DEBUG_MENU):
			covers.position.x = _debug_end() / zoom + 12.0
		elif GameSettings.is_on(GameSettings.SHOW_FPS):
			covers.position.y += Hud.BELOW_FPS / zoom  # That one does not grow with the screen.
	feed_from = covers.end.y + 10.0 if corner == Corner.TOP_RIGHT else 0.0
	small.position = (covers.position * zoom).round()
	small.size = (covers.size * zoom).round()
	small.unit = zoom


## The small map on a screen of this size, both measured on one that is 900 high.
static func place_in(corner: Corner, side: float, area: Vector2) -> Rect2:
	var is_left := corner in [Corner.TOP_LEFT, Corner.BOTTOM_LEFT]
	var is_top := corner in [Corner.TOP_LEFT, Corner.TOP_RIGHT]
	if is_top:
		side = minf(side, maxf(LEAST_SIDE, area.x * 0.5 - SCORE_HALF - SIDE))
	return Rect2(SIDE if is_left else area.x - SIDE - side, ENDS[corner] if is_top else area.y - ENDS[corner] - side, side, side)


## Moves a marker of MatchHud out from under the small map.
static func clear_of(at: Vector2, middle: float) -> Vector2:
	if covers.has_area() and covers.grow(36.0).has_point(at):
		at.x = covers.end.x + 36.0 if covers.get_center().x < middle else covers.position.x - 36.0
	return at


## The right end of the debug menu, in pixels.
func _debug_end() -> float:
	var end := 0.0
	for part: Node in debug.get_children():
		if part is Control:
			end = maxf(end, (part as Control).get_global_rect().end.x)
	return end


# --- What it shows ---

func _set_up_small(eyes: Player, delta: float) -> void:
	take_settings(small)
	small.middle = _place_of(eyes)
	small.turn = eyes.input.yaw if GameSettings.choice(GameSettings.MINIMAP_TURNING) == Turning.WITH_YOU else 0.0
	var speed := MovementMotor.flatten(eyes.motor.data.velocity).length()
	_fast = zoom_out(_fast, speed, delta)
	small.meters = GameSettings.value(GameSettings.MINIMAP_ZOOM) * lerpf(1.0, TUNING.fast_zoom, _fast)


## How far it is zoomed out next, from 0 to 1.
static func zoom_out(now: float, speed: float, delta: float) -> float:
	var wanted := smoothstep(TUNING.fast_from, TUNING.fast_full, speed) if GameSettings.is_on(GameSettings.MINIMAP_FAST) else 0.0
	return lerpf(now, wanted, 1.0 - exp(-TUNING.fast_follow * delta))


## What is the same wherever a small map is drawn.
static func take_settings(view: MapView) -> void:
	view.is_round = GameSettings.choice(GameSettings.MINIMAP_SHAPE) == 0
	view.opacity = GameSettings.value(GameSettings.MINIMAP_OPACITY) / 100.0
	view.icon_size = GameSettings.value(GameSettings.MINIMAP_ICONS)
	view.names = GameSettings.is_on(GameSettings.MINIMAP_NAMES)


func _set_up_large() -> void:
	var zoom := size.y / 900.0
	var room := Vector2(size.x / zoom - SIDE * 2.0 - LARGE_EDGE * 2.0, LARGE.size.y - LARGE_HEAD - LARGE_EDGE)
	var area := _picture.area.size
	var wide := area * minf(room.x / area.x, room.y / area.y)
	large.size = (wide * zoom).round()
	large.position = Vector2((size.x - large.size.x) * 0.5, (LARGE.position.y + LARGE_HEAD) * zoom).round()
	large.unit = zoom
	large.icon_size = GameSettings.value(GameSettings.MINIMAP_ICONS) * LARGE_ICONS
	large.is_round = false
	large.opacity = 0.9
	large.names = true
	large.meters = area.x
	var middle := _picture.area.get_center()
	large.middle = Vector3(middle.x, 0.0, middle.y)


func _draw_plate() -> void:
	var zoom := size.y / 900.0
	var box := Rect2(large.position, large.size).grow(LARGE_EDGE * zoom)
	box.position.y -= (LARGE_HEAD - LARGE_EDGE) * zoom
	box.size.y += (LARGE_HEAD - LARGE_EDGE) * zoom
	_plate.draw_rect(box, Color(HealthBar.BACK, 0.72))
	_plate.draw_rect(box, Color(1, 1, 1, 0.22), false, 1.2 * zoom, true)
	var line := large.position.y - 11.0 * zoom
	var floors := _picture.floors.size()
	var right := "Floor %d of %d" % [large.level + 1, floors] if floors > 1 else ""
	_plate.draw_string(MenuStyle.title_font(), Vector2(large.position.x, line), _title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18.0 * zoom), Color.WHITE)
	_plate.draw_string(MenuStyle.PLAIN, Vector2(large.position.x, line), right, HORIZONTAL_ALIGNMENT_RIGHT, large.size.x, roundi(15.0 * zoom), Color(1, 1, 1, 0.7))


## Everything on the map right now for whoever looks at it, you last.
func things(eyes: Player) -> Array[MapView.Thing]:
	var all: Array[MapView.Thing] = []
	for goal: Array in match_hud.goals():
		var icon := MODE_ICONS[goal[1]] as MapView.Icon
		all.append(MapView.Thing.new(icon, (goal[0] as Vector3) + Vector3.DOWN * LIFTS[goal[1]], goal[2], 0.0, goal[3]))
	for one: Array in _fired.values():
		if one[1] > 0.0 and _is_enemy(one[0]):
			all.append(MapView.Thing.new(MapView.Icon.ENEMY, _place_of(one[0]), Color(ENEMY, minf(1.0, one[1] / TUNING.fired_fade))))
	if Net.is_online():
		for id: int in Net.match_.players:
			var other: Player = Net.match_.players[id]
			if other != eyes and is_mate(id) and other.health.is_alive():
				all.append(MapView.Thing.new(MapView.Icon.MATE, _place_of(other), MatchRules.TEAM_COLORS[Net.team_of(id)].lightened(0.3), other.input.yaw, Net.name_of(id)))
	all.append(MapView.Thing.new(MapView.Icon.YOU, _place_of(eyes), Color.WHITE, eyes.input.yaw))
	return all


## On your side, you included. Without teams everyone else is an enemy.
static func is_mate(id: int) -> bool:
	return Net.team_of(id) > 0 and Net.team_of(id) == Net.team_of(Net.match_.local_id)


## Where the feet are on this screen right now.
static func _place_of(one: Node3D) -> Vector3:
	var other := one as Player
	return other.previous_position.lerp(other.global_position, Engine.get_physics_interpolation_fraction()) if other else one.global_position


func _is_enemy(one: Node3D) -> bool:
	if one is ShootingDummy:
		return (one as ShootingDummy).health.is_alive()
	var id: Variant = Net.match_.players.find_key(one)
	return id != null and id != Net.match_.local_id and not is_mate(id) and (one as Player).health.is_alive()


# --- Who fired ---

## Hears the same signals as the sounds and the flashes do, which the host passes on
## for everyone.
func _watch_guns(delta: float) -> void:
	for key: int in _fired.keys():
		if is_instance_valid(_fired[key][0]):
			_fired[key][1] = maxf(0.0, _fired[key][1] - delta)
		else:
			_fired.erase(key)
	_look_in -= delta
	if _look_in > 0.0:
		return
	_look_in = LOOK_EVERY
	for other: Player in Net.match_.players.values():
		if other != player and not _fired.has(other.get_instance_id()):
			_hear(other)
	if not Net.is_online():
		for dummy: Node in get_tree().get_nodes_in_group(&"shooters"):
			if not _fired.has(dummy.get_instance_id()):
				_fired[dummy.get_instance_id()] = [dummy, 0.0]
				(dummy as ShootingDummy).fired.connect(_on_fired.bind(dummy.get_instance_id()))


func _hear(other: Player) -> void:
	var key := other.get_instance_id()
	_fired[key] = [other, 0.0]
	other.weapons.fired.connect(func(_shot: ShotResult) -> void: _on_fired(key))
	other.weapons.volley_fired.connect(func(_shots: Array[ShotResult]) -> void: _on_fired(key))
	other.weapons.flint_fired.connect(_on_fired.bind(key))
	# A bow, a throwing star and a spell make no noise that gives you away.
	other.weapons.projectile_launched.connect(func(kind: ProjectileData.Kind) -> void:
		if kind == ProjectileData.Kind.GRENADE:
			_on_fired(key))


func _on_fired(key: int) -> void:
	if _fired.has(key):
		_fired[key][1] = TUNING.fired_time
