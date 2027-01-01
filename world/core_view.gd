class_name CoreView
extends Node3D
## Shows the core of Core Run while nobody holds it, the kickoff and the goals.
## In Bedlam there is one for each bludger and one for the snitch, see of().
## Only reads the rules. Clients hear of a goal or a kickoff only by a new
## stage, so this looks for changes by itself.

## The golden ball with wings, for now. models/core.tscn is the ball in a steel
## cage: put it here instead and everything else still fits.
const MODEL: PackedScene = preload("res://models/snitch.tscn")
## The ball in a steel cage, glowing in a colour of no team.
const BLUDGER: PackedScene = preload("res://models/core.tscn")
const BLUDGER_COLOR: Color = Color(0.45, 1.0, 0.62)
## The snitch of Bedlam flies on top of its route, so its trail is longer.
const SNITCH_TRAIL_TIME: float = 0.3
const GOLD: Color = Color(1.0, 0.72, 0.34)
## The trail: seconds it lasts, metres wide, and from which speed on.
const TRAIL_TIME: float = 0.17
const TRAIL_WIDTH: float = 0.48
const TRAIL_FROM: float = 5.0
const TRAIL_FULL: float = 16.0
## Between two points of the trail, and what counts as a jump, in metres.
const TRAIL_STEP: float = 0.12
const JUMP: float = 5.0
## Slower than this it lies still and gets its beam.
const STILL_SPEED: float = 1.0
## After a throw it keeps the team's colour for about this long.
const TINT_TIME: float = 1.1
const MOST_SPIN: float = 17.0
## Of the square under core_floor.gdshader.
const FLOOR_SIZE: float = 5.0
const RING_FROM: float = 4.3
const RING_TO: float = 0.55
const KICKOFF_BEAM: Vector2 = Vector2(0.9, 32.0)
const LYING_BEAM: Vector2 = Vector2(0.5, 6.0)
const LIGHT: float = 1.3
const LIGHT_RANGE: float = 5.0
const SPARKS: int = 150
## Bounces: a change of speed in m/s, and seconds between two sounds.
const BOUNCE_FROM: float = 1.8
const BOUNCE_LOUD: float = 14.0
const BOUNCE_WAIT: float = 0.11

## Every effect of a kind shares one material. The colours are set per mesh.
static var _trail_material: ShaderMaterial = _material(preload("res://models/core_trail.gdshader"))
static var _beam_material: ShaderMaterial = _material(preload("res://models/core_beam.gdshader"))
static var _floor_material: ShaderMaterial = _material(preload("res://models/core_floor.gdshader"))
static var _shock_material: ShaderMaterial = _material(preload("res://models/core_shock.gdshader"))
static var _wave_material: ShaderMaterial = _material(preload("res://models/core_wave.gdshader"))
static var _spark_material: ShaderMaterial = _material(preload("res://models/core_sparks.gdshader"))
static var _flash_material: ShaderMaterial = _flash_halo()

## Null for the core of Core Run.
var _core: CoreRun = null
var _scene: PackedScene = MODEL
## Of the model as it was made.
var _size: float = 1.0
## Its own colour, when it is in no team's hands.
var _rest: Color = GOLD
## Only one of several beeps and has the big beam.
var _leads: bool = true
var _trail_time: float = TRAIL_TIME
var _model: Node3D
var _parts: Array[GeometryInstance3D] = []
## Null if the model has none.
var _wings: GeometryInstance3D
var _flap: float = 1.0
var _light: OmniLight3D
var _path_ahead: FlightPath = FlightPath.new()
var _trail: MeshInstance3D
var _ribbon: ImmediateMesh = ImmediateMesh.new()
var _beam: MeshInstance3D
var _floor: MeshInstance3D
var _bounce: AudioStreamPlayer3D
var _sounds: Dictionary[StringName, AudioStreamPlayer] = {}

