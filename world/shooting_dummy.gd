class_name ShootingDummy
extends TargetDummy
## Turns to the nearest player it can see and shoots, using the real rifle's
## damage, magazine and reload.

@export var shooter_tuning: ShooterTuning
@export var rifle_tuning: RifleTuning

var enabled: bool = true
var _rifle: Rifle
var _ammo: int = 0
var _reload_ticks: int = 0
var _cooldown_ticks: int = 0
var _seen_ticks: int = 0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _gun: Node3D = $Gun
@onready var _muzzle: Marker3D = $Gun/Muzzle
@onready var _shot_sound: AudioStreamPlayer3D = $Shot


func _ready() -> void:
	super()
	add_to_group(&"shooters")
	set_shooter_tuning(shooter_tuning, rifle_tuning)


func simulate_tick() -> void:
	super()
	_cooldown_ticks = maxi(0, _cooldown_ticks - 1)
	if not health.is_alive():
		_ammo = _rifle.tuning.magazine_size
		_reload_ticks = 0
		_seen_ticks = 0
		return
	var target := _find_target() if enabled else null
	if target:
		_seen_ticks += 1
		_gun.look_at(_aim_point(target))
	else:
		_seen_ticks = 0
	if _reload_ticks > 0:
		_reload_ticks -= 1
		if _reload_ticks == 0:
			_ammo = _rifle.tuning.magazine_size
	elif target and _cooldown_ticks == 0 and _seen_ticks > Ticks.from_seconds(shooter_tuning.reaction_time):
		_fire(target)


func set_shooter_tuning(new_shooter: ShooterTuning, new_rifle: RifleTuning) -> void:
	shooter_tuning = new_shooter
	_rifle = Rifle.new(new_rifle)
	_ammo = new_rifle.magazine_size


func toggle() -> void:
	enabled = not enabled


func _status() -> String:
	if not enabled:
		return super() + "\noff"
	return super() + "\nreloading" if _reload_ticks > 0 else super()


func _fire(target: Player) -> void:
	_cooldown_ticks = maxi(1, roundi(Ticks.RATE / shooter_tuning.shots_per_second))
	_ammo -= 1
	if _ammo <= 0:
		_reload_ticks = Ticks.from_seconds(_rifle.tuning.reload_time)
	var aim := Basis.looking_at(_aim_point(target) - _eye())
	var direction := Hitscan.spread_direction(aim, shooter_tuning.spread, _random)
	var shot := Hitscan.fire(self, _eye(), direction, _rifle.tuning.max_range, _rifle.damage_at)
	_shot_sound.play()
	BulletEffects.show(self, _muzzle.global_position, shot)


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
