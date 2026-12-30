class_name RemoteBody
extends Node3D
## The body of another player: legs that step, a torso and head that follow
## their aim, and upper arms that reach to the first-person arms.
## Only reads the simulation and never changes it.

const MODEL: PackedScene = preload("res://models/body.tscn")
const FLASH_TIME: float = 0.15

## Lengths of the model, in metres.
const THIGH: float = 0.43
const SHIN: float = 0.41
const UPPER_ARM: float = 0.30
const ANKLE: float = 0.09
const SPINE: float = 0.50
const NECK_BELOW_TOP: float = 0.30
const WAIST_ABOVE_HIPS: float = 0.07
const HIP: Vector3 = Vector3(0.095, -0.01, 0.0)
const SHOULDER: Vector3 = Vector3(0.185, 0.385, 0.0)
const STRIDE: float = 2.5

var color: Color = Color.WHITE
var id: int = 0

var _flash: float = 0.0
var _height: float = 1.8
var _stride: float = 0.0
## Eased from 0 to 1.
var _walking: float = 0.0
var _low: float = 0.0
var _sliding: float = 0.0
var _in_air: float = 0.0
var _pace: Vector3 = Vector3.ZERO  # Smoothed speed, seen from the body.
var _cloth: ShaderMaterial
var _plate: ShaderMaterial
var _label: Label3D
var _model: Node3D
var _parts: Dictionary[String, Node3D] = {}

@onready var _player: Player = get_parent()
@onready var _arms: ArmView = _player.get_node(^"PlayerView/Camera3D/Arms")


func _ready() -> void:
	top_level = true
	process_priority = 20  # After the arms are in place.
	_model = MODEL.instantiate() as Node3D
	add_child(_model)
	for part: String in ["Torso", "Pelvis", "Head"]:
		_parts[part] = _model.get_node(part)
	# Arms and legs are modelled once; the left ones are mirrored.
	for part: String in ["UpperArm", "Thigh", "Shin", "Foot"]:
		_parts[part + "1"] = _model.get_node(part)
		var left := _model.get_node(part).duplicate() as Node3D
		_model.add_child(left)
		_parts[part + "-1"] = left
	_cloth = _own_material(&"body_cloth")
	_plate = _own_material(&"body_plate")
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
	_follow_movement(delta)
	_pose_body()
	_label.position = Vector3(0, _height + 0.25, 0)
	_label.text = "%s\n%d" % [Net.name_of(id), ceili(_player.health.current)]
	_flash = maxf(0.0, _flash - delta)
	var bright := _flash / FLASH_TIME
	_plate.set_shader_parameter(&"finish_color", color.lerp(Color.WHITE, bright))
	_cloth.set_shader_parameter(&"finish_color", (color * 0.42).lerp(Color.WHITE, bright))


func _follow_movement(delta: float) -> void:
	var move := _player.motor.data
	var state := move.state
	var on_foot := move.grounded or state == MovementMotor.StateId.WALL_RUN
	var sliding := state == MovementMotor.StateId.SLIDE
	var pace := MovementMotor.flatten(move.velocity) * global_basis
	_pace = _pace.lerp(pace, 1.0 - exp(-12.0 * delta))
	_height = _ease(_height, move.body_height, 13.0, delta)
	_low = clampf(inverse_lerp(_player.motor.tuning.stand_height, _player.motor.tuning.crouch_height, _height), 0.0, 1.0)
	_sliding = _ease(_sliding, 1.0 if sliding else 0.0, 12.0, delta)
	_in_air = _ease(_in_air, 0.0 if on_foot else 1.0, 10.0, delta)
	_walking = _ease(_walking, clampf(pace.length() / 6.0, 0.0, 1.0) if on_foot and not sliding else 0.0, 12.0, delta)
	_stride = fposmod(_stride + pace.length() * delta / lerpf(STRIDE, STRIDE * 0.6, _low), 1.0)


func _pose_body() -> void:
	var pitch := _player.input.pitch
	var bob := 0.035 * _walking * cos(_stride * TAU * 2.0)
	# Bends at the hips to get low, and leans into a run.
	var bend := deg_to_rad(42.0) * _low * (1.0 - _sliding) - deg_to_rad(24.0) * _sliding
	bend += deg_to_rad(9.0) * _walking * clampf(-_pace.z / 6.0, -0.6, 1.4) - 0.18 * pitch
	var sideways := -deg_to_rad(6.0) * _walking * clampf(_pace.x / 6.0, -1.0, 1.0)
	var twist := 0.10 * sin(_stride * TAU) * _walking
	var chest := Basis.from_euler(Vector3(-bend, twist * 0.4, sideways))
	var neck := Vector3(0, _height - NECK_BELOW_TOP + bob, 0.02)
	var waist := neck - chest * Vector3(0, SPINE, 0)
	_parts["Torso"].transform = Transform3D(chest, waist)
	var head := Basis.from_euler(Vector3(pitch * 0.75, 0.0, sideways * 0.3))
	_parts["Head"].transform = Transform3D(head, neck)
	var hips := Basis.from_euler(Vector3(-bend * 0.45, -twist, sideways * 0.5))
	var hip_center := waist - hips * Vector3(0, WAIST_ABOVE_HIPS, 0)
	_parts["Pelvis"].transform = Transform3D(hips, hip_center)
	for side: int in [1, -1]:
		_pose_leg(side, Transform3D(hips, hip_center))
		_pose_upper_arm(side)