var _stage: int = -1
var _seconds: int = 0
var _was: Vector3
var _seen: bool = false
var _velocity: Vector3
## Below 0 it has only just stopped, or is at the top of its way.
var _lying: float = -0.5
var _thrown_tint: Color = GOLD
var _since_held: float = 100.0
var _tint: Color = GOLD
## Newest last, with the age of each.
var _path: PackedVector3Array = []
var _ages: PackedFloat32Array = []

# The burst. There is never more than one.
var _burst: Node3D
var _shocks: Array[MeshInstance3D] = []
var _wave: MeshInstance3D
var _sparks: MultiMeshInstance3D
var _flash: MeshInstance3D
var _burst_age: float = INF
var _burst_time: float = 1.0
var _burst_reach: float = 1.0
var _burst_light: float = 0.0

# For the sound of a bounce, tick by tick.
var _speed_before: Vector3
var _speed_then: Vector3
var _loose_ticks: int = 0
var _quiet: float = 0.0


func _ready() -> void:
	process_priority = 30  # After the players have been moved.
	if _core == null:
		_core = Net.match_.rules.core
	_tint = _rest
	_thrown_tint = _rest
	var model := _scene.instantiate() as Node3D
	model.scale = Vector3.ONE * _size
	_model = Node3D.new()  # Turned every frame, which would undo a size.
	_model.add_child(model)
	add_child(_model)
	_parts.assign(_model.find_children("*", "GeometryInstance3D", true, false))
	_wings = model.get_node_or_null(^"Wings") as GeometryInstance3D
	_model.visible = false
	_light = OmniLight3D.new()
	_light.omni_range = LIGHT_RANGE
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)
	_trail = _add(_ribbon, _trail_material, self)
	_beam = _add(_square(1.0), _beam_material, self)
	_beam.custom_aabb = AABB(Vector3(-3.0, 0.0, -3.0), Vector3(6.0, KICKOFF_BEAM.y, 6.0))
	_floor = _add(_square(FLOOR_SIZE), _floor_material, self)
	_floor.rotation.x = -PI * 0.5
	add_child(_path_ahead)
	_add_burst()
	_add_sounds()


func _process(delta: float) -> void:
	var now := _core.stage
	var place := _core.shown_place()
	var loose := _core.is_loose() and now != CoreRun.Stage.SCORED
	if now != _stage:
		_on_stage(_stage, now)
		_stage = now
	_count_down()
	_follow(place, loose, delta)
	_color(loose, delta)
	_model.visible = loose
	if loose and _wings:
		_fly(place, delta)
	elif loose:
		_spin(place, delta)
	_draw_trail(place, loose, delta)
	_draw_floor(place, loose, delta)
	_draw_path_ahead(place, loose)
	_draw_burst(delta)
	_draw_light(place, loose)


## For one of several balls.
static func of(ball: CoreRun, leads: bool) -> CoreView:
	var view := CoreView.new()
	view._core = ball
	view._leads = leads
	if ball is Snitch:
		view._size = ball.tuning.radius / CoreRun.new().tuning.radius
		view._trail_time = SNITCH_TRAIL_TIME
	else:
		view._scene = BLUDGER
		view._rest = BLUDGER_COLOR
	return view


## The picture is smoothed, but a bounce has to be found in the real steps.
func _physics_process(delta: float) -> void:
	_quiet -= delta
	if _core.stage != CoreRun.Stage.LOOSE or _core.is_flying():  # Its turns are no bounces.
		_loose_ticks = 0
		return
	var speed := (_core.position - _core.previous_position) / Ticks.DELTA
	_loose_ticks += 1
	# Two ticks back, because the bounce itself is in the middle of one.
	if _loose_ticks > 3 and _quiet <= 0.0 and speed.length() < 80.0:
		var before := _speed_before
		var way := before.normalized()
		# Slower or faster along its way is only the network. Sideways or back is a hit.
		var hit := (speed - way * clampf(speed.dot(way), 0.0, before.length() * 1.5)).length()
		if before.length() > BOUNCE_FROM and hit > BOUNCE_FROM:
			_play_bounce(clampf(hit / BOUNCE_LOUD, 0.0, 1.0))
	_speed_before = _speed_then
	_speed_then = speed


