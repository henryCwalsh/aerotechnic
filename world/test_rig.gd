extends Node3D
## Everything a test map needs: player, light, overlay and test-only controls.
## Move the TestRig node in a map to change where the player spawns.

const TEST_ROOM: String = "res://world/movement_test_room.tscn"

## Tries the next BlastMovementTuning.SpeedFeel. Reloading tuning keeps it.
const FEEL_KEY: Key = KEY_B

const FALL_LIMIT: float = -20.0

@export var player: Player

## -1 follows the tuning file.
var _feel: int = -1


## Before the menus are ready, because they may want the mouse free.
func _enter_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	player.add_to_group(&"local_player")
	if not AvatarBuild.is_test():
		var build := AvatarBuild.load_saved()
		if Classes.chosen >= 0:
			build.kits = Loadouts.saved_for(Classes.chosen)
		player.use_build(build)
	if Net.is_online():
		Net.match_.begin(player)
		return
	player.health.died.connect(player.respawn, CONNECT_DEFERRED)
	_add_targets()


func _physics_process(_delta: float) -> void:
	if not Net.is_online() and player.global_position.y < FALL_LIMIT:
		player.respawn()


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
		get_tree().change_scene_to_file(maps[next])
	elif event.is_action_pressed(&"toggle_shooter"):
		get_tree().call_group(&"shooters", &"toggle")
	elif event.is_action_pressed(&"reload_tuning"):
		_reload_tuning()
	elif event is InputEventKey and event.is_pressed() and not player.is_avatar() and not event.is_echo():
		if (event as InputEventKey).physical_keycode == FEEL_KEY:
			_feel = (player.abilities.blast_tuning.speed_feel + 1) % BlastMovementTuning.SpeedFeel.size()
			_load_blast_tuning()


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
	get_tree().call_group(&"dummies", &"set_tuning", _saved("dummy"))
	get_tree().call_group(&"shooters", &"set_shooter_tuning", _saved("shooter"), _saved("rifle"))
	player.weapons.shotgun_tuning = _saved("shotgun")
	player.weapons.shotgun.tuning = player.weapons.shotgun_tuning
	player.weapons.sniper_shotgun_tuning = _saved("sniper_shotgun")
	player.weapons.sniper_shotgun.tuning = player.weapons.sniper_shotgun_tuning
	player.weapons.sniper_tuning = _saved("sniper")
	player.weapons.sniper.tuning = player.weapons.sniper_tuning
	player.abilities.updraft_tuning = _saved("updraft")
	player.abilities.avatar_tuning = _saved("avatar")
	_load_blast_tuning()
	print("Tuning reloaded")


## A fresh copy, so a trial speed feel never leaks into a game with others.
func _load_blast_tuning() -> void:
	player.before_new_tuning()
	player.abilities.blast_tuning = _saved("blast_movement")
	if _feel >= 0:
		player.abilities.blast_tuning.speed_feel = _feel as BlastMovementTuning.SpeedFeel
	player.after_new_tuning()


func _saved(tuning_name: String) -> Resource:
	return ResourceLoader.load(
			"res://tuning/%s.tres" % tuning_name, "", ResourceLoader.CACHE_MODE_IGNORE)


## Targets live in "<map>_targets.tscn", so testing never touches the map itself.
func _add_targets() -> void:
	var map := get_parent()
	var path := map.scene_file_path.get_basename() + "_targets.tscn"
	if ResourceLoader.exists(path):
		map.add_child.call_deferred((load(path) as PackedScene).instantiate())