func _pose_leg(side: int, hips: Transform3D) -> void:
	var hip := hips * Vector3(HIP.x * side, HIP.y, HIP.z)
	# Standing: feet apart, one a little ahead, more so when low.
	var foot := Vector3(0.13 * side, ANKLE, hips.origin.z * 0.55 - 0.07 * side - 0.16 * side * _low)
	var toes := 0.0
	# Walking: back along the ground for half a step, then lifted forward.
	var phase := fposmod(_stride + (0.5 if side < 0 else 0.0), 1.0)
	var way := _pace.normalized() if _pace.length() > 0.3 else Vector3.ZERO
	var reach := lerpf(0.40, 0.24, _low) * clampf(_pace.length() / 7.0, 0.0, 1.15)
	var step := Vector3(0.09 * side, ANKLE, hips.origin.z * 0.7)
	if phase < 0.5:
		step += way * reach * lerpf(1.0, -1.0, phase * 2.0)
		toes = -0.5 * smoothstep(0.3, 0.5, phase)
	else:
		var swing := (phase - 0.5) * 2.0
		step += way * reach * -cos(swing * PI)
		step.y += lerpf(0.27, 0.13, _low) * sin(swing * PI)
		toes = lerpf(-0.8, 0.25, swing)
	foot = foot.lerp(step, _walking)
	toes *= _walking
	# In the air the legs hang, one knee up.
	var hanging := hip + Vector3(0.03 * side, -0.62 if side > 0 else -0.74, -0.20 if side > 0 else 0.22)
	foot = foot.lerp(hanging, _in_air)
	toes = lerpf(toes, -0.55, _in_air)
	# Sliding: one leg out in front, the other folded under.
	var out := Vector3(0.10 * side, ANKLE + 0.02, hips.origin.z - (0.76 if side > 0 else 0.30))
	foot = foot.lerp(out, _sliding)
	toes = lerpf(toes, 0.45 if side > 0 else 0.0, _sliding)

	var limb := foot - hip
	var length := clampf(limb.length(), 0.12, THIGH + SHIN - 0.005)
	foot = hip + limb.normalized() * length
	var along := limb.normalized()
	var ahead := Vector3(0.16 * side, 0.0, -1.0).normalized()
	var knee_way := (ahead - along * ahead.dot(along))
	if knee_way.length() < 0.05:
		knee_way = Vector3.UP - along * along.y
	var share := (THIGH * THIGH - SHIN * SHIN + length * length) / (2.0 * length)
	var out_by := sqrt(maxf(0.0, THIGH * THIGH - share * share))
	var knee := hip + along * share + knee_way.normalized() * out_by
	_parts["Thigh%d" % side].transform = _limb(hip, knee, knee_way, side, 1.0)
	_parts["Shin%d" % side].transform = _limb(knee, foot, knee_way, side, 1.0)
	var turned := Basis.from_euler(Vector3(toes, -0.14 * side, 0.0))
	turned.x *= side
	_parts["Foot%d" % side].transform = Transform3D(turned, foot)


func _pose_upper_arm(side: int) -> void:
	var part := _parts["UpperArm%d" % side]
	part.visible = _arms.is_visible_in_tree()
	if not part.visible:
		return
	var elbow := _arms.right_elbow if side > 0 else _arms.left_elbow
	var from: Vector3 = _parts["Torso"].transform * Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)
	var to := global_transform.affine_inverse() * elbow
	part.transform = _limb(from, to, Vector3(0.4 * side, 0.2, -1.0), side, from.distance_to(to) / UPPER_ARM)


## A part that hangs from one joint to the next, with its front towards ahead.
static func _limb(from: Vector3, to: Vector3, ahead: Vector3, side: int, stretch: float) -> Transform3D:
	var up := (from - to).normalized()
	var right := up.cross(-ahead).normalized()
	return Transform3D(Basis(right * side, up * stretch, right.cross(up)), from)


## A copy of one material for this player alone, so it can have their colour.
func _own_material(title: StringName) -> ShaderMaterial:
	var own: ShaderMaterial = null
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for i: int in part.get_surface_override_material_count():
			var material := part.get_surface_override_material(i)
			if material and material.resource_name == title:
				own = own if own else material.duplicate() as ShaderMaterial
				part.set_surface_override_material(i, own)
	return own


static func _ease(from: float, to: float, speed: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-speed * delta))
