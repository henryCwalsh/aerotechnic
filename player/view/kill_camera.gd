class_name KillCamera
extends Node3D
## Rides along with the bullet that wins a match, on the screen of whoever
## fired it. The settings can also show it for every kill or every shot. Everything you see stands still meanwhile. Only the pictures do:
## the game itself goes on, so nobody else has to wait.
## Esc, M or Tab ends it early.

const HOLD_TIME: float = 0.35
## Seconds in the air: this much, and more for every meter.
const FLIGHT_TIME: Vector2 = Vector2(1.1, 0.02)
const MOST_FLIGHT: float = 2.4
## How long it stays after a kill, and after any other hit.
const AFTER_TIME: Vector2 = Vector2(1.3, 0.6)
## How far a bullet is followed into the sky.
const MOST_WAY: float = 70.0
## Until the camera is behind the bullet.
const CATCH_UP: float = 0.4
const VIEW: float = 55.0
## How far behind the bullet, at the start and at the end.
const BEHIND: Vector2 = Vector2(0.6, 2.4)
## It ends up looking from this far to the side, in degrees.
const AROUND: float = 62.0
const BAR: float = 0.09
const PUSH: float = 2.5

@export var player: Player
@export var hud: CanvasLayer
@export var feed: KillFeed
@export var debug: DebugOverlay

## RemoteBody or TargetDummy, or null for a bullet that hit nobody.
var _victim: Node3D
var _kills: bool = false
## What it hit when it is not somebody, for the sparks.
var _wall: Vector3
var _from: Vector3
var _to: Vector3
var _at: Vector3
var _way: Vector3
var _side: float = 1.0
var _time: float = -1.0
var _flight: float = 1.0
var _landed: bool = false
var _start: Transform3D
var _start_view: float = 75.0
var _stopped: Array[Node] = []
## Sounds that play on, like the shot itself.
var _sounding: Array[Node] = []
var _before: Camera3D
var _camera: Camera3D = Camera3D.new()
var _bullet: Node3D
var _trail: MeshInstance3D
var _bars: Array[ColorRect] = []
var _layer: CanvasLayer = CanvasLayer.new()
var _wind: AudioStreamPlayer = AudioStreamPlayer.new()
var _thud: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	process_priority = 50  # After everything that moves.
	add_child(_camera)
	_bullet = _new_bullet()
	add_child(_bullet)
	_trail = BulletEffects.new_trail(self)
	add_child(_layer)
	for i: int in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		_layer.add_child(bar)
		_bars.append(bar)
	_wind.stream = preload("res://audio/wind.wav")
	_wind.pitch_scale = 1.4
	_wind.volume_db = -6.0
	_wind.bus = Sounds.EFFECTS
	_thud.bus = Sounds.EFFECTS
	add_child(_wind)
	_thud.stream = preload("res://audio/kill.wav")
	_thud.pitch_scale = 0.8
	add_child(_thud)
	_show_parts(false)
	Net.match_.bullet_kill.connect(_on_bullet_kill)
	feed.target_fell.connect(_on_target_fell)
	player.weapons.fired.connect(_on_shot)
	player.weapons.volley_fired.connect(_on_volley)


func _exit_tree() -> void:
	if is_playing():
		_time = -1.0
		player.input.is_still = false


func is_playing() -> bool:
	return _time >= 0.0


func _on_bullet_kill(body: Node3D, from: Vector3, to: Vector3, at: Vector3, won: bool) -> void:
	if is_playing() and body == _victim and not _landed:
		_kills = true  # The host's answer to the shot you are watching.
		return
	var wanted := GameSettings.choice(GameSettings.BULLET_CAMERA)
	if wanted in [GameSettings.BulletCamera.EVERY_KILL, GameSettings.BulletCamera.EVERY_SHOT] \
			or (won and wanted == GameSettings.BulletCamera.FINAL_KILL):
		play(body, from, to, at, true)


## Alone. There is no match to win there.
func _on_target_fell(target: HealthComponent) -> void:
	if not target.killed_by_bullet.is_empty():
		_on_bullet_kill(target.get_parent() as Node3D, target.killed_by_bullet[0], target.killed_by_bullet[1], target.died_at, false)


func _on_volley(shots: Array[ShotResult]) -> void:
	if shots.is_empty():
		return
	var best := shots[0]
	for shot: ShotResult in shots:
		if shot.killed or (shot.victim and not best.victim):
			best = shot
	_on_shot(best)


## Waits for the flash and the sound of the shot, which start in the same tick.
func _on_shot(shot: ShotResult) -> void:
	if GameSettings.choice(GameSettings.BULLET_CAMERA) == GameSettings.BulletCamera.EVERY_SHOT:
		_follow.call_deferred(shot)