## A fresh core to put in someone's hand, shining in this colour.
static func carried(tint: Color) -> Node3D:
	var model := (BLUDGER if Net.match_.rules.mode == MatchRules.Mode.BEDLAM else MODEL).instantiate() as Node3D
	for part: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		part.set_instance_shader_parameter(&"tint", vivid(tint))
	var wings := model.get_node_or_null(^"Wings") as GeometryInstance3D
	if wings:
		wings.set_instance_shader_parameter(&"fold", 1.0)
	return model


## The team colours are made for flat paint. Light has to be stronger.
static func vivid(color: Color) -> Color:
	if color.s < 0.2:
		return color.lightened(0.3)
	return Color.from_hsv(color.h, clampf(color.s * 1.28, 0.0, 0.92), 1.0)


func _on_stage(before: int, now: int) -> void:
	if now == CoreRun.Stage.WAITING:
		_seconds = 0
		_thrown_tint = _rest
	if before < 0:
		return  # Just joined, and whatever it was is over.
	if now == CoreRun.Stage.SCORED:
		_show_goal()
	elif before == CoreRun.Stage.WAITING and _leads:
		_start_burst(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), _ground() + Vector3.UP * 0.08), _rest, 4.2, 0.8, 0.35, 5.0, 8.0, 0.3)
		if _core.is_kickoff:
			_play(&"go")


func _show_goal() -> void:
	var color := vivid(MatchRules.TEAM_COLORS[_core.scoring_team])
	var hoop := _core.hoop_to_score_in(_core.scoring_team)
	var big := _core.goal_points > 1
	var at := Transform3D(Basis.IDENTITY, _core.position)
	var start := 1.0
	if hoop:
		at = hoop.global_transform.orthonormalized()
		start = hoop.radius
		hoop.flash(color, 2.0 if big else 1.0)
	_start_burst(at, color, 15.0 if big else 9.5, 1.7 if big else 1.25, 1.0 if big else 0.5, 24.0 if big else 15.0, 20.0 if big else 11.0, start)
	_play(&"goal")


## One beep for each second everybody waits.
func _count_down() -> void:
	if _stage != CoreRun.Stage.WAITING or not _core.is_kickoff or not _leads:
		return
	var seconds := ceili(_core.ticks_left * Ticks.DELTA)
	if seconds > 0 and seconds != _seconds:
		_seconds = seconds
		_play(&"countdown")


## Its speed on this screen.
func _follow(place: Vector3, loose: bool, delta: float) -> void:
	if not loose:
		_seen = false
		_velocity = Vector3.ZERO
		_path.clear()
		_ages.clear()
		return
	if not _seen or place.distance_to(_was) > JUMP:
		_seen = true
		_velocity = Vector3.ZERO
		_path.clear()
		_ages.clear()
	elif delta > 0.0:
		_velocity = _velocity.lerp((place - _was) / delta, 1.0 - exp(-30.0 * delta))
	_was = place


func _color(loose: bool, delta: float) -> void:
	if _core.stage == CoreRun.Stage.CARRIED:
		_thrown_tint = vivid(MatchRules.TEAM_COLORS[Net.team_of(_core.holder)]) if Net.roster.has(_core.holder) else _rest
		_since_held = 0.0
	else:
		_since_held += delta
	if not loose:
		return
	_tint = _thrown_tint.lerp(_rest, smoothstep(TINT_TIME * 0.6, TINT_TIME * 1.6, _since_held))
	for part: GeometryInstance3D in _parts:
		part.set_instance_shader_parameter(&"tint", _tint)
	_trail.set_instance_shader_parameter(&"tint", _tint)


