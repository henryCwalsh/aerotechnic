class_name RemoteBody
extends Node3D
## The body of another player, with their name above it.
## Only reads the simulation and never changes it.

const FLASH_TIME: float = 0.15

var color: Color = Color.WHITE
var id: int = 0

var _flash: float = 0.0
var _label: Label3D
var _fallen: FallenBody
## Held up for the final kill, and how far from where they were last drawn.
var _held: bool = false
var _shift: Vector3 = Vector3.ZERO
var _body: BodyModel = BodyModel.new()

@onready var _player: Player = get_parent()
@onready var _arms: ArmView = _player.get_node(^"PlayerView/Camera3D/Arms")


func _ready() -> void:
	top_level = true
	process_priority = 20  # After the arms are in place.
	add_child(_body)
	_body.wear(_arms)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.004
	_label.font_size = 56
	_label.outline_size = 14
	add_child(_label)
	await _player.ready
	_player.health.damaged.connect(func(_amount: float) -> void:
		_flash = FLASH_TIME
		_body.jolt())
	_player.health.died.connect(_fall)


## The player is back somewhere else at once. The body stays.
func _fall() -> void:
	if _held:
		return
	var move := _player.motor.data
	# Where they were when it happened. The host may show them a little behind.
	global_position = move.position
	_drop(move.velocity)


func _drop(velocity: Vector3) -> void:
	var weapon: Node3D = null
	for place: NodePath in [^"Sword/Model", ^"Gun/Model", ^"Shotgun/Model", ^"Sniper/Model", ^"Pen/Model/Plain", ^"Pen/Model/Butterfly"]:
		var one := _player.get_node(^"PlayerView/Camera3D/WeaponView").get_node(place) as Node3D
		if one.is_visible_in_tree():
			weapon = one
	_fallen = FallenBody.drop(_body, _arms.right_elbow + _shift, _arms.left_elbow + _shift, velocity, Net.color_of(id), weapon,
			Vector3.UP if _player.weapons.data.kit in [WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN] else Vector3.FORWARD)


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
	_flash = 0.0
	_body.paint(Net.color_of(id), 0.0)


## Falls now.
func release(way: Vector3) -> void:
	_drop(way)
	hide()
	(_player.get_node(^"PlayerView") as Node3D).hide()


func let_go() -> void:
	_held = false
	_shift = Vector3.ZERO
	_label.show()


func _process(delta: float) -> void:
	var alive := _player.health.is_alive()
	visible = alive
	(_player.get_node(^"PlayerView") as Node3D).visible = alive
	if _player.motor == null:
		return
	var share := Engine.get_physics_interpolation_fraction()
	global_position = _player.previous_position.lerp(_player.global_position, share)
	rotation.y = _player.input.yaw
	var move := _player.motor.data
	var turned := Basis(Vector3.UP, -_player.input.yaw)
	var dashing := move.state == MovementMotor.StateId.DASH
	_body.dash = turned * MovementMotor.flatten(move.velocity).normalized() if dashing else Vector3.ZERO
	_body.wall = -signf((turned * _player.abilities.data.wall_normal).x) if move.state == MovementMotor.StateId.WALL_RUN else 0.0
	_body.rise = move.velocity.y
	var state := move.state
	_body.gliding = state == MovementMotor.StateId.GLIDE
	_body.pounding = state == MovementMotor.StateId.POUND
	_body.climbing = state == MovementMotor.StateId.WALL_CLIMB
	_body.sprinting = WeaponMotion.is_sprinting(_player, MovementMotor.flatten(move.velocity).length())
	_body.animate(delta, MovementMotor.flatten(move.velocity) * global_basis, move.body_height,
			move.grounded or move.state == MovementMotor.StateId.WALL_RUN,
			move.state == MovementMotor.StateId.SLIDE, _player.input.pitch,
			MovementMotor.eased_lean(lerpf(_player.previous_lean, move.lean, share)))
	_body.show_upper_arms(_arms.is_visible_in_tree())
	var joints := _body.joints()
	_arms.shoulders = [joints[2] - _arms.global_position, joints[3] - _arms.global_position]
	_body.reach(_arms.right_elbow, _arms.left_elbow)
	_label.position = Vector3(0, _body.height + 0.25, 0)
	_label.text = Net.name_of(id)
	_flash = maxf(0.0, _flash - delta)
	color = Net.color_of(id)
	_label.modulate = color.lightened(0.55) if Net.team_of(id) else Color.WHITE
	_body.paint(color, _flash / FLASH_TIME)
