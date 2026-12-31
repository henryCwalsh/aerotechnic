class_name ShootingDummy
extends TargetDummy
## Turns to the nearest player it can see and shoots, using the real rifle's
## damage, magazine and reload. Aims like a person: it reacts late, turns at a
## limited speed and never holds perfectly still.

## It holds fire until its aim is at least this close, in degrees.
const FIRE_ANGLE: float = 8.0
const RIGHT_HAND: ArmPose = preload("res://models/arm_poses/rifle_right.tres")
const LEFT_HAND: ArmPose = preload("res://models/arm_poses/rifle_left.tres")

@export var shooter_tuning: ShooterTuning
@export var rifle_tuning: RifleTuning

var enabled: bool = true
var _rifle: Rifle
var _ammo: int = 0
var _reload_ticks: int = 0
var _cooldown_ticks: int = 0
var _seen_ticks: int = 0
var _aim: Vector3 = Vector3.FORWARD
## Where the target was, oldest first.
var _memory: Array[Vector3] = []
var _wander_time: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _gun: Node3D = $Gun
@onready var _rifle_model: Node3D = $Gun/Model
@onready var _muzzle: Marker3D = $Gun/Muzzle
@onready var _effects: GunEffects = GunEffects.new()
@onready var _shot_sound: AudioStreamPlayer3D = $Shot


func _ready() -> void:
	_shot_sound.stream = Sounds.of(&"rifle")
	_shot_sound.bus = Sounds.ENEMIES
	super()
	add_child(_effects)
	add_to_group(&"shooters")
	WorldLook.apply(_gun)
	ArmView.close_hand(_right_arm, RIGHT_HAND, &"rifle")
	ArmView.close_hand(_left_arm, LEFT_HAND, &"rifle")
	_aim = -global_basis.z
	_wander_time = _random.randf() * 100.0
	set_shooter_tuning(shooter_tuning, rifle_tuning)


func simulate_tick() -> void:
	super()
	_cooldown_ticks = maxi(0, _cooldown_ticks - 1)
	if not health.is_alive():
		_ammo = _rifle.tuning.magazine_size
		_reload_ticks = 0
		_seen_ticks = 0
		_memory.clear()
		return
	var target := _find_target() if enabled else null
	var on_target := false
	if target:
		_seen_ticks += 1
		on_target = _track(target)
	else:
		_seen_ticks = 0
		_memory.clear()
	if _reload_ticks > 0:
		_reload_ticks -= 1
		if _reload_ticks == 0:
			_ammo = _rifle.tuning.magazine_size
	elif on_target and _cooldown_ticks == 0 and _seen_ticks > Ticks.from_seconds(shooter_tuning.reaction_time):
		_fire()


func set_shooter_tuning(new_shooter: ShooterTuning, new_rifle: RifleTuning) -> void:
	shooter_tuning = new_shooter
	_rifle = Rifle.new(new_rifle)
	_ammo = new_rifle.magazine_size


func toggle() -> void:
	enabled = not enabled


func _facing() -> float:
	return atan2(-_aim.x, -_aim.z) - global_rotation.y


func _pitch() -> float:
	return asin(clampf(_aim.y, -1.0, 1.0))


## Both hands on the rifle.
func _pose_arms() -> void:
	var place := _rifle_model.global_transform
	var right := ArmView.place_arm(_right_arm, place * RIGHT_HAND.hand, _gun.global_transform * Vector3(0.32, -0.32, 0.02))
	var left := ArmView.place_arm(_left_arm, place * LEFT_HAND.hand, _gun.global_transform * Vector3(-0.18, -0.34, -0.02))
	_hold(ArmView.forearm_end(_right_arm, right), ArmView.forearm_end(_left_arm, left))


func _weapon() -> Node3D:
	return _rifle_model


func _status() -> String:
	if not enabled:
		return "off"
	return "reloading" if _reload_ticks > 0 else ""


## Moves the aim towards the target. True once it is close enough to shoot.
func _track(target: Player) -> bool:
	_memory.append(_aim_point(target))
	while _memory.size() > Ticks.from_seconds(shooter_tuning.tracking_delay) + 1:
		_memory.pop_front()
	var guess := _memory[0]
	if _memory.size() > 1:
		var velocity := ((_memory[1] - _memory[0]) / Ticks.DELTA).limit_length(12.0)
		guess += velocity * (_memory.size() - 1) * Ticks.DELTA * shooter_tuning.lead

	# Slow, uneven drift. Worse for the first second after spotting someone.
	_wander_time += Ticks.DELTA
	var drift := deg_to_rad(shooter_tuning.wander) * lerpf(2.0, 1.0, minf(_seen_ticks * Ticks.DELTA, 1.0))
	var sideways := (sin(_wander_time * 2.3) + sin(_wander_time * 3.7 + 1.0)) * 0.5
	var upwards := (sin(_wander_time * 1.9 + 2.0) + sin(_wander_time * 3.1)) * 0.25
	var wanted := Basis.looking_at(guess - _eye()) * Vector3(sideways * drift, upwards * drift, -1.0).normalized()

	var angle := _aim.angle_to(wanted)
	var step := deg_to_rad(shooter_tuning.turn_speed) * Ticks.DELTA
	if angle <= step:
		_aim = wanted
	else:
		var axis := _aim.cross(wanted)
		if axis.length_squared() < 1e-8:
			axis = Vector3.UP
		_aim = _aim.rotated(axis.normalized(), step)
	_gun.look_at(_gun.global_position + _aim)
	return _aim.angle_to(wanted) < deg_to_rad(FIRE_ANGLE)


func _fire() -> void:
	_cooldown_ticks = maxi(1, roundi(Ticks.RATE / shooter_tuning.shots_per_second))
	_ammo -= 1
	if _ammo <= 0:
		_reload_ticks = Ticks.from_seconds(_rifle.tuning.reload_time)
	var direction := Hitscan.spread_direction(Basis.looking_at(_aim), shooter_tuning.spread, _random)
	var shot := Hitscan.fire(self, _eye(), direction, _rifle.tuning.max_range, _rifle.damage_at)
	_shot_sound.play()
	BulletEffects.show(self, _muzzle.global_position, shot)
	_effects.flash(_muzzle, 1.0)


func _find_target() -> Player:
	var nearest: Player = null
	var nearest_distance := shooter_tuning.sight_range
	for player: Player in get_tree().get_nodes_in_group(&"players"):
		var distance := _eye().distance_to(_aim_point(player))
		if distance < nearest_distance and player.health.is_alive() and _can_see(player):
			nearest = player
			nearest_distance = distance
	return nearest


func _can_see(player: Player) -> bool:
	var query := PhysicsRayQueryParameters3D.create(_eye(), _aim_point(player), Hitscan.HIT_MASK, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == player


func _eye() -> Vector3:
	return global_position + Vector3.UP * 1.65


func _aim_point(player: Player) -> Vector3:
	return player.global_position + Vector3.UP * player.motor.data.body_height * 0.65