func _follow(shot: ShotResult) -> void:
	var body: Node3D = null
	var at := Vector3.ZERO
	if is_instance_valid(shot.victim) and shot.victim != player:
		body = shot.victim.get_node_or_null(^"Body") as Node3D if shot.victim is Player else shot.victim
	if body:
		at = HealthComponent.of(shot.victim).died_at if shot.killed else body.global_position
	var to := shot.to if shot.hit_something else shot.from + (shot.to - shot.from).limit_length(MOST_WAY)
	play(body, shot.from, to, at, shot.killed, shot.normal)


## wall is which way the surface faces, if it hits one.
func play(victim: Node3D, from: Vector3, to: Vector3, at: Vector3, kills: bool, wall: Vector3 = Vector3.ZERO) -> void:
	if is_playing() or from.distance_to(to) < 0.3:
		return
	_before = get_viewport().get_camera_3d()
	if _before == null:
		return
	_victim = victim
	_kills = kills
	_wall = wall
	_way = (to - from).normalized()
	_from = from.move_toward(to, minf(0.8, from.distance_to(to) * 0.3))
	_to = _inside(to, at) if victim else to
	_at = at
	_time = 0.0
	_landed = false
	_flight = minf(FLIGHT_TIME.x + FLIGHT_TIME.y * from.distance_to(to), MOST_FLIGHT)
	_start = _before.global_transform
	_start_view = _before.fov
	_stop_everything()
	if victim:
		victim.call(&"hold", at)
	_side = _roomier_side()
	player.input.is_still = true
	hud.hide()
	debug.covered = true
	_camera.current = true
	_show_parts(true)
	_wind.play()
	_place(0.0)


## Puts everything back.
func finish() -> void:
	if not is_playing():
		return
	_time = -1.0
	for one: Node in _stopped:
		if is_instance_valid(one):
			one.process_mode = Node.PROCESS_MODE_INHERIT
	_stopped.clear()
	for sound: Node in _sounding:
		if is_instance_valid(sound):
			sound.process_mode = Node.PROCESS_MODE_INHERIT
	_sounding.clear()
	if is_instance_valid(_victim):
		_victim.call(&"let_go")
	var view := player.get_node(^"PlayerView") as Node3D
	view.show()
	_wind.stop()
	_show_parts(false)
	if is_instance_valid(_before):
		_before.current = true
	hud.show()
	debug.covered = false
	player.input.is_still = false


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if is_playing() and (event.is_action_pressed(&"open_menu") or event.is_action_pressed(&"open_weapons")
			or key and key.pressed and key.physical_keycode == KEY_ESCAPE):
		finish()
		get_viewport().set_input_as_handled()


## Bodies, arms and guns are only drawn from the simulation. Without their
## process they stay as they are, and so do sparks and trails, their children.
func _stop_everything() -> void:
	for one: Player in get_tree().get_nodes_in_group(&"players"):
		_stop(one.get_node(^"PlayerView"))
		if one.has_node(^"Body"):
			_stop(one.get_node(^"Body"))
	for fallen: Node in get_tree().get_nodes_in_group(&"fallen"):
		_stop(fallen)
	if not Net.is_online():
		_stop(player)
		for dummy: Node in get_tree().get_nodes_in_group(&"dummies"):
			_stop(dummy)


func _stop(one: Node) -> void:
	one.process_mode = Node.PROCESS_MODE_DISABLED
	_stopped.append(one)
	for sound: Node in one.find_children("*", "", true, false):
		if (sound is AudioStreamPlayer or sound is AudioStreamPlayer3D) and sound.get(&"playing") and not _loops(sound.get(&"stream") as AudioStream):
			sound.process_mode = Node.PROCESS_MODE_ALWAYS
			_sounding.append(sound)


