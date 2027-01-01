class_name PlayerView
extends Node3D
## First-person camera. Reads the simulation and never changes it.

## How far a gun with a scope is up when the picture through the scope takes over.
const SCOPE_FROM: float = 0.6

@export var tuning: ViewTuning

## True for other players, whose view nobody looks through.
var is_remote: bool = false
var _height: float = 1.65
var _height_speed: float = 0.0
var _lean: float = 0.0
var _dash: float = 0.0
## How fast the view turns, in radians per second. Smoothed; only for gliding.
var _turning: float = 0.0
var _last_yaw: float = 0.0
## Field of view without the zoom of the sight.
var _wide: float = 75.0
## Field of view and mouse speed through the sight of the gun that aimed last.
var _sight_view: float = 54.0
var _sight_sensitivity: float = 1.0
## 0 to 1, how far the eye is at the sight right now. Eased.
var aim: float = 0.0
## Shakes, pushes and the like.
var feel: CameraFeel = CameraFeel.new()
var _fell: float = 0.0
var _bob: float = 0.0

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $Camera3D
@onready var _weapon: WeaponView = $Camera3D/WeaponView
@onready var _sword: SwordView = $Camera3D/WeaponView/Sword


func _ready() -> void:
	top_level = true
	_camera.fov = base_view()
	_wide = _camera.fov
	Sounds.sort(self)
	await _player.ready
	if not is_remote:
		_feel_what_happens()


