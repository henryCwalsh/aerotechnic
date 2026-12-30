extends Node3D
## Everything a test map needs: player, light, overlay and test-only controls.
## Move the TestRig node in a map to change where the player spawns.

const MAPS: Array[String] = ["res://world/arena.tscn", "res://world/movement_test_room.tscn"]

## The game starts with the first class. Pick another in the menu that opens
## with Esc, or go to the next one with the class key.
const CLASSES: Array[String] = ["res://classes/original.tres", "res://classes/new_class.tres"]
## Read directly, so the project settings do not need a new action for testing.
const CLASS_KEY: Key = KEY_V
## Tries the next BlastMovementTuning.SpeedFeel. Reloading tuning keeps it.
const FEEL_KEY: Key = KEY_B

const FALL_LIMIT: float = -20.0

@export var player: Player

## Shared by every map, so changing map keeps your class.
static var _class_path: String = CLASSES[0]
## -1 follows the tuning file.
var _feel: int = -1

@onready var _class_menu: ClassMenu = $ClassMenu


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.health.died.connect(player.respawn, CONNECT_DEFERRED)
	_class_menu.setup(CLASSES)
	use_class(_class_path)
	_class_menu.picked.connect(_on_class_picked)
	_add_targets()


func _physics_process(_delta: float) -> void:
	if player.global_position.y < FALL_LIMIT:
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
	elif event.is_action_pressed(&"respawn"):
		player.respawn()
	elif event.is_action_pressed(&"toggle_fullscreen"):
		var fullscreen := get_window().mode == Window.MODE_FULLSCREEN
		get_window().mode = Window.MODE_WINDOWED if fullscreen else Window.MODE_FULLSCREEN
	elif event.is_action_pressed(&"switch_map"):
		var current := MAPS.find(get_tree().current_scene.scene_file_path)
		get_tree().change_scene_to_file(MAPS[(current + 1) % MAPS.size()])
	elif event.is_action_pressed(&"toggle_shooter"):
		get_tree().call_group(&"shooters", &"toggle")
	elif event.is_action_pressed(&"reload_tuning"):
		_reload_tuning()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			CLASS_KEY:
				use_class(CLASSES[(CLASSES.find(_class_path) + 1) % CLASSES.size()])
			FEEL_KEY:
				var tuning := player.abilities.blast_tuning
				_feel = (tuning.speed_feel + 1) % BlastMovementTuning.SpeedFeel.size()
				tuning.speed_feel = _feel as BlastMovementTuning.SpeedFeel


func _on_class_picked(path: String) -> void:
	use_class(path)
	player.input.capture_mouse()


func use_class(path: String) -> void:
	_class_path = path
	player.abilities.blast_tuning = _saved("blast_movement")
	if _feel >= 0:
		player.abilities.blast_tuning.speed_feel = _feel as BlastMovementTuning.SpeedFeel
	player.weapons.shotgun_tuning = _saved("shotgun")
	player.set_class(ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE))
	_class_menu.mark(path)


## Loads the saved .tres files again, so inspector edits apply without a restart.
func _reload_tuning() -> void:
	player.set_tuning(_saved("movement"), _saved("player"),
			_saved("rifle"), _saved("sword"), _saved("sword_movement"), _saved("gun_movement"),
			_saved("bow"), _saved("launcher"))
	(player.get_node(^"PlayerView") as PlayerView).tuning = _saved("view")
	get_tree().call_group(&"dummies", &"set_tuning", _saved("dummy"))
	get_tree().call_group(&"shooters", &"set_shooter_tuning", _saved("shooter"), _saved("rifle"))
	use_class(_class_path)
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