## With wings it does not roll. It looks where it flies and beats them slower
## when it lies still.
func _fly(place: Vector3, delta: float) -> void:
	_model.global_position = place
	var still := _core.stage == CoreRun.Stage.LOOSE and _velocity.length() < STILL_SPEED
	_flap = move_toward(_flap, 0.3 if still else 1.0, delta * 3.0)
	_wings.set_instance_shader_parameter(&"flap", _flap)
	var ahead := Vector3(_velocity.x, _velocity.y * 0.5, _velocity.z)
	if Vector2(ahead.x, ahead.z).length() > STILL_SPEED:
		var goal := Basis.looking_at(ahead)
		_model.global_basis = _model.global_basis.slerp(goal, 1.0 - exp(-14.0 * delta)).orthonormalized()
	else:
		var level := Basis(Vector3.UP, _model.global_rotation.y + 0.5 * delta)
		_model.global_basis = _model.global_basis.slerp(level, 1.0 - exp(-6.0 * delta)).orthonormalized()


func _spin(place: Vector3, delta: float) -> void:
	_model.global_position = place
	var speed := _velocity.length()
	var axis := Vector3.UP.cross(_velocity)
	if axis.length() > 0.5:
		# As if it rolled, but not so fast that it turns into a blur.
		var turn := MOST_SPIN * (1.0 - exp(-speed / _core.tuning.radius / MOST_SPIN))
		_model.global_basis = (Basis(axis.normalized(), turn * delta) * _model.global_basis).orthonormalized()
	elif _core.stage == CoreRun.Stage.WAITING:
		_model.rotate_y(2.4 * delta)


func _draw_trail(place: Vector3, loose: bool, delta: float) -> void:
	for i: int in _ages.size():
		_ages[i] += delta
	# One point beyond the end stays, so that it does not end in steps.
	while _ages.size() > 1 and _ages[1] > _trail_time:
		_ages.remove_at(0)
		_path.remove_at(0)
	var bright := smoothstep(TRAIL_FROM, TRAIL_FULL, _velocity.length())
	_ribbon.clear_surfaces()
	if not loose:
		_trail.visible = false
		return
	if _path.is_empty() or _path[-1].distance_to(place) > TRAIL_STEP:
		_path.append(place)
		_ages.append(0.0)
	var camera := get_viewport().get_camera_3d()
	_trail.visible = bright > 0.01 and _path.size() > 1 and camera != null
	if not _trail.visible:
		return
	_trail.set_instance_shader_parameter(&"strength", bright)
	var eye := camera.global_position
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var count := _path.size()
	for i: int in count + 1:
		var at := _path[i] if i < count else place
		var before := _path[maxi(i - 1, 0)]
		var after := _path[i + 1] if i + 1 < count else place
		var age := clampf(_ages[i] / _trail_time, 0.0, 1.0) if i < count else 0.0
		var way := after - before
		var side := way.cross(eye - at)
		side = side.normalized() if side.length() > 0.0001 else camera.global_basis.x
		side *= TRAIL_WIDTH * _size * 0.5 * (1.0 - 0.65 * age)
		_ribbon.surface_set_uv(Vector2(age, 0.0))
		_ribbon.surface_add_vertex(at + side)
		_ribbon.surface_set_uv(Vector2(age, 1.0))
		_ribbon.surface_add_vertex(at - side)
	_ribbon.surface_end()


func _draw_path_ahead(place: Vector3, loose: bool) -> void:
	# There is one path to show. The many of Bedlam would only be a tangle.
	if loose and _core == Net.match_.rules.core and _core.is_flying() and GameSettings.is_on(GameSettings.SNITCH_PATH):
		_path_ahead.draw(place, _core.route, _core.next_route)
	else:
		_path_ahead.visible = false


