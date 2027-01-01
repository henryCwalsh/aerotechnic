class_name BombView
extends Node3D
## Shows and sounds the bomb of Bomb defusal: on the back of whoever carries it,
## on the floor, ticking, and going off. Only reads the rules.

## Seconds between two beeps right after planting and at the end.
const BEEP_SLOW: float = 1.0
const BEEP_FAST: float = 0.13
const GLOW_FADE: float = 7.0
## On the back of a body that stands, seen from its feet.
const ON_BACK: Vector3 = Vector3(0.0, 1.24, 0.25)
const KEYS_EVERY: float = 0.32
const FIRE: Color = Color(1.0, 0.62, 0.25)

var _bomb: BombRun
var _model: BombModel = BombModel.new()
var _stage: int = -1
var _round: int = -1
var _state: int = -1
var _to_beep: float = 0.0
var _to_key: float = 0.0
var _seconds: int = 0
var _blast: Node3D
var _blast_age: float = 0.0
var _ball: MeshInstance3D
var _ring: MeshInstance3D
var _flash: OmniLight3D


func _ready() -> void:
	process_priority = 30  # After the players have been moved.
	_bomb = Net.match_.rules.bomb
	add_child(_model)
	_stage = _bomb.stage
	_round = _bomb.round_number
	_state = _bomb.bomb


func _process(delta: float) -> void:
	_place_model()
	_follow_rounds()
	_beep(delta)
	_type(delta)
	_age_blast(delta)


func _place_model() -> void:
	match _bomb.bomb:
		BombRun.Bomb.CARRIED:
			var player: Player = Net.match_.players.get(_bomb.carrier)
			# Your own back is never seen.
			_model.visible = player != null and _bomb.carrier != Net.match_.local_id and player.is_visible_in_tree()
			if _model.visible:
				var feet := player.previous_position.lerp(player.global_position, Engine.get_physics_interpolation_fraction())
				var turned := Basis(Vector3.UP, player.input.yaw)
				var low := player.motor.data.body_height / player.motor.tuning.stand_height
				_model.global_transform = Transform3D(turned * Basis(Vector3.RIGHT, PI * 0.5), feet + turned * (ON_BACK * Vector3(1.0, low, 1.0)))
		BombRun.Bomb.DROPPED, BombRun.Bomb.PLANTED, BombRun.Bomb.DEFUSED:
			_model.visible = true
			_model.global_transform = Transform3D(Basis(Vector3.UP, 0.6), _bomb.place + Vector3.UP * 0.005)
		_:
			_model.visible = false
	_model.light_color = Color(0.25, 1.0, 0.4) if _bomb.bomb == BombRun.Bomb.DEFUSED else Color(1.0, 0.16, 0.08)


func _follow_rounds() -> void:
	if _bomb.stage != _stage or _bomb.round_number != _round:
		_stage = _bomb.stage
		_round = _bomb.round_number
		match _stage:
			BombRun.Stage.LIVE:
				WorldSounds.tell(&"round_start", -9.0, 1.0, Sounds.INTERFACE)
			BombRun.Stage.PLANTED:
				_to_beep = 0.0
				WorldSounds.tell(&"bomb_planted", -8.0, 1.0, Sounds.INTERFACE)
			BombRun.Stage.OVER:
				var won := _bomb.winner == Net.team_of(Net.match_.local_id)
				WorldSounds.tell(&"round_won" if won else &"round_lost", -9.0, 1.0, Sounds.INTERFACE)
	if _bomb.bomb != _state:
		_state = _bomb.bomb
		match _state:
			BombRun.Bomb.EXPLODED:
				_go_off()
			BombRun.Bomb.DEFUSED:
				_model.glow = 1.0
				WorldSounds.at(Sounds.of(&"bomb_defused"), _bomb.place, 2.0, 12.0)
			BombRun.Bomb.DROPPED:
				WorldSounds.at(Sounds.of(&"bomb_drop"), _bomb.place, -4.0)
			BombRun.Bomb.CARRIED:
				if _bomb.carrier == Net.match_.local_id:
					WorldSounds.tell(&"bomb_taken", -8.0, 1.0, Sounds.INTERFACE)
	var left := _bomb.seconds_left()
	if left != _seconds and _bomb.stage == BombRun.Stage.FREEZE and left in [1, 2, 3]:
		WorldSounds.tell(&"bomb_key", -12.0, 0.8, Sounds.INTERFACE)
	_seconds = left