func _process(delta: float) -> void:
	var motor := _player.motor
	var blend := 1.0 - exp(-tuning.smoothing * delta)

	var fraction := Engine.get_physics_interpolation_fraction()
	aim = smoothstep(0.0, 1.0, lerpf(_player.previous_aim, _player.weapons.data.aim, fraction))
	var feet := _player.previous_position.lerp(_player.global_position, fraction)
	_follow_height(motor.data.body_height - motor.tuning.eye_offset_from_top, delta)
	_player.view_error *= exp(-12.0 * delta)
	feel.update(delta, _feel_share())
	global_position = feet + Vector3.UP * (_height + _weapon.motion.dip * 1.2) + _player.view_error \
			+ feel.place + _walk_bob(delta)

	# Look angles come straight from the mouse, so aiming has no added delay.
	# Recoil is part of the simulation: shots go exactly where the camera points.
	var recoil := _player.previous_recoil.lerp(_player.weapons.data.recoil, fraction)
	var pitch := clampf(_player.input.pitch + recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	# Rolling turns the picture around the crosshair, so the aim stays put.
	_follow_turn(delta)
	_lean = lerpf(_lean, _roll(), blend)
	var cut := 0.0 if is_remote else deg_to_rad(tuning.slash_tilt_degrees) * _sword.tilt
	rotation = Vector3(pitch, _player.input.yaw + recoil.x, _lean + cut + feel.roll)

	var speed := MovementMotor.flatten(motor.data.velocity).length()
	var fast := clampf(inverse_lerp(tuning.run_speed_reference, tuning.fast_speed_reference, speed), 0.0, 1.0)
	var dashing := motor.data.state == MovementMotor.StateId.DASH
	_dash = lerpf(_dash, 1.0 if dashing else 0.0, 1.0 - exp(-(22.0 if dashing else 7.0) * delta))
	var wanted := base_view()
	if GameSettings.is_on(GameSettings.SPEED_VIEW):
		wanted += fast * tuning.speed_fov_bonus + _dash * tuning.dash_fov_bonus \
				+ _weapon.motion.pound * tuning.pound_fov_bonus
	_wide = lerpf(_wide, wanted, blend)
	_choose_sight()
	var most := base_view() + tuning.speed_fov_bonus + 12.0
	_camera.fov = lerpf(minf(_wide + feel.opened, maxf(most, _wide)), _sight_view, aim)
	# The mouse slows down as much as the picture grows.
	var zoom := tan(deg_to_rad(_sight_view) * 0.5) / tan(deg_to_rad(base_view()) * 0.5)
	_player.input.mouse_degrees_per_count = tuning.mouse_degrees_per_count * lerpf(1.0, zoom * _sight_sensitivity, aim)


## What the player picked in the settings, or else what the tuning file says.
func base_view() -> float:
	return GameSettings.value(GameSettings.FIELD_OF_VIEW) if GameSettings.has(GameSettings.FIELD_OF_VIEW) else tuning.field_of_view


func _choose_sight() -> void:
	var weapons := _player.weapons
	if weapons.data.swap_ticks > 0:
		return  # Zooming out still belongs to the last gun.
	_sight_view = tuning.aim_field_of_view
	_sight_sensitivity = tuning.aim_sensitivity
	if weapons.data.kit == WeaponHolder.Kit.SNIPER:
		_sight_view = weapons.sniper_tuning.scope_field_of_view
		_sight_sensitivity = weapons.sniper_tuning.scope_sensitivity


## True when the eye is right behind the scope, so the gun itself is not seen.
func in_scope() -> bool:
	return not is_remote and aim > SCOPE_FROM and _weapon.has_scope()


## True once the picture through a scope has taken over, for WeaponData.aim. The
## same limit as in_scope(), for the kill feed's no-scope icon.
static func scope_is_up(raw_aim: float) -> bool:
	return smoothstep(0.0, 1.0, raw_aim) > SCOPE_FROM


## Moves the eyes up or down with a gentle start and stop, without overshooting.
func _follow_height(goal: float, delta: float) -> void:
	if delta <= 0.0:
		return
	var pull := 2.0 / maxf(tuning.crouch_smooth_time, 0.01)
	var fade := exp(-pull * delta)
	var away := _height - goal
	var push := (_height_speed + pull * away) * delta
	_height_speed = (_height_speed - pull * push) * fade
	_height = goal + (away + push) * fade


## Knocks the view to one side for a moment. It settles by itself and never
## moves where you aim.
func knock(roll: float) -> void:
	_lean += roll * _feel_share()


## Opens the view for a moment.
func open(degrees: float) -> void:
	if GameSettings.is_on(GameSettings.SPEED_VIEW):
		feel.open(degrees)


## Nobody looks through the eyes of others. Down a sight it is calmer.
func _feel_share() -> float:
	if is_remote:
		return 0.0
	return CameraFeel.wanted() * lerpf(1.0, CameraFeel.tuning.scoped if _weapon.has_scope() else CameraFeel.tuning.aiming, aim)


## The head goes up and down with every step, and breathes at rest.
func _walk_bob(delta: float) -> Vector3:
	if is_remote or not GameSettings.is_on(GameSettings.HEAD_BOB):
		return Vector3.ZERO
	var motor := _player.motor
	var speed := MovementMotor.flatten(motor.data.velocity).length()
	var stepping := motor.data.state in [MovementMotor.StateId.GROUND, MovementMotor.StateId.WALL_RUN]
	_bob = lerpf(_bob, clampf(speed / motor.tuning.run_speed, 0.0, 1.2) if stepping else 0.0, 1.0 - exp(-9.0 * delta))
	var steady := 1.0 - 0.7 * aim
	var side := global_basis.x * cos(_weapon.motion.stride) * CameraFeel.tuning.step_bob * 0.6 * _bob
	var up := (0.5 - absf(sin(_weapon.motion.stride))) * CameraFeel.tuning.step_bob * 2.0 * _bob
	up += sin(Time.get_ticks_msec() * 0.0016) * CameraFeel.tuning.breathing * (1.0 - minf(_bob, 1.0))
	return (side + Vector3.UP * up) * steady


## What needs nothing but a shake or a push. The rest is where its effect is.
func _feel_what_happens() -> void:
	var force := CameraFeel.tuning
	var weapons := _player.weapons
	weapons.fired.connect(_feel_shot)
	weapons.volley_fired.connect(func(_shots: Array[ShotResult]) -> void:
		_kick(force.shotgun, force.shotgun_push, force.shotgun_view))
	weapons.flint_fired.connect(func() -> void: _kick(force.flint, force.flint_push, force.flint_view))
	weapons.projectile_launched.connect(func(kind: ProjectileData.Kind) -> void:
		if kind == ProjectileData.Kind.GRENADE:
			_kick(force.launcher, force.launcher_push, 0.0))
	weapons.melee_hit.connect(func(_hit: MeleeHit) -> void: feel.shake(force.sword_hit))
	weapons.bullet_blocked.connect(func() -> void: _kick(force.block, force.block_push, 0.0))
	weapons.block_broken.connect(func() -> void: _kick(force.block_broken, force.shotgun_push, 0.0))
	_player.health.damaged.connect(func(amount: float) -> void:
		feel.shake(minf(force.hurt_tick * amount, force.hurt_most)))
	_player.abilities.grapple_hit.connect(func() -> void:
		feel.shake(force.grapple)
		feel.push(-global_basis.z * force.grapple_push))


func _feel_shot(_shot: ShotResult) -> void:
	var force := CameraFeel.tuning
	match _player.weapons.data.kit:
		WeaponHolder.Kit.SNIPER:
			_kick(force.sniper, force.sniper_push, force.sniper_view * (1.0 - aim))
		WeaponHolder.Kit.DEAGLE:
			_kick(force.deagle, force.pistol_push, 0.0)
		WeaponHolder.Kit.GOLDEN:
			_kick(force.golden, force.pistol_push, 0.0)
		WeaponHolder.Kit.RAILGUN:
			_kick(force.railgun, force.railgun_push, force.railgun_view * (1.0 - aim))
		WeaponHolder.Kit.UZIS:
			feel.shake(force.uzis, force.uzis_most)
		_:
			feel.shake(force.rifle, force.rifle_most)


func _kick(amount: float, back: float, degrees: float) -> void:
	feel.shake(amount)
	feel.push(global_basis.z * back)
	open(degrees)


## Falling hard shakes as well as the dip of the knees, see WeaponMotion.dip.
func _physics_process(_delta: float) -> void:
	if is_remote or _player.motor == null:
		return
	var move := _player.motor.data
	if move.grounded and _fell > 7.0:
		feel.shake(CameraFeel.tuning.landing * clampf(inverse_lerp(7.0, 22.0, _fell), 0.0, 1.0))
	_fell = 0.0 if move.grounded or move.state == MovementMotor.StateId.POUND else maxf(0.0, -move.velocity.y)


func _follow_turn(delta: float) -> void:
	if delta > 0.0:
		var rate := angle_difference(_last_yaw, _player.input.yaw) / delta
		_turning = lerpf(_turning, rate * 3.0, 1.0 - exp(-7.0 * delta))
	_last_yaw = _player.input.yaw


func _roll() -> float:
	var state := _player.motor.data.state
	# With the gun, sliding keeps the view level so aiming stays steady.
	if state == MovementMotor.StateId.SLIDE and _player.weapons.data.kit == WeaponHolder.Kit.SWORD:
		return deg_to_rad(tuning.slide_roll_degrees)
	var right := Basis(Vector3.UP, _player.input.yaw) * Vector3.RIGHT
	var ramp := _player.motor.data.surf_normal
	if ramp != Vector3.ZERO:
		return -deg_to_rad(tuning.surf_roll_degrees) * right.dot(MovementMotor.flatten(ramp).normalized())
	if state == MovementMotor.StateId.WALL_RUN:
		return -deg_to_rad(tuning.wall_run_roll_degrees) * right.dot(_player.abilities.data.wall_normal)
	if state == MovementMotor.StateId.GLIDE:
		return clampf(_turning * 0.12, -1.0, 1.0) * deg_to_rad(tuning.glide_roll_degrees)
	if state == MovementMotor.StateId.WALL_CLIMB:
		return sin(_weapon.motion.stride) * deg_to_rad(tuning.wall_climb_roll_degrees)
	if state == MovementMotor.StateId.MANTLE:
		return deg_to_rad(tuning.climb_roll_degrees)
	if state == MovementMotor.StateId.DASH:
		return -deg_to_rad(tuning.dash_roll_degrees) * right.dot(_player.abilities.data.dash_direction)
	return 0.0
