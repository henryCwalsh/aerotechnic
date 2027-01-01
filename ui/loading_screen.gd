class_name LoadingScreen
extends CanvasLayer
## Covers the change from one map to another, and the start of the game. A still of
## the next map with a slanted edge slides over the screen, and off the new map
## once that runs smoothly. The map loads on another thread meanwhile, so this keeps
## moving and the connection to the others stays alive.

## The map is there, but its first pictures are still to come.
signal map_opened
signal finished

## Above everything else.
const LAYER: int = 120
## The stills, named after the scenes. Made by art/loading_shots.gd and
## art/loading_grade.py. A map without one gets a dark plate.
const STILL: String = "res://ui/loading/%s.webp"
const BACK: Color = Color(0.012, 0.012, 0.015)
## Laid out for a window this big, as the menu.
const LAYOUT: Vector2 = Vector2(1600, 900)
const LEFT: float = 110.0
const BAR_TOP: float = 800.0
const BAR_HIGH: float = 8.0
## Seconds for the plate to slide in and out.
const IN_TIME: float = 0.3
const OUT_TIME: float = 0.42
## Seconds before it may slide out, or nobody would see the still.
const LEAST_TIME: float = 1.8
## How full the bar is when only the first pictures of the map are missing.
const LOADED: float = 0.85
## New maps stutter at first. This many quick pictures in a row end that, or
## this many seconds.
const SMOOTH_FRAMES: int = 4
const SMOOTH_MSEC: int = 50
const SETTLE_TIME: float = 2.0

## Changes maps at once, without a picture. Automatic tests have no screen.
var at_once: bool = DisplayServer.get_name() == "headless"

var _board: Board
## Kept, so that the same map again takes no time.
var _map: PackedScene
## Counts what was asked for, so only the newest gets opened.
var _asked: int = 0


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_board = Board.new()
	add_child(_board)
	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


## Takes the old map away and opens this one. title is in big letters, with
## what is played there above it.
func open(path: String, title: String, above: String = "") -> void:
	_asked += 1
	if at_once:
		get_tree().change_scene_to_file(path)
		return
	var mine := _asked
	_cover(path, title, above)
	_close_old_map()
	var opened := await _load(path, mine)
	while mine == _asked and _board.cover < 1.0:
		await get_tree().process_frame
	if mine != _asked:
		return  # Somewhere else by now.
	if opened == null:
		hide()
		push_error("Could not load %s" % path)
		return
	_map = opened
	_board.goal = LOADED
	# So that the bar is seen there, since the next step holds everything up.
	await get_tree().process_frame
	if mine != _asked:
		return
	get_tree().change_scene_to_packed(opened)
	map_opened.emit()
	await _settle()
	while mine == _asked and (_board.age < LEAST_TIME or _board.filled < 0.995):
		_board.goal = 1.0
		await get_tree().process_frame
	if mine != _asked:
		return
	_board.leave()
	while mine == _asked and _board.cover > 0.0:
		await get_tree().process_frame
	if mine == _asked:
		hide()
		_board.last_picture = null
		_board.still = null
		finished.emit()


func _cover(path: String, title: String, above: String) -> void:
	var old: Texture2D = null
	if visible and _board.cover >= 1.0 and not _board.leaving:
		pass  # It is up already, only the words change.
	else:
		if get_tree().current_scene and Engine.get_frames_drawn() > 1:
			old = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
		_board.enter(old)
	var still := STILL % path.get_file().get_basename()
	_board.still = load(still) if ResourceLoader.exists(still) else null
	_board.title = title.to_upper()
	_board.above = above
	show()


## Nobody should play on in the old map, or see it with the rules of the next.
func _close_old_map() -> void:
	var old := get_tree().current_scene
	if old:
		get_tree().current_scene = null
		old.get_parent().remove_child(old)
		old.queue_free()


## Runs to the end even if nobody wants it any more, or Godot keeps it forever.
func _load(path: String, mine: int) -> PackedScene:
	if _map and _map.resource_path == path:
		return _map
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		return null
	var share: Array = []
	while ResourceLoader.load_threaded_get_status(path, share) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if mine == _asked:
			_board.goal = maxf(_board.goal, share[0] * LOADED)
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	return ResourceLoader.load_threaded_get(path) as PackedScene


func _settle() -> void:
	var until := Time.get_ticks_msec() + int(SETTLE_TIME * 1000.0)
	var smooth := 0
	var before := Time.get_ticks_msec()
	while smooth < SMOOTH_FRAMES and before < until:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		smooth = smooth + 1 if now - before < SMOOTH_MSEC else 0
		before = now