## At a kickoff a beam from the sky and a ring that closes in. Later a small
## beam wherever the core lies still.
func _draw_floor(place: Vector3, loose: bool, delta: float) -> void:
	var still := loose and _core.stage == CoreRun.Stage.LOOSE and _velocity.length() < STILL_SPEED
	_lying = move_toward(_lying, 1.0, delta * 2.5) if still else move_toward(_lying, -0.5, delta * 8.0)
	if _core.stage == CoreRun.Stage.WAITING and (_leads or not _core.is_kickoff) and not _core is Snitch:
		var total := _core.tuning.kickoff_time * (1.0 if _core.is_kickoff else 0.5)
		var left := clampf(_core.ticks_left * Ticks.DELTA / total, 0.0, 1.0)
		var bright := smoothstep(1.0, 0.9, left)
		_place_floor(_ground(), KICKOFF_BEAM, bright, lerpf(RING_TO, RING_FROM, left), 1.0)
	elif _lying > 0.0 and loose and not _core is Snitch:
		var run := fposmod(Time.get_ticks_msec() * 0.0006, 1.0)
		_place_floor(place + Vector3.DOWN * _core.tuning.radius, LYING_BEAM, _lying, 0.55 + 1.3 * run, 0.8 * (1.0 - run) * minf(run * 6.0, 1.0))
	else:
		_beam.visible = false
		_floor.visible = false


func _place_floor(at: Vector3, beam: Vector2, strength: float, ring: float, ring_strength: float) -> void:
	_beam.visible = strength > 0.01
	_floor.visible = _beam.visible
	_beam.global_position = at
	_floor.global_position = at + Vector3.UP * 0.03
	for part: MeshInstance3D in [_beam, _floor]:
		part.set_instance_shader_parameter(&"tint", _tint)
		part.set_instance_shader_parameter(&"strength", strength)
	_beam.set_instance_shader_parameter(&"width", beam.x)
	_beam.set_instance_shader_parameter(&"height", beam.y)
	_floor.set_instance_shader_parameter(&"ring", ring)
	_floor.set_instance_shader_parameter(&"ring_strength", ring_strength)


func _ground() -> Vector3:
	return _core.points.core_start


## The rings run in the XY plane of at. start is how far from the middle the
## sparks begin.
func _start_burst(at: Transform3D, color: Color, reach: float, time: float, share: float, speed: float, light: float, start: float) -> void:
	_burst.global_transform = at
	_burst_age = 0.0
	_burst_time = time
	_burst_reach = reach
	_burst_light = light
	_light.light_color = color
	for part: GeometryInstance3D in [_shocks[0], _shocks[1], _wave, _sparks, _flash]:
		part.set_instance_shader_parameter(&"tint", color)
		part.set_instance_shader_parameter(&"seed", randf() * 10.0)
	_sparks.set_instance_shader_parameter(&"share", share)
	_sparks.set_instance_shader_parameter(&"speed", speed)
	_sparks.set_instance_shader_parameter(&"start", start)
	_sparks.set_instance_shader_parameter(&"one_side", 1.0 if start < 1.0 else 0.0)
	# A landing is only a ring and sparks. A big goal has a second ring.
	_wave.visible = start >= 1.0
	_shocks[1].visible = share > 0.9
	_burst.visible = true


func _draw_burst(delta: float) -> void:
	if not _burst.visible:
		return
	_burst_age += delta
	var share := _burst_age / _burst_time
	if _burst_age > maxf(_burst_time, 1.7):
		_burst.visible = false
		_burst_light = 0.0
		return
	_shocks[0].scale = Vector3.ONE * _burst_reach
	_shocks[0].set_instance_shader_parameter(&"age", clampf(share, 0.0, 1.0))
	_shocks[1].scale = Vector3.ONE * _burst_reach * 0.7
	_shocks[1].set_instance_shader_parameter(&"age", clampf(share * 1.25 - 0.22, 0.0, 1.0))
	_wave.scale = Vector3.ONE * _burst_reach * 0.55 * (1.0 - pow(1.0 - clampf(share * 1.3, 0.0, 1.0), 2.5))
	_wave.set_instance_shader_parameter(&"age", clampf(share * 1.3, 0.0, 1.0))
	_sparks.set_instance_shader_parameter(&"seconds", _burst_age)
	var flash := clampf(1.0 - _burst_age / 0.32, 0.0, 1.0)
	_flash.visible = flash > 0.0
	_flash.scale = Vector3.ONE * maxf(0.01, _burst_reach * 0.85 * flash * (2.0 - flash))


