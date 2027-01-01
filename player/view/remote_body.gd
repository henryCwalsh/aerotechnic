class_name RemoteBody
extends Node3D
## The body of another player, with their health and name above it.
## Only reads the simulation and never changes it.

const FLASH_TIME: float = 0.15
## The long way of a weapon that falls, if it is not straight ahead.
const ALONG: Dictionary[int, Vector3] = {
	WeaponHolder.Kit.SWORD: Vector3.UP, WeaponHolder.Kit.PEN: Vector3.UP, WeaponHolder.Kit.BOLA: Vector3.DOWN}
## The left hand has nothing to do with these.
const ONE_HANDED: Array[int] = [WeaponHolder.Kit.PEN, WeaponHolder.Kit.SHURIKEN, WeaponHolder.Kit.BOLA]

var color: Color = Color.WHITE
var id: int = 0

var _flash: float = 0.0
var _label: Label3D
var _bar: HeadBar = HeadBar.new()
## While a replay of a death is on the screen. Nothing falls here then.
var covered: bool = false
var _fallen: FallenBody
## Held up for the final kill, and how far from where they were last drawn.
var _held: bool = false
var _shift: Vector3 = Vector3.ZERO
## 0 to 1: the left hand is on the weapon.
var _left_on: float = 1.0
var _body: BodyModel = BodyModel.new()
## Both only do something while they burn or are caught.
var _burning: BurnView = BurnView.new()
var _wrapped: WrapView = WrapView.new()

@onready var _player: Player = get_parent()
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _arms: ArmView = _player.get_node(^"PlayerView/Camera3D/Arms")
@onready var _weapon: WeaponView = _player.get_node(^"PlayerView/Camera3D/WeaponView")
@onready var _right: Skeleton3D = _arms.get_node(^"Model/RightRig/Skeleton3D")
@onready var _left: Skeleton3D = _arms.get_node(^"Model/LeftRig/Skeleton3D")


func _ready() -> void:
	top_level = true
	# The same as the arms, and later in the tree: right after they are in place,
	# and before the launcher and the core follow them.
	process_priority = 10
	add_child(_body)
	_body.wear(_arms)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.004
	_label.font_size = 56
	_label.outline_size = 14
	add_child(_label)
	add_child(_bar)
	add_child(_burning)
	_body.add_child(_wrapped)
	await _player.ready
	_burning.health = _player.health
	_wrapped.body = _body
	_wrapped.abilities = _player.abilities
	_wrapped.health = _player.health
	_player.health.damaged.connect(func(_amount: float) -> void:
		_flash = FLASH_TIME
		_body.jolt())
	_player.health.died.connect(_fall)


## The player is back somewhere else at once. The body stays.
func _fall() -> void:
	if _held or covered:
		return
	var move := _player.motor.data
	# Where they were when it happened. The host may show them a little behind.
	global_position = move.position
	_drop(move.velocity)


func _drop(velocity: Vector3) -> void:
	var weapon: Node3D = null
	var second: Node3D = null
	for place: NodePath in [^"Sword/Model", ^"Gun/Model", ^"Shotgun/Model", ^"Sniper/Model", ^"Pen/Model/Plain", ^"Pen/Model/Butterfly", ^"Grimoire/Model", ^"Thrown/Star", ^"Thrown/Bola"]:
		var one := _player.get_node(^"PlayerView/Camera3D/WeaponView").get_node(place) as Node3D
		if one.is_visible_in_tree():
			weapon = one
	var new_guns := _weapon.new_guns.held()
	if new_guns and _weapon.new_guns.is_visible_in_tree():
		weapon = new_guns[0]
		second = new_guns[1] if new_guns.size() > 1 else null
	_fallen = FallenBody.drop(_body, velocity, Net.color_of(id), weapon,
			ALONG.get(_player.weapons.data.kit, Vector3.FORWARD), second)
	if weapon == null:
		return
	match _player.weapons.data.kit:
		WeaponHolder.Kit.GRIMOIRE, WeaponHolder.Kit.SHURIKEN:
			_fallen.lay_weapon(Vector3.UP, 0.004)
		WeaponHolder.Kit.BOLA:
			ThrownView.spread(_fallen.lay_weapon(Vector3.BACK, 0.024))


## For the final kill: stands where the bullet found them, until release().
## Call after stopping this node and the view, see KillCamera.
func hold(at: Vector3) -> void:
	_held = true
	if is_instance_valid(_fallen) and _fallen.is_fresh():
		_fallen.free()  # Fell already, on the host.
	var view := _player.get_node(^"PlayerView") as Node3D
	_shift = at - global_position
	global_position = at
	view.global_position += _shift
	show()
	view.show()
	_label.hide()
	_bar.hide()
	_flash = 0.0
	_body.paint(Net.color_of(id), 0.0)


## Falls now. Returns the body that does.
func release(way: Vector3) -> FallenBody:
	_drop(way)
	hide()
	(_player.get_node(^"PlayerView") as Node3D).hide()
	return _fallen


func let_go() -> void:
	_held = false
	_shift = Vector3.ZERO
	_label.show()
	_bar.show()


func _process(delta: float) -> void:
	var alive := _player.health.is_alive()
	visible = alive
	(_player.get_node(^"PlayerView") as Node3D).visible = alive
	if _player.motor == null:
		return
	_burning.velocity = _player.motor.data.velocity
	_burning.height = _player.motor.data.body_height
	_wrapped.follow(delta)
	follow(self, _body, _player, _view.aim if _has_gun() else 0.0, _has_gun(), delta)
	_wrapped.place()
	_body.show_upper_arms(_arms.is_visible_in_tree())
	var joints := _body.joints()
	_arms.shoulders = [joints[2] - _arms.global_position, joints[3] - _arms.global_position]
	if _arms.is_visible_in_tree():
		_hold_weapon(delta)
	_label.position = Vector3(0, _bar.follow(_player.health, _body.height + 0.14, delta) + 0.14, 0)
	_label.text = Net.name_of(id)
	_flash = maxf(0.0, _flash - delta)
	color = Net.color_of(id)
	_label.modulate = color.lightened(0.55) if Net.team_of(id) else Color.WHITE
	_body.paint(color, _flash / FLASH_TIME)


