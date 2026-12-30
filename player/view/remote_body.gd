class_name RemoteBody
extends Node3D
## The body of another player, with their name and health.
## Only reads the simulation and never changes it.

const FLASH_TIME: float = 0.15

var color: Color = Color.WHITE
var id: int = 0

var _flash: float = 0.0
var _label: Label3D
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
	_player.health.damaged.connect(func(_amount: float) -> void: _flash = FLASH_TIME)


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
	_body.reach(_arms.right_elbow, _arms.left_elbow)
	_label.position = Vector3(0, _body.height + 0.25, 0)
	_label.text = "%s\n%d" % [Net.name_of(id), ceili(_player.health.current)]
	_flash = maxf(0.0, _flash - delta)
	_body.paint(color, _flash / FLASH_TIME)
