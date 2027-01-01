class_name KillCamera
extends Node3D
## Rides along with the bullet that wins a match, on the screen of whoever
## fired it. The settings can also show it for every kill or every shot. The view
## glides out of your eyes to the side and shows you firing, while the bullet
## creeps out of the gun. Then it follows the bullet, turns around it on the way,
## and looks back at you when it hits. Everything you see stands still meanwhile. Only the
## pictures do: the game itself goes on, so nobody else has to wait.
## It has no sounds of its own. The replay of a death ends with a quick one, see
## play_quick().
## Esc, M or Tab ends it early.

## Seconds in the air: this much, and more for every meter.
const FLIGHT_TIME: Vector2 = Vector2(1.15, 0.02)
const MOST_FLIGHT: float = 2.4
## Before that, whoever fired is seen from the side for so long, while the bullet
## gets this far, in meters, and no further than this share of its way.
const OPENING: float = 0.85
const OPENING_WAY: float = 0.6
const OPENING_SHARE: float = 0.3
## Where the camera stands for that: degrees around the bullet, and how far away.
## The first with enough space is taken.
const BESIDE: Array[float] = [78.0, 100.0, 55.0, 125.0, 32.0]
const BESIDE_FAR: float = 2.8
## The bullet is this far from the middle then, in degrees, to have both in view.
const OPENING_ASIDE: float = 10.0
const FLASH_TIME: float = 0.35
## How long it stays after a kill, and after any other hit.
const AFTER_TIME: Vector2 = Vector2(2.1, 0.7)
## The same two for the end of a DeathReplay, and how much of it goes to whoever
## fired.
const QUICK: Vector2 = Vector2(0.65, 1.15)
const QUICK_OPENING: float = 0.45
## How far a bullet is followed into the sky.
const MOST_WAY: float = 70.0
## Until the camera has caught up with the bullet.
const CATCH_UP: float = 0.45
const VIEW: float = 58.0
## How far from the bullet, at the start and at the end.
const BEHIND: Vector2 = Vector2(0.6, 3.0)
## Degrees around the bullet at the end, 180 is right in front of it. The first
## with enough space is taken, so it is less with a wall behind the target.
const AROUND: Array[float] = [138.0, 118.0, 95.0, 62.0]
## The bullet, and then the body, is never further from the middle of the picture
## than this, in degrees: when it leaves the gun, and once the camera has caught
## up and looks for whoever fired. In between it gets to the very middle.
const MOST_ASIDE: Vector2 = Vector2(24.0, 5.0)
const BAR: float = 0.09
## Metres per second for the body of whoever it kills.
const PUSH: float = 14.0
## The fall starts this slowly, and is back to normal after so many seconds.
const SLOW: float = 0.2
const SLOW_TIME: float = 1.0
const WAVE_EVERY: float = 0.09
const WAVE_TIME: float = 0.55

static var _wave: Mesh = BulletEffects.shape(QuadMesh.new(), preload("res://player/view/air_wave.gdshader"))

@export var player: Player
@export var hud: CanvasLayer
@export var feed: KillFeed
@export var debug: DebugOverlay

## RemoteBody or TargetDummy, or null for a bullet that hit nobody.
var _victim: Node3D
var _kills: bool = false
## At the end of a DeathReplay, which has the screen and hides the players.
var _quick: bool = false
## Whoever fired. Only another than player in a quick one.
var _gunner: Player
var _gunner_color: Color
## What it hit when it is not somebody, for the sparks.
var _wall: Vector3
var _from: Vector3
var _to: Vector3
var _at: Vector3
var _way: Vector3
## How far it goes around, in radians. Less than 0 is the other way.
var _around: float = 1.0
## From the straight way of the bullet to where the gun is drawn.
var _aside: Vector3 = Vector3.ZERO
var _last_wave: float = 0.0
var _shake: float = 0.0
var _fallen: FallenBody
var _shooter: ShooterFigure
## Nobody is shown when there is no gun to show, or no space.
var _opening: float = 0.0
var _beside: float = 0.0
## Share of the way out to its place that walls leave to the camera.
var _space: float = 1.0
var _noise: FastNoiseLite = FastNoiseLite.new()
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
var _picture: ColorRect = ColorRect.new()
var _lens: ShaderMaterial = ShaderMaterial.new()