## Puts a body where a player is, and moves it the way they move.
static func follow(place: Node3D, body: BodyModel, player: Player, aim: float, has_gun: bool, delta: float) -> void:
	var share := Engine.get_physics_interpolation_fraction()
	place.global_position = player.previous_position.lerp(player.global_position, share)
	place.rotation.y = player.input.yaw
	var move := player.motor.data
	var turned := Basis(Vector3.UP, -player.input.yaw)
	var state := move.state
	body.dash = turned * MovementMotor.flatten(move.velocity).normalized() if state == MovementMotor.StateId.DASH else Vector3.ZERO
	body.wall = -signf((turned * player.abilities.data.wall_normal).x) if state == MovementMotor.StateId.WALL_RUN else 0.0
	body.rise = move.velocity.y
	body.gliding = state == MovementMotor.StateId.GLIDE
	body.pounding = state == MovementMotor.StateId.POUND
	body.climbing = state == MovementMotor.StateId.WALL_CLIMB
	# With one in each hand the chest faces forward.
	body.stance = 1.0 if has_gun and player.weapons.data.kit != WeaponHolder.Kit.UZIS else 0.0
	body.aiming = aim
	body.animate(delta, MovementMotor.flatten(move.velocity) * place.global_basis, move.body_height,
			move.grounded or state == MovementMotor.StateId.WALL_RUN, state == MovementMotor.StateId.SLIDE, player.input.pitch)


## In the hands right now, and nothing else is.
func _has_gun() -> bool:
	return _player.weapons.data.kit in BodyModel.STOCKS and not _weapon.weapon_hidden


## The arms were posed for the eyes of whoever plays. Brings the weapon and the
## hands on it to where this body can hold them, then bends the arms to fit.
func _hold_weapon(delta: float) -> void:
	var right := _right.global_transform
	var left := _left.global_transform
	var own_left := maxf(_weapon.climb.hand, _weapon.smoke.hand)
	if _weapon.core.active:
		own_left = maxf(own_left, _weapon.core.hand)
	var one_handed := _player.weapons.data.kit in ONE_HANDED or _weapon.dagger.out
	var aims_launcher := _player.abilities.data.harpoon != AbilityData.Harpoon.STOWED
	_left_on = lerpf(_left_on, 0.0 if aims_launcher or one_handed else 1.0, 1.0 - exp(-20.0 * delta))
	var left_on := _left_on * (1.0 - own_left)
	var right_on := 1.0 - (_weapon.core.hand if _weapon.core.active else 0.0)
	var move := to_shoulder(_player, _view, _arms, _body) if _has_gun() else Vector3.ZERO
	for i: int in 3:
		move += _body.too_far(1, right.origin + move * right_on) * right_on
		move += _body.too_far(-1, left.origin + move * left_on) * left_on
	_weapon.global_position += move
	right.origin += move * right_on
	left.origin += move * left_on
	var out := 0.45 - 0.35 * left_on * _body.stance
	var idle := 1.0 if one_handed else _weapon.core.hand if _weapon.core.active else 0.0
	if idle > 0.0 and not aims_launcher:
		idle *= 1.0 - maxf(_weapon.climb.hand, _weapon.smoke.hand)
		left = left.interpolate_with(_body.idle_hand(-1), idle)
		out = lerpf(out, 0.12, idle)
	if _weapon.core.active and _weapon.core.empty > 0.0:
		right = right.interpolate_with(_body.idle_hand(1), _weapon.core.empty)
	_body.hold(_right, 1, right, _body.elbow_way(1, lerpf(0.45, 0.12, _weapon.core.empty)))
	_body.hold(_left, -1, left, _body.elbow_way(-1, out), _weapon.new_guns.shown)
	var points := _body.arms()
	_arms.right_elbow = points[0]
	_arms.left_elbow = points[1]
	# The launcher sits on the back of the forearm, which is shorter now.
	var wrist := _left.global_transform
	var bend := Quaternion(Vector3.BACK, (wrist.affine_inverse() * points[1]).normalized())
	_arms.launcher_place = Transform3D(wrist.basis * Basis(bend),
			wrist * (bend * (ArmView.LAUNCHER_ON_ARM * Vector3(1.0, 1.0, BodyModel.SQUEEZE))))


## How far the gun is from the place of its stock on the chest. Leaves out how
## it bobs and kicks, so that can still be seen.
static func to_shoulder(player: Player, view: PlayerView, arms: ArmView, body: BodyModel) -> Vector3:
	var at := WeaponView.REST
	var aimed := Vector3(0.0, 0.0, -WeaponView.EYE_RELIEF) - WeaponView.SIGHT
	match player.weapons.data.kit:
		WeaponHolder.Kit.SNIPER:
			aimed = SniperView.AT_EYE
		WeaponHolder.Kit.SHOTGUN:
			aimed = Vector3(0.0, 0.0, -WeaponView.SHOTGUN_RELIEF) - WeaponView.SHOTGUN_SIGHT
	aimed = NewGunsView.AT_EYE.get(player.weapons.data.kit, aimed)
	var stock := BodyModel.stock_of(player.weapons.data.kit, view.aim)
	return body.pocket() - arms.global_transform * (at.lerp(aimed, view.aim) + stock)
