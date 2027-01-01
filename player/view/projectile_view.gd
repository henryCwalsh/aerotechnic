class_name ProjectileView
extends Node3D
## Placeholder arrows, grenades and explosions.
## Only reads the simulation and never changes it.

## Projectiles fly along the crosshair, so their drawn path starts at the
## weapon and joins the real one over this distance.
const JOIN_DISTANCE: float = 6.0
const STUCK_ARROW_TIME: float = 5.0
const BLAST_TIME: float = 0.25

@export var arrow_hit_sound: AudioStream
@export var explosion_sound: AudioStream
@export var bounce_sound: AudioStream

var _shown: Dictionary[int, Node3D] = {}
## The shurikens and bolas, which are drawn elsewhere.
var _thrown: ThrownModels = ThrownModels.new()
## Where each one left the eye, and how far off to the side the weapon was.
var _starts: Dictionary[int, Vector3] = {}
var _offsets: Dictionary[int, Vector3] = {}

@onready var _player: Player = owner
@onready var _arrow: Node3D = $"../WeaponView/Bow/Arrow"
@onready var _muzzle: Marker3D = $"../WeaponView/Launcher/Muzzle"
@onready var _hand: ThrownView = $"../WeaponView/Thrown"


func _ready() -> void:
	add_child(_thrown)
	await _player.ready
	_player.weapons.projectile_hit.connect(_on_hit)
	_player.weapons.grenade_bounced.connect(func(at: Vector3) -> void: _play(bounce_sound, at, -10.0))


func _process(delta: float) -> void:
	if _player.weapons.data == null:
		return
	var fraction := Engine.get_physics_interpolation_fraction()
	var flying: Dictionary[int, bool] = {}
	for projectile: ProjectileData in _player.weapons.data.projectiles:
		flying[projectile.id] = true
		if not _shown.has(projectile.id):
			_add(projectile)
		var at := projectile.previous_position.lerp(projectile.position, fraction)
		var share := clampf(at.distance_to(_starts[projectile.id]) / JOIN_DISTANCE, 0.0, 1.0)
		at += _offsets[projectile.id] * (1.0 - share)
		if projectile.kind in ThrownModels.SCENES:
			_thrown.fly(_shown[projectile.id], projectile.kind, at, projectile.velocity, delta)
		else:
			_place(_shown[projectile.id], at, projectile.velocity)
	for id: int in _shown.keys():
		if not flying.has(id):
			if not _thrown.take_back(_shown[id]):
				_shown[id].queue_free()
			_shown.erase(id)
			_starts.erase(id)
			_offsets.erase(id)


func _add(projectile: ProjectileData) -> void:
	if projectile.kind in ThrownModels.SCENES:
		_shown[projectile.id] = _thrown.take(projectile.kind)
		_starts[projectile.id] = projectile.previous_position
		_offsets[projectile.id] = Vector3.ZERO if projectile.deflected else _hand.start() - global_position
		return
	var is_arrow := projectile.kind != ProjectileData.Kind.GRENADE
	var model := _new_model() if is_arrow else _new_ball(
			_player.weapons.launcher.tuning.grenade_radius, Color(0.85, 0.5, 0.15))
	add_child(model)
	_shown[projectile.id] = model
	_starts[projectile.id] = projectile.previous_position
	var weapon := _arrow.global_position if is_arrow else _muzzle.global_position
	# A deflected one starts where it was blocked, not at the bow or launcher.
	_offsets[projectile.id] = Vector3.ZERO if projectile.deflected else weapon - global_position


func _on_hit(hit: ProjectileHit) -> void:
	if hit.kind == ProjectileData.Kind.GRENADE:
		_play(explosion_sound, hit.position, 0.0)
		_show_blast(hit.position)
		return
	if hit.kind in ThrownModels.SCENES:
		_thrown.land(hit)
		return
	_play(arrow_hit_sound, hit.position, -4.0)
	if hit.hit_world:
		var arrow := _new_model()
		add_child(arrow)
		# The origin of an arrow is the back end, so step back most of its length.
		_place(arrow, hit.position - hit.direction * 0.6, hit.direction)
		get_tree().create_timer(STUCK_ARROW_TIME).timeout.connect(arrow.queue_free)


## Grows to the real blast size, so you can see what it reaches.
func _show_blast(at: Vector3) -> void:
	var ball := _new_ball(_player.weapons.launcher.tuning.blast_radius, Color(1.0, 0.6, 0.2, 0.55))
	add_child(ball)
	ball.global_position = at
	ball.scale = Vector3.ONE * 0.3
	var material := ball.material_override as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tween := ball.create_tween().set_parallel()
	tween.tween_property(ball, ^"scale", Vector3.ONE, BLAST_TIME * 0.5)
	tween.tween_property(material, ^"albedo_color:a", 0.0, BLAST_TIME)
	tween.chain().tween_callback(ball.queue_free)


## The same arrow as on the bow, but visible to every camera and reflection.
func _new_model() -> Node3D:
	var arrow := _arrow.duplicate() as Node3D
	arrow.top_level = true
	arrow.show()
	for part: MeshInstance3D in arrow.find_children("*", "MeshInstance3D", true, false):
		part.layers = 1
	return arrow


func _new_ball(radius: float, color: Color) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var ball := MeshInstance3D.new()
	ball.mesh = sphere
	ball.material_override = material
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.top_level = true
	return ball


func _place(model: Node3D, at: Vector3, direction: Vector3) -> void:
	model.global_position = at
	if direction.length_squared() > 0.01:
		var steep := absf(direction.normalized().y) > 0.99
		model.look_at(at + direction, Vector3.RIGHT if steep else Vector3.UP)


func _play(sound: AudioStream, at: Vector3, volume: float) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = sound
	player.volume_db = volume
	player.unit_size = 12.0
	player.bus = Sounds.EFFECTS
	player.top_level = true
	add_child(player)
	player.global_position = at
	player.play()
	player.finished.connect(player.queue_free)