func _ready() -> void:
	process_priority = 50  # After everything that moves.
	add_child(_camera)
	_bullet = _new_bullet()
	add_child(_bullet)
	_trail = BulletEffects.new_trail(self)
	add_child(_layer)
	_lens.shader = preload("res://player/view/bullet_view.gdshader")
	_picture.material = _lens
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_picture)
	_noise.frequency = 0.06
	for i: int in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		_layer.add_child(bar)
		_bars.append(bar)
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
	if is_playing() or DeathReplay.playing or from.distance_to(to) < 0.3:
		return
	_quick = false
	_gunner = player
	_gunner_color = Net.color_of(Net.match_.local_id) if Net.is_online() else Color(0.62, 0.64, 0.68)
	_begin(victim, from, to, at, kills, wall)


## A short one that kills, out of the eyes of a copy of whoever fired. others are
## the nodes that stand still meanwhile. Stays until finish().
func play_quick(gunner: Player, color: Color, victim: RemoteBody, from: Vector3, to: Vector3, at: Vector3, others: Array[Node]) -> void:
	if is_playing() or from.distance_to(to) < 0.3:
		return
	_quick = true
	_gunner = gunner
	_gunner_color = color
	for one: Node in others:
		_stop(one)
	_begin(victim, from, to, at, true, Vector3.ZERO)