## Draws it all: the plate, the words and the bar.
class Board:
	extends Control

	const TITLE: int = 84
	const ABOVE: int = 22
	const STRIPE_WIDE: float = 9.0
	## The stripe along the edge of the plate.
	const EDGE_WIDE: float = 14.0

	## The still is a little larger than the screen, and comes closer slowly.
	const CLOSER: float = 0.018
	## How bright the plate is from top to bottom, as [share of the height, light].
	## Dark where the words are.
	const SHADE: Array[Vector2] = [Vector2(0.0, 0.9), Vector2(0.12, 1.0), Vector2(0.5, 1.0), Vector2(0.74, 0.45), Vector2(1.0, 0.12)]

	var title: String = ""
	var above: String = ""
	## Of the next map, or null.
	var still: Texture2D
	## What was on the screen before, or null.
	var last_picture: Texture2D
	## How much of the screen the plate covers.
	var cover: float = 1.0
	var leaving: bool = false
	## Seconds since it came.
	var age: float = 0.0
	## How full the bar should be, and is.
	var goal: float = 0.0
	var filled: float = 0.0

	func enter(old: Texture2D) -> void:
		last_picture = old
		cover = 0.0 if old else 1.0
		leaving = false
		age = 0.0
		goal = 0.0
		filled = 0.0
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()

	func leave() -> void:
		leaving = true
		last_picture = null
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		delta = minf(delta, 0.05)  # It goes on where it was after a stutter.
		age += delta
		cover = move_toward(cover, 0.0 if leaving else 1.0, delta / (OUT_TIME if leaving else IN_TIME))
		filled = move_toward(lerpf(filled, goal, 1.0 - exp(-9.0 * delta)), goal, delta * 0.15)
		queue_redraw()

	func _draw() -> void:
		if last_picture and cover < 1.0:
			draw_texture_rect(last_picture, Rect2(Vector2.ZERO, size), false)
		_draw_plate()
		var share := minf(size.x / LAYOUT.x, size.y / LAYOUT.y)
		# The words stay at the left and the bottom on every shape of window.
		draw_set_transform(Vector2(0.0, size.y - LAYOUT.y * share), 0.0, Vector2.ONE * share)
		_draw_words(size.x / share)

	func _draw_plate() -> void:
		var lean := MenuStyle.SLANT * size.y
		if cover >= 1.0:
			_fill(-lean, size.x + lean)
			return
		var way := size.x + lean + EDGE_WIDE
		# Quick at first when it comes, and slow at first when it goes.
		var gone := 1.0 - cover
		if leaving:
			var left := way * gone * gone * (3.0 - 2.0 * gone) - EDGE_WIDE
			_fill(left + EDGE_WIDE, size.x + lean * 2.0)
			_slanted(left, left + EDGE_WIDE, MenuStyle.Entry.STRIPE)
		else:
			var right := way * (1.0 - gone * gone * gone)
			_fill(-lean * 2.0, right - EDGE_WIDE)
			_slanted(right - EDGE_WIDE, right, MenuStyle.Entry.STRIPE)

	## The plate itself, from here to there along the top of the screen: the
	## still where there is one. It stands while the edges slide over it.
	func _fill(from: float, to: float) -> void:
		if to - from < 0.01:
			return
		if still == null:
			_slanted(from, to, BACK)
			return
		var lean := MenuStyle.SLANT * size.y
		var shape := still.get_size()
		var drawn := shape * maxf(size.x / shape.x, size.y / shape.y) * (1.03 + CLOSER * age)
		for i: int in SHADE.size() - 1:
			var top := SHADE[i]
			var low := SHADE[i + 1]
			var points := PackedVector2Array([
				Vector2(from - lean * top.x, size.y * top.x), Vector2(to - lean * top.x, size.y * top.x),
				Vector2(to - lean * low.x, size.y * low.x), Vector2(from - lean * low.x, size.y * low.x)])
			var places := PackedVector2Array()
			for point: Vector2 in points:
				places.append((point - size * 0.5) / drawn + Vector2(0.5, 0.5))
			var bright := Color(top.y, top.y, top.y)
			var dim := Color(low.y, low.y, low.y)
			draw_polygon(points, PackedColorArray([bright, bright, dim, dim]), places, still)

	## From here to there along the top of the screen.
	func _slanted(from: float, to: float, color: Color) -> void:
		_piece(from, to, 0.0, size.y, color)

	## A slanted piece. from and to count along its upper edge.
	func _piece(from: float, to: float, top: float, high: float, color: Color) -> void:
		var lean := MenuStyle.SLANT * high
		if to - from < 0.01:
			return
		draw_colored_polygon(PackedVector2Array([Vector2(from, top), Vector2(to, top),
				Vector2(to - lean, top + high), Vector2(from - lean, top + high)]), color)
		for x: float in [from, to]:  # Smooth slants.
			draw_line(Vector2(x, top), Vector2(x - lean, top + high), color, 1.0, true)

	func _draw_words(wide: float) -> void:
		var seen := clampf((cover - 0.55) / 0.45, 0.0, 1.0)
		if seen <= 0.0:
			return
		# They come in from the left behind the plate.
		var shift := -40.0 * pow(1.0 - smoothstep(0.0, 0.5, age), 2.0)
		var white := Color(1, 1, 1, seen)
		draw_string(MenuStyle.title_font(), Vector2(LEFT + shift, BAR_TOP - 44.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE, white)
		if above:
			draw_string(MenuStyle.PLAIN, Vector2(LEFT + 4.0 + shift * 0.5, BAR_TOP - 136.0), above, HORIZONTAL_ALIGNMENT_LEFT, -1, ABOVE, Color(white, seen * 0.6))
		var right := wide - LEFT
		draw_string(MenuStyle.PLAIN, Vector2(right - 120.0, BAR_TOP - 20.0), "%d%%" % roundi(filled * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 120.0, ABOVE, Color(white, seen * 0.6))
		_piece(LEFT, right, BAR_TOP, BAR_HIGH, Color(1, 1, 1, 0.12 * seen))
		var end := LEFT + (right - LEFT) * filled
		_piece(LEFT, end, BAR_TOP, BAR_HIGH, white)
		_piece(maxf(LEFT, end - STRIPE_WIDE), end, BAR_TOP, BAR_HIGH, Color(MenuStyle.Entry.STRIPE, seen))