static func _loops(stream: AudioStream) -> bool:
	return stream is AudioStreamWAV and (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED


func _process(delta: float) -> void:
	if not is_playing():
		return
	_time += delta
	if _time >= _length():
		finish()
		return
	if _time >= HOLD_TIME:
		# The own gun would be in the way, and has sparks at the target.
		(player.get_node(^"PlayerView") as Node3D).hide()
	if _time >= HOLD_TIME + _flight and not _landed:
		_land()
	_place(delta)


func _length() -> float:
	return HOLD_TIME + _flight + (AFTER_TIME.x if _kills else AFTER_TIME.y)


func _land() -> void:
	_landed = true
	_bullet.hide()
	_trail.hide()
	_wind.stop()
	var shot := ShotResult.new()
	shot.from = _from
	shot.to = _to
	shot.normal = -_way if _victim else _wall
	shot.hit_something = true
	shot.damage = 1.0 if _victim else 0.0
	if shot.normal:
		BulletEffects.show(self, _to - _way * 0.3, shot)
	if _kills and is_instance_valid(_victim):
		_thud.play()
		_victim.call(&"release", _way * PUSH)


func _place(delta: float) -> void:
	var share := clampf((_time - HOLD_TIME) / _flight, 0.0, 1.0)
	# Sets off and arrives slowly.
	var gone := lerpf(share, smoothstep(0.0, 1.0, share), 0.75)
	var bullet := _from.lerp(_to, gone)
	var after := maxf(0.0, _time - HOLD_TIME - _flight)
	_bullet.global_position = bullet
	_bullet.rotate_object_local(Vector3.FORWARD, delta * 14.0)
	_bullet.scale = Vector3.ONE * lerpf(1.0, 1.9, share)
	if GameSettings.is_on(GameSettings.BULLET_TRAILS) and gone > 0.02 and not _landed:
		_trail.show()
		BulletEffects.stretch_trail(_trail, _from, bullet)

	var swing := smoothstep(0.45, 1.0, share)
	var flat := Vector3.UP if absf(_way.y) < 0.95 else Vector3.RIGHT
	var back := (-_way).rotated(flat, deg_to_rad(lerpf(8.0, AROUND, swing) + after * 5.0) * _side)
	var eye := bullet + back * (lerpf(BEHIND.x, BEHIND.y, swing) + after * 0.35) + flat * lerpf(0.10, 0.35, swing)
	eye = _in_front_of_walls(bullet, eye)
	var look := bullet + _way * lerpf(5.0, 0.0, swing)
	look = look.lerp(_at + Vector3.UP * 0.6 if _kills else look, smoothstep(0.0, 0.8, after) * 0.6)
	var chase := Transform3D(Basis.IDENTITY, eye).looking_at(look, flat)
	var joined := smoothstep(0.0, 1.0, clampf((_time - HOLD_TIME) / CATCH_UP, 0.0, 1.0))
	_camera.global_transform = _start.interpolate_with(chase, joined)
	_camera.fov = lerpf(_start_view, VIEW, joined)

	var screen := get_viewport().get_visible_rect().size
	var closed := smoothstep(0.0, HOLD_TIME, _time) * smoothstep(0.0, 0.25, _length() - _time)
	for i: int in 2:
		_bars[i].size = Vector2(screen.x, screen.y * BAR * closed)
		_bars[i].position = Vector2(0.0, 0.0 if i == 0 else screen.y - _bars[i].size.y)


## Shots stop at the round shape around a body. This goes on to the body itself.
func _inside(to: Vector3, at: Vector3) -> Vector3:
	var flat := MovementMotor.flatten(_way)
	if flat.length() < 0.3:
		return to
	var further := MovementMotor.flatten(at - to).dot(flat) / flat.length_squared()
	return to + _way * clampf(further - 0.12, 0.0, 0.5)


func _in_front_of_walls(from: Vector3, to: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(from - _way * 0.05, to, MovementMotor.WORLD_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return to if hit.is_empty() else from.lerp(hit.position, 0.85)


## The side of the target with more space for the camera at the end.
func _roomier_side() -> float:
	var flat := Vector3.UP if absf(_way.y) < 0.95 else Vector3.RIGHT
	var room: Array[float] = []
	for side: float in [1.0, -1.0]:
		var eye := _to + (-_way).rotated(flat, deg_to_rad(AROUND) * side) * BEHIND.y
		room.append(_in_front_of_walls(_to, eye).distance_to(_to))
	return 1.0 if room[0] >= room[1] else -1.0


func _show_parts(on: bool) -> void:
	_bullet.visible = on
	_bullet.basis = Basis.looking_at(_way, Vector3.UP if absf(_way.y) < 0.95 else Vector3.RIGHT) if on else Basis.IDENTITY
	_trail.hide()
	_layer.visible = on


## Points forward. Bigger than a real one, or nobody would see it.
static func _new_bullet() -> Node3D:
	var copper := StandardMaterial3D.new()
	copper.albedo_color = Color(0.80, 0.48, 0.28)
	copper.metallic = 0.75
	copper.roughness = 0.28
	var bullet := Node3D.new()
	bullet.top_level = true
	# Radius at the front, at the back, and where the piece starts and ends.
	for piece: Array in [[0.0145, 0.013, 0.045, 0.028], [0.0145, 0.0145, 0.028, -0.012], [0.0105, 0.0145, -0.012, -0.034], [0.002, 0.0105, -0.034, -0.052]]:
		var part := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = piece[0]
		shape.bottom_radius = piece[1]
		shape.height = piece[2] - piece[3]
		shape.radial_segments = 24
		shape.rings = 1
		shape.material = copper
		part.mesh = shape
		part.rotation.x = -PI * 0.5
		part.position.z = (piece[2] + piece[3]) * 0.5
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bullet.add_child(part)
	return bullet
