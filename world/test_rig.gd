extends Node3D
## Everything a test map needs: player, light, overlay and test-only controls.
## Move the TestRig node in a map to change where the player spawns.

const MAPS: Array[String] = ["res://world/arena.tscn", "res://world/movement_test_room.tscn"]

const FALL_LIMIT: float = -20.0

@export var player: Player


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"respawn"):
		player.respawn()
	elif event.is_action_pressed(&"toggle_fullscreen"):
		var fullscreen := get_window().mode == Window.MODE_FULLSCREEN
		get_window().mode = Window.MODE_WINDOWED if fullscreen else Window.MODE_FULLSCREEN
	elif event.is_action_pressed(&"switch_map"):
		var current := MAPS.find(get_tree().current_scene.scene_file_path)
		get_tree().change_scene_to_file(MAPS[(current + 1) % MAPS.size()])
	elif event.is_action_pressed(&"reload_tuning"):
		_reload_tuning()


## Loads the saved .tres files again, so inspector edits apply without a restart.
func _reload_tuning() -> void:
	var movement := ResourceLoader.load(
			"res://tuning/movement.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as MovementTuning
	var view := ResourceLoader.load(
			"res://tuning/view.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as ViewTuning
	player.motor.set_tuning(movement)
	(player.get_node(^"PlayerView") as PlayerView).tuning = view
	print("Tuning reloaded")