## One light for everything. While a goal bursts the core is not there.
func _draw_light(place: Vector3, loose: bool) -> void:
	var glow := _burst_light * pow(clampf(1.0 - _burst_age / 0.9, 0.0, 1.0), 2.0) if _burst.visible else 0.0
	if glow > LIGHT or not loose:
		_light.light_energy = glow
		_light.omni_range = _burst_reach * 2.2
		_light.global_position = _burst.global_position + _burst.global_basis.z * (1.0 if _burst_reach < 5.0 else 0.0)
	else:
		_light.light_energy = LIGHT * _size
		_light.omni_range = LIGHT_RANGE * _size
		_light.light_color = _tint
		_light.global_position = place + Vector3.UP * 0.35
	_light.visible = _light.light_energy > 0.01


func _play_bounce(strength: float) -> void:
	_quiet = BOUNCE_WAIT
	if _bounce.stream == null:
		return
	_bounce.global_position = _core.position
	_bounce.volume_db = lerpf(-16.0, 0.0, sqrt(strength))
	_bounce.pitch_scale = randf_range(0.93, 1.07) * lerpf(1.12, 0.95, strength)
	_bounce.play()


func _play(title: StringName) -> void:
	if _sounds[title].stream:
		_sounds[title].play()


func _add_sounds() -> void:
	_bounce = AudioStreamPlayer3D.new()
	_bounce.stream = _sound(&"bounce")
	_bounce.unit_size = 8.0
	_bounce.bus = Sounds.EFFECTS
	_bounce.max_distance = 60.0
	add_child(_bounce)
	for title: StringName in [&"goal", &"countdown", &"go"]:
		var player := AudioStreamPlayer.new()
		player.stream = _sound(title)
		player.bus = Sounds.INTERFACE
		player.volume_db = -4.0 if title == &"goal" else -10.0
		add_child(player)
		_sounds[title] = player


static func _sound(title: StringName) -> AudioStream:
	var path := "res://audio/core_%s.wav" % title
	return load(path) if ResourceLoader.exists(path) else null


## Made once and kept, so that nothing has to be built in the middle of a goal.
func _add_burst() -> void:
	_burst = Node3D.new()
	_burst.visible = false
	add_child(_burst)
	for i: int in 2:
		_shocks.append(_add(_square(1.0), _shock_material, _burst))
	var bubble := SphereMesh.new()
	bubble.radius = 1.0
	bubble.height = 2.0
	bubble.radial_segments = 48
	bubble.rings = 24
	_wave = _add(bubble, _wave_material, _burst)
	_flash = _add(_square(1.0), _flash_material, _burst)
	_flash.extra_cull_margin = 4.0
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _square(1.0)
	many.instance_count = SPARKS
	for i: int in SPARKS:
		many.set_instance_transform(i, Transform3D.IDENTITY)
	_sparks = MultiMeshInstance3D.new()
	_sparks.multimesh = many
	_sparks.material_override = _spark_material
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks.custom_aabb = AABB(Vector3.ONE * -16.0, Vector3.ONE * 32.0)
	_burst.add_child(_sparks)


## From -half to half, upright.
static func _square(half: float) -> QuadMesh:
	var square := QuadMesh.new()
	square.size = Vector2.ONE * half * 2.0
	return square


static func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


static func _flash_halo() -> ShaderMaterial:
	var material := _material(preload("res://models/core_halo.gdshader"))
	material.set_shader_parameter(&"radius", 1.0)
	material.set_shader_parameter(&"far_size", 0.0)
	material.set_shader_parameter(&"near_strength", 0.75)
	material.set_shader_parameter(&"strength", 1.6)
	return material


static func _add(mesh: Mesh, material: Material, parent: Node) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visible = false if parent is CoreView else true
	parent.add_child(part)
	return part
