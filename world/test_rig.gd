extends Node3D
## Everything a test map needs: player, light, overlay and test-only controls.
## Move the TestRig node in a map to change where the player spawns.

const TEST_ROOM: String = "res://world/movement_test_room.tscn"

const FALL_LIMIT: float = -20.0

@export var player: Player


## Before the menus are ready, because they may want the mouse free.
func _enter_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	player.add_to_group(&"local_player")
	player.add_child(OwnShadow.new())
	if not AvatarBuild.is_test():
		var build := AvatarBuild.load_saved()
		build.kits = Loadouts.saved()
		player.use_build(build)
	if Net.is_online():
		Net.match_.begin(player)
		return
	# A map that is only for the bomb is made for its pace.
	player.set_slow_pace(Maps.path_of(Net.map) == get_parent().scene_file_path and Maps.ALL[Net.map].plays == [&"bomb"])
	player.health.died.connect(player.respawn, CONNECT_DEFERRED)
	_add_targets()


func _physics_process(_delta: float) -> void:
	_follow_settings()
	if not Net.is_online() and player.global_position.y < FALL_LIMIT:
		player.respawn()


## The build carries it, so in a game with others they see the same.
func _follow_settings() -> void:
	var butterfly := GameSettings.choice(GameSettings.PEN_STYLE) == GameSettings.PenStyle.BUTTERFLY
	var recoil := GameSettings.recoil()
	if player.build.butterfly != butterfly or player.build.recoil != recoil:
		var build := player.build.copy()
		build.butterfly = butterfly
		build.recoil = recoil
		player.use_build(build)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		player.input.capture_mouse()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_fullscreen"):
		_toggle_fullscreen()
	elif Net.is_online():
		return  # The rest is for testing alone.
	elif event.is_action_pressed(&"respawn"):
		player.respawn()
	elif event.is_action_pressed(&"switch_map"):
		var maps: Array = Maps.ALL.map(func(one: Dictionary) -> String: return one.path) + [TEST_ROOM]
		var next := (maps.find(get_tree().current_scene.scene_file_path) + 1) % maps.size()
		Net.map = next if next < Maps.ALL.size() else 0
		Net.weather = Maps.fitting_weather(Net.map, Net.next_weather)
		Net.loading.open(maps[next], Maps.ALL[next].name if next < Maps.ALL.size() else "Test room")
	elif event.is_action_pressed(&"toggle_shooter"):
		get_tree().call_group(&"shooters", &"toggle")
	elif event.is_action_pressed(&"reload_tuning"):
		_reload_tuning()


func _toggle_fullscreen() -> void:
	var fullscreen := get_window().mode == Window.MODE_FULLSCREEN
	get_window().mode = Window.MODE_WINDOWED if fullscreen else Window.MODE_FULLSCREEN


## Loads the saved .tres files again, so inspector edits apply without a restart.
func _reload_tuning() -> void:
	player.before_new_tuning()
	player.set_tuning(_saved("movement"), _saved("player"),
			_saved("rifle"), _saved("sword"), _saved("sword_movement"), _saved("gun_movement"),
			_saved("bow"), _saved("launcher"))
	(player.get_node(^"PlayerView") as PlayerView).tuning = _saved("view")
	CameraFeel.tuning = _saved("camera")
	get_tree().call_group(&"dummies", &"set_tuning", _saved("dummy"))
	get_tree().call_group(&"shooters", &"set_shooter_tuning", _saved("shooter"), _saved("rifle"))
	player.weapons.shotgun_tuning = _saved("shotgun")
	player.weapons.shotgun.tuning = player.weapons.shotgun_tuning
	player.weapons.sniper_tuning = _saved("sniper")
	player.weapons.sniper.tuning = player.weapons.sniper_tuning
	player.weapons.pen_tuning = _saved("pen")
	player.weapons.pen.tuning = player.weapons.pen_tuning
	for title: String in ["deagle", "railgun", "uzis", "golden", "grimoire", "shuriken", "bola"]:
		player.weapons.set(title + "_tuning", _saved(title))
		(player.weapons.get(title) as RefCounted).set("tuning", player.weapons.get(title + "_tuning"))
	player.abilities.bola_tuning = player.weapons.bola_tuning
	player.abilities.heal_tuning = _saved("heal")
	player.abilities.updraft_tuning = _saved("updraft")
	player.abilities.avatar_tuning = _saved("avatar")
	player.before_new_tuning()
	player.abilities.blast_tuning = _saved("blast_movement")
	player.after_new_tuning()
	print("Tuning reloaded")


func _saved(tuning_name: String) -> Resource:
	return ResourceLoader.load(
			"res://tuning/%s.tres" % tuning_name, "", ResourceLoader.CACHE_MODE_IGNORE)


## Targets live in "<map>_targets.tscn", so testing never touches the map itself.
func _add_targets() -> void:
	var map := get_parent()
	var path := map.scene_file_path.get_basename() + "_targets.tscn"
	if ResourceLoader.exists(path):
		map.add_child.call_deferred((load(path) as PackedScene).instantiate())
