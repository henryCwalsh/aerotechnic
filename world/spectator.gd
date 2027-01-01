class_name Spectator
extends Node3D
## Whoever is out in Bomb defusal looks over the shoulder of a teammate until the
## next round. Only your own side: the dead must not tell where the enemies are.
## With nobody left it shows the bomb, or the place where you fell.

const BEHIND: Vector3 = Vector3(0.5, 0.12, 2.5)
const WALL_SPARE: float = 0.25
const FOLLOW: float = 14.0
## Parts of the screen that are about your own body.
const OWN_PARTS: Array[NodePath] = [^"Hud", ^"HealthBar", ^"AbilityBar", ^"AmmoCounter"]

## Peer id of the teammate that is shown, or 0. Read by MatchHud.
static var watched: int = 0
static var active: bool = false

var _camera: Camera3D = Camera3D.new()
var _before: Camera3D
var _hud: Node
var _hidden: Array[CanvasItem] = []
var _yaw: float = 0.0
var _pitch: float = 0.0


func _ready() -> void:
	process_priority = 40  # After the players have been moved.
	add_child(_camera)
	_camera.fov = 80.0
	_camera.current = false
	active = false


func _exit_tree() -> void:
	active = false
	watched = 0


func _process(delta: float) -> void:
	var match_ := Net.match_
	var own := match_.local
	if not match_.running or not is_instance_valid(own):
		return
	var out := not own.health.is_alive() and not match_.rules.comes_back() and not DeathReplay.playing
	if out != active:
		if out:
			_begin(own)
		else:
			_end()
	if not active:
		return
	var choices := _choices()
	if Input.is_action_just_pressed(&"fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not choices.is_empty():
		watched = choices[(choices.find(watched) + 1) % choices.size()]
	if not choices.has(watched):
		watched = choices[0] if not choices.is_empty() else 0
	_follow(delta)


func _choices() -> Array:
	var match_ := Net.match_
	return match_.players.keys().filter(func(id: int) -> bool:
		return id != match_.local_id and match_.players[id].health.is_alive() and Net.team_of(id) == Net.team_of(match_.local_id))


func _begin(own: Player) -> void:
	active = true
	watched = 0
	_before = get_viewport().get_camera_3d()
	_camera.global_position = own.motor.data.position + Vector3.UP * 2.5
	_yaw = own.input.yaw
	_pitch = -0.4
	_camera.current = true
	var hud := own.get_tree().get_first_node_in_group(&"match_hud")
	if hud:
		for part: NodePath in OWN_PARTS:
			var one := hud.get_parent().get_node_or_null(part) as CanvasItem
			if one and one.visible:
				one.hide()
				_hidden.append(one)


func _end() -> void:
	active = false
	watched = 0
	_camera.current = false
	if is_instance_valid(_before):
		_before.current = true
	for one: CanvasItem in _hidden:
		if is_instance_valid(one):
			one.show()
	_hidden.clear()


func _follow(delta: float) -> void:
	var match_ := Net.match_
	var own := match_.local
	var target := own.motor.data.position
	var wanted := Vector2(own.input.yaw, own.input.pitch)
	var back := BEHIND + Vector3(0, 0, 1.5)
	if watched:
		var player := match_.players[watched]
		target = player.previous_position.lerp(player.global_position, Engine.get_physics_interpolation_fraction())
		target.y += player.motor.data.body_height - player.motor.tuning.stand_height
		wanted = Vector2(player.input.yaw, player.input.pitch)
		back = BEHIND
	elif match_.rules.bomb.bomb == BombRun.Bomb.PLANTED:
		target = match_.rules.bomb.place
		back = BEHIND + Vector3(0, 0, 3.0)
	var share := 1.0 - exp(-FOLLOW * delta)
	_yaw = lerp_angle(_yaw, wanted.x, share)
	_pitch = lerpf(_pitch, clampf(wanted.y, -1.1, 0.8), share)
	var look := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	var head := target + Vector3.UP * 1.6
	var at := head + look * back
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, at, MovementMotor.WORLD_MASK))
	if hit:
		at = head.lerp(hit.position, maxf(0.05, 1.0 - WALL_SPARE / maxf(0.3, head.distance_to(hit.position))))
	_camera.global_transform = Transform3D(look, at)