func _begin(victim: Node3D, from: Vector3, to: Vector3, at: Vector3, kills: bool, wall: Vector3) -> void:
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
	_flight = QUICK.x if _quick else minf(FLIGHT_TIME.x + FLIGHT_TIME.y * from.distance_to(to), MOST_FLIGHT)
	_start = _before.global_transform
	_start_view = _before.fov
	_last_wave = -INF
	_shake = 0.0
	_fallen = null
	_space = 1.0
	if not _quick:
		_stop_everything()
	if victim:
		victim.call(&"hold", at)
	_around = _roomiest_turn()
	_leave_gun(from)
	_opening = 0.0
	if _shooter:
		_beside = _roomiest(_from + _aside, BESIDE, BESIDE_FAR, [signf(_around)], 0.1)
		if _in_front_of_walls(_from + _aside, _beside_eye(_from + _aside)).distance_to(_from + _aside) > 1.1:
			_opening = QUICK_OPENING if _quick else OPENING
			_flight += _opening
	_layer.layer = hud.layer - 1 if _quick else hud.layer
	if not _quick:
		player.input.is_still = true
		hud.hide()
		debug.covered = true
	_camera.current = true
	_show_parts(true)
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
	if is_instance_valid(_gunner):
		(_gunner.get_node(^"PlayerView") as Node3D).show()
	if is_instance_valid(_fallen):
		_fallen.pace = 1.0
	if is_instance_valid(_shooter):
		_shooter.queue_free()
	_show_parts(false)
	if is_instance_valid(_before):
		_before.current = true
	if _quick:
		return
	hud.show()
	debug.covered = false
	player.input.is_still = false


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if is_playing() and not _quick and (event.is_action_pressed(&"open_menu") or event.is_action_pressed(&"open_weapons")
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
		if sound is AudioStreamPlayer and sound.name in RemotePlayer.PRIVATE_SOUNDS:
			(sound as AudioStreamPlayer).stop()
		if (sound is AudioStreamPlayer or sound is AudioStreamPlayer3D) and sound.get(&"playing") and not _loops(sound.get(&"stream") as AudioStream):
			sound.process_mode = Node.PROCESS_MODE_ALWAYS
			_sounding.append(sound)


static func _loops(stream: AudioStream) -> bool:
	return stream is AudioStreamWAV and (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED


func _process(delta: float) -> void:
	if not is_playing():
		return
	_time += delta
	if _time >= _length() and not _quick:
		finish()
		return
	if is_instance_valid(_shooter):
		_shooter.kick(minf(_time / 0.05, 1.0) * exp(-5.0 * maxf(0.0, _time - 0.12)))
	if _time > CATCH_UP * 0.3:
		# The own gun would be in the way, and has sparks at the target.
		(_gunner.get_node(^"PlayerView") as Node3D).hide()
		if _gunner.has_node(^"OwnShadow"):
			(_gunner.get_node(^"OwnShadow") as Node3D).hide()
		if is_instance_valid(_shooter):
			# As soon as the view is out of their head.
			_shooter.visible = _camera.global_position.distance_to(_start.origin) > 0.6
	if _time >= _flight and not _landed:
		_land()
	_place(delta)


func _length() -> float:
	if _quick:
		return QUICK.x + QUICK.y
	return _flight + (AFTER_TIME.x if _kills else AFTER_TIME.y)


## The bullet sets off where the gun is drawn, with a puff of smoke, and someone
## with the same gun stays there to look back at.
func _leave_gun(eye: Vector3) -> void:
	_aside = Vector3.ZERO
	_shooter = null
	var weapons := _gunner.get_node(^"PlayerView/Camera3D/WeaponView")
	for one: Array in [["Gun", &"rifle", WeaponHolder.Kit.GUN], ["Shotgun", &"rifle", WeaponHolder.Kit.SHOTGUN], ["Sniper", &"sniper", WeaponHolder.Kit.SNIPER]]:
		# Not by what is drawn: a scope hides the gun behind it.
		if _gunner.weapons.data.kit != one[2]:
			continue
		var gun := weapons.get_node(one[0] as String) as Node3D
		var muzzle := (gun.get_node(^"Muzzle") as Node3D).global_position
		if absf(_way.y) < 0.95:
			var model := gun.get_node(^"Model") as Node3D
			_shooter = ShooterFigure.stand(self, _gunner, _gunner_color, _way, model, one[1], BodyModel.STOCKS[one[2]])
			_shooter.hide()
			var place := model.transform.affine_inverse() * (gun.get_node(^"Muzzle") as Node3D).position
			muzzle = _shooter.on_weapon(place)
			_shooter.flash(place, FLASH_TIME)
		elif not gun.is_visible_in_tree():
			continue
		if muzzle.distance_to(eye) < 1.5:
			_from = eye + _way * clampf((muzzle - eye).dot(_way), 0.2, eye.distance_to(_to) * 0.4)
			_aside = (muzzle - _from).limit_length(0.6)
	_puff(_from + _aside + _way * 0.25, 0.7, Color(1.0, 0.86, 0.62), Color(0.80, 0.80, 0.82), 0.9 if _shooter else 0.5)


## Where the camera stands to see whoever fired.
func _beside_eye(bullet: Vector3) -> Vector3:
	return bullet + (-_way).rotated(_up(), _beside) * BESIDE_FAR + _up() * 0.1


func _land() -> void:
	_landed = true
	_bullet.hide()
	var shot := ShotResult.new()
	shot.from = _from
	shot.to = _to
	shot.normal = -_way if _victim else _wall
	shot.hit_something = true
	shot.damage = 1.0 if _victim else 0.0
	if shot.normal:
		BulletEffects.show(self, _to - _way * 0.3, shot, true)
		_ripple(_to, 1.6 if _kills else 0.9, 1.0)
		_shake = 1.0 if _kills else 0.4
	if not _kills or not is_instance_valid(_victim):
		return
	_ripple(_to, 3.2, 0.7)
	BloodEffects.spray(self, _to, _way, 3.0, true)
	if GameSettings.is_on(GameSettings.IMPACTS):
		_puff(_to - _way * 0.1, 1.5, Color(1.0, 0.86, 0.66), Color(0.75, 0.72, 0.70), 0.6)
	_fallen = _victim.call(&"release", Vector3.ZERO)
	if _fallen:
		_fallen.strike(_to, _way * PUSH)


## Sparks and smoke that face the camera.
func _puff(at: Vector3, size: float, spark: Color, smoke: Color, seconds: float) -> void:
	var puff := BulletEffects.burst(self, at, size)
	puff.set_instance_shader_parameter(&"spark_color", spark)
	puff.set_instance_shader_parameter(&"dust_color", smoke)
	puff.set_instance_shader_parameter(&"dust", 0.5)
	_age(puff, seconds)


## A ring of air around the way of the bullet.
func _ripple(at: Vector3, size: float, strength: float) -> void:
	var wave := BulletEffects.add(self, _wave)
	wave.look_at_from_position(at, at + _way, _up())
	wave.scale = Vector3.ONE * size
	wave.set_instance_shader_parameter(&"strength", strength)
	_age(wave, WAVE_TIME)


func _age(effect: MeshInstance3D, seconds: float) -> void:
	var tween := effect.create_tween()
	tween.tween_method(func(age: float) -> void: effect.set_instance_shader_parameter(&"age", age), 0.0, 1.0, seconds)
	tween.tween_callback(effect.queue_free)


func _up() -> Vector3:
	return Vector3.UP if absf(_way.y) < 0.95 else Vector3.RIGHT


func _place(delta: float) -> void:
	var share := clampf((_time - _opening) / (_flight - _opening), 0.0, 1.0)
	# Leaves the gun at full speed and gets slower on the way.
	var gone := lerpf(share, 1.0 - (1.0 - share) * (1.0 - share), 0.5)
	# It creeps out of it first, when you are shown.
	var opened := clampf(_time / _opening, 0.0, 1.0) if _opening else 1.0
	if _opening:
		var crept := minf(OPENING_WAY / _from.distance_to(_to), OPENING_SHARE) * opened
		gone = lerpf(crept, 1.0, gone * smoothstep(0.0, 0.25, share))
	var bullet := _from.lerp(_to, gone) + _aside * (1.0 - smoothstep(0.0, 0.35, gone))
	var after := maxf(0.0, _time - _flight)
	var flat := _up()
	_bullet.global_position = bullet
	_bullet.rotate_object_local(Vector3.FORWARD, delta * 14.0)
	# Bigger while it is far ahead, or you would lose it.
	_bullet.scale = Vector3.ONE * maxf(lerpf(1.0, 1.9, share), clampf(_camera.global_position.distance_to(bullet) * 0.8, 1.0, 5.0))
	if GameSettings.is_on(GameSettings.BULLET_TRAILS) and gone > 0.02:
		# Stays for a while, so you see where it came from.
		_trail.show()
		_trail.set_instance_shader_parameter(&"strength", 0.45 * (1.0 - smoothstep(0.3, 1.3, after)))
		BulletEffects.stretch_trail(_trail, _from + _aside, bullet)
	if not _landed and _time - _last_wave > WAVE_EVERY:
		_last_wave = _time
		_ripple(bullet - _way * 0.05, lerpf(0.35, 0.8, share), lerpf(0.2, 0.9, share))

	var swing := smoothstep(0.25, 1.0, share)
	var far := lerpf(BEHIND.x, BEHIND.y, swing)
	var back := (-_way).rotated(flat, lerpf(deg_to_rad(8.0) * signf(_around), _around, swing) + after * 0.07 * signf(_around))
	var eye := bullet + back * (far + after * 0.3) + flat * lerpf(0.10, 0.45, swing)
	# Walls push it in at once and let it out again slowly.
	var free := _in_front_of_walls(bullet, eye).distance_to(bullet) / bullet.distance_to(eye)
	_space = minf(free, _space + delta * 1.5)
	eye = bullet.lerp(eye, _space)
	if _opening:
		eye = _in_front_of_walls(bullet, _beside_eye(bullet)).lerp(eye, smoothstep(0.0, 0.35, share))
	var joined := smoothstep(0.0, 1.0, clampf(_time / minf(CATCH_UP, _flight * 0.5), 0.0, 1.0))
	eye = _start.origin.lerp(eye, joined)
	var middle := bullet
	if is_instance_valid(_fallen):
		middle = bullet.lerp(_fallen.middle(), smoothstep(0.1, 0.9, after))
		_fallen.pace = lerpf(SLOW, 1.0, smoothstep(0.25, SLOW_TIME, after))
	# Out of your eyes at first. At the end a little back along its way, to have
	# whoever fired in view too.
	var ahead := -_start.basis.z
	if _opening and share <= 0.0:
		ahead = (_from + _aside - _way * 0.8 - eye).normalized()
	elif joined >= 1.0:
		ahead = (middle - _way * far * 0.6 * maxf(0.0, -cos(_around)) * smoothstep(0.6, 1.0, share) - eye).normalized()
	var most := lerpf(MOST_ASIDE.x, OPENING_ASIDE, joined) if _opening else MOST_ASIDE.x * (1.0 - joined) if joined < 1.0 else MOST_ASIDE.y
	if _opening and joined >= 1.0:
		most = lerpf(OPENING_ASIDE, MOST_ASIDE.y, smoothstep(0.0, 0.2, share))
	ahead = _keep_near(ahead, (middle - eye).normalized(), deg_to_rad(most))
	var chase := Transform3D(Basis.looking_at(ahead, flat), eye)
	# A tilted head straightens up.
	var tilt := _start.basis.y.signed_angle_to(Basis.looking_at(-_start.basis.z, flat).y, -_start.basis.z) if absf(_start.basis.z.dot(flat)) < 0.98 else 0.0
	chase.basis = chase.basis * Basis(Vector3.BACK, tilt * (1.0 - joined))
	_shake = maxf(0.0, _shake - delta / 0.6)
	var shake := _shake * _shake * CameraFeel.wanted()
	var shaken := Vector3(_noise.get_noise_2d(_time * 400.0, 0.0), _noise.get_noise_2d(_time * 400.0, 90.0), _noise.get_noise_2d(_time * 400.0, 180.0)) * shake
	_camera.global_transform = chase * Transform3D(Basis.from_euler(shaken * Vector3(0.05, 0.05, 0.12)), shaken * 0.12)
	# Opens up while it catches up, and closes in on the hit.
	_camera.fov = lerpf(_start_view, VIEW, joined) + 14.0 * sin(PI * joined) - 7.0 * _shake * _shake

	var closed := smoothstep(0.0, 0.3, _time) * (1.0 if _quick else smoothstep(0.0, 0.25, _length() - _time))
	_lens.set_shader_parameter(&"rush", sin(PI * sqrt(share)) * (1.0 - 0.6 * swing))
	_lens.set_shader_parameter(&"hit", _shake * _shake if _landed else 0.0)
	_lens.set_shader_parameter(&"shown", closed)
	var screen := get_viewport().get_visible_rect().size
	for i: int in 2:
		_bars[i].size = Vector2(screen.x, screen.y * BAR * closed)
		_bars[i].position = Vector2(0.0, 0.0 if i == 0 else screen.y - _bars[i].size.y)


## Turns a direction so far that it is at most this many radians from another.
static func _keep_near(way: Vector3, to: Vector3, most: float) -> Vector3:
	var off := to.angle_to(way)
	return way if off <= most else to.slerp(way, most / off).normalized()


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


## As far around as there is space for the camera at the end, in radians.
func _roomiest_turn() -> float:
	return _roomiest(_to, AROUND, BEHIND.y, [1.0, -1.0], 0.45)


## The first of these turns around a point with enough space for the camera, or
## the one with the most.
func _roomiest(at: Vector3, turns: Array[float], far: float, sides: Array[float], up: float) -> float:
	var best := deg_to_rad(turns[-1]) * sides[0]
	var most := 0.0
	for degrees: float in turns:
		for side: float in sides:
			var turn := deg_to_rad(degrees) * side
			var room := _in_front_of_walls(at, at + (-_way).rotated(_up(), turn) * far + _up() * up).distance_to(at)
			if room > most + 0.1:
				most = room
				best = turn
		if most > far * 0.95:
			break
	return best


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