## Quicker and quicker. Ten seconds before the end it is nearly one tone.
func _beep(delta: float) -> void:
	_model.glow = maxf(0.0, _model.glow - delta * GLOW_FADE * (0.06 if _bomb.bomb == BombRun.Bomb.DEFUSED else 1.0))
	if _bomb.stage != BombRun.Stage.PLANTED:
		return
	_to_beep -= delta
	if _to_beep > 0.0:
		return
	var left := clampf(_bomb.ticks_left * Ticks.DELTA / _bomb.tuning.bomb_time, 0.0, 1.0)
	_to_beep = lerpf(BEEP_FAST, BEEP_SLOW, pow(left, 0.8))
	_model.glow = 1.0
	WorldSounds.at(Sounds.of(&"bomb_beep"), _bomb.place + Vector3.UP * 0.2, 0.0, 14.0, lerpf(1.12, 1.0, left))


## Whoever plants or defuses is heard from nearby.
func _type(delta: float) -> void:
	_to_key -= delta
	if _bomb.acting == 0 or _to_key > 0.0 or not Net.match_.players.has(_bomb.acting):
		return
	_to_key = KEYS_EVERY
	var at := Net.match_.players[_bomb.acting].global_position + Vector3.UP * 0.5
	var planting := _bomb.stage == BombRun.Stage.LIVE
	WorldSounds.at(Sounds.of(&"bomb_key" if planting else &"bomb_wire"), at, -5.0, 7.0, randf_range(0.94, 1.08))


# --- Going off ---

func _go_off() -> void:
	if _blast:
		_blast.queue_free()
	_blast = Node3D.new()
	add_child(_blast)
	_blast.global_position = _bomb.place + Vector3.UP * 0.6
	_blast_age = 0.0
	_ball = _shell(1.0, FIRE)
	_ring = _shell(1.0, Color(1.0, 0.86, 0.66))
	_flash = OmniLight3D.new()
	_flash.light_color = FIRE
	_flash.omni_range = 40.0
	_blast.add_child(_flash)
	_blast.add_child(_cloud(70, 1.1, Color(0.20, 0.18, 0.165), 2.4, Vector2(3.0, 11.0), 3.2))
	_blast.add_child(_cloud(90, 0.9, FIRE, 1.1, Vector2(5.0, 17.0), 1.1))
	WorldSounds.at(Sounds.of(&"bomb_blast"), _bomb.place, 8.0, 60.0)
	CameraFeel.blast(self, _bomb.place, 2.0)


func _shell(radius: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blast.add_child(part)
	return part


func _cloud(amount: int, size: float, color: Color, seconds: float, speed: Vector2, grow: float) -> CPUParticles3D:
	var cloud := CPUParticles3D.new()
	var puff := SphereMesh.new()
	puff.radius = size * 0.5
	puff.height = size
	puff.radial_segments = 8
	puff.rings = 4
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if color == FIRE else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.roughness = 1.0
	puff.material = material
	cloud.mesh = puff
	cloud.amount = amount
	cloud.one_shot = true
	cloud.explosiveness = 0.96
	cloud.lifetime = seconds
	cloud.direction = Vector3.UP
	cloud.spread = 85.0
	cloud.initial_velocity_min = speed.x
	cloud.initial_velocity_max = speed.y
	cloud.damping_min = 4.0
	cloud.damping_max = 9.0
	cloud.gravity = Vector3(0, 0.8, 0)
	cloud.scale_amount_min = 0.7
	cloud.scale_amount_max = 1.6
	var bigger := Curve.new()
	bigger.max_value = 4.0
	bigger.add_point(Vector2(0, 0.5))
	bigger.add_point(Vector2(1, grow))
	cloud.scale_amount_curve = bigger
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.95))
	fade.set_color(1, Color(color.darkened(0.4), 0.0))
	cloud.color_ramp = fade
	cloud.emitting = true
	return cloud


func _age_blast(delta: float) -> void:
	if _blast == null:
		return
	_blast_age += delta
	var reach := _bomb.tuning.bomb_blast
	var open := 1.0 - exp(-_blast_age * 9.0)
	_ball.scale = Vector3.ONE * maxf(0.05, reach.x * 0.75 * open)
	(_ball.material_override as StandardMaterial3D).albedo_color.a = clampf(1.0 - _blast_age / 0.55, 0.0, 1.0)
	_ring.scale = Vector3.ONE * maxf(0.05, reach.y * minf(1.0, _blast_age / 0.5))
	(_ring.material_override as StandardMaterial3D).albedo_color.a = clampf(0.35 * (1.0 - _blast_age / 0.5), 0.0, 1.0)
	_flash.light_energy = 14.0 * exp(-_blast_age * 5.0)
	if _blast_age > 4.0:
		_blast.queue_free()
		_blast = null
