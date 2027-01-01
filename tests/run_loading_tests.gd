extends GameTest
## The loading screen between maps. See game_test.gd for how to run.

var _net: Node


func _groups() -> Dictionary[String, Callable]:
	return {"loading": _loading, "loadchange": _change_of_mind, "stills": _stills}


func _run() -> void:
	_net = root.get_node(^"Net")
	_net.loading.at_once = false
	await super()


func _path() -> String:
	return current_scene.scene_file_path if current_scene else ""


func _loading() -> void:
	var screen: LoadingScreen = _net.loading
	change_scene_to_file("res://ui/start.tscn")
	while not screen.visible:
		await process_frame
	_check("the start of the game is covered", screen._board.cover == 1.0 and screen._board.title == "AEROTECHNIC", screen._board.title)
	await screen.finished
	_check("the first map is open", _path() == Maps.path_of(0) and not screen.visible, _path())
	_net.next_map = 6
	_net.play_alone()
	await process_frame
	await process_frame
	_check("the old map is gone at once", screen.visible and current_scene == null, _path())
	var fullest := 0.0
	var falls := 0
	var frames := 0
	while not _path():
		await process_frame
		frames += 1
		falls += 1 if screen._board.filled < fullest else 0
		fullest = screen._board.filled
	_check("the bar moves while it loads", frames > 5 and fullest > 0.1 and falls == 0, [frames, fullest, falls])
	_check("the map opens behind it", _path() == Maps.path_of(6) and screen.visible and screen._board.cover == 1.0, _path())
	_check("it names the map", screen._board.title == "THORNWICK" and screen._board.above == "", screen._board.title)
	_check("with a still of it", screen._board.still and screen._board.still.resource_path == LoadingScreen.STILL % "thornwick", screen._board.still)
	await screen.finished
	_check("it goes away by itself", not screen.visible and screen._board.filled > 0.99, screen._board.filled)


## Every map has a still, large enough for a whole screen.
func _stills() -> void:
	for i: int in Maps.ALL.size():
		var path := LoadingScreen.STILL % Maps.path_of(i).get_file().get_basename()
		var still: Texture2D = load(path) if ResourceLoader.exists(path) else null
		_check("%s has a still" % Maps.ALL[i].name, still != null and still.get_width() >= 1600, path)


## Another map is asked for before the first one is there.
func _change_of_mind() -> void:
	var screen: LoadingScreen = _net.loading
	screen.open(Maps.path_of(7), "One")
	await process_frame
	screen.open(Maps.path_of(2), "Two", "Core Run")
	await screen.finished
	for i: int in 60:
		await process_frame
	_check("only the last one asked for opens", _path() == Maps.path_of(2) and not screen.visible and screen._board.title == "TWO", _path())
	screen.open(Maps.path_of(2), "Two")
	await screen.finished
	_check("the same map opens again", _path() == Maps.path_of(2), _path())
