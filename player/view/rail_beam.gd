class_name RailBeam
extends MeshInstance3D
## The line a shot of the railgun leaves in the air. One per player, used again
## for every shot. Only for show.

const TIME: float = 0.75
## While the gun kicks, the line still comes out of it.
const HELD: float = 0.18

static var _ribbon: Mesh = _new_ribbon()

var _age: float = TIME
var _to: Vector3


func _init() -> void:
	mesh = _ribbon
	top_level = true
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1.0


func shoot(from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) < 0.5:
		return
	_to = to
	_place(from)
	_age = 0.0
	_show_age()


## The muzzle has moved.
func hold(from: Vector3) -> void:
	if visible and from.distance_to(_to) > 0.5:
		_place(from)


func _place(from: Vector3) -> void:
	var to := _to
	var length := from.distance_to(to)
	var steep := absf((to - from).normalized().y) > 0.99
	look_at_from_position((from + to) * 0.5, to, Vector3.RIGHT if steep else Vector3.UP)
	scale = Vector3(1.0, 1.0, length)
	set_instance_shader_parameter(&"metres", length)


func _process(delta: float) -> void:
	if visible:
		_age += delta
		_show_age()


func _show_age() -> void:
	visible = _age < TIME
	set_instance_shader_parameter(&"age", _age / TIME)


## From -0.5 to 0.5 along Z. The shader makes it face the camera.
static func _new_ribbon() -> Mesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.2, 1.0)
	plane.subdivide_depth = 48
	return BulletEffects.shape(plane, preload("res://weapons/effects/rail_beam.gdshader"))
