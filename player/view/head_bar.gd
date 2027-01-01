class_name HeadBar
extends MeshInstance3D
## The health of another player above their head. Walls hide it. What a hit took
## stays darker for a moment. Only reads the simulation.

const SIZE: Vector2 = Vector2(0.88, 0.08)
## From this far away it no longer gets smaller on the screen, up to a limit.
const FULL_SIZE_AT: float = 14.0
const MOST: float = 2.6
const LINGER: float = 0.35
const FADE: float = 6.0

static var _shape: QuadMesh

var _lost: float = 5.0
var _wait: float = 0.0
var _before: float = 5.0


func _init() -> void:
	if _shape == null:
		_shape = QuadMesh.new()
		_shape.size = SIZE
		var look := ShaderMaterial.new()
		look.shader = preload("res://player/view/head_bar.gdshader")
		_shape.material = look
	mesh = _shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED


## Puts it at this height above the feet. Returns how high its upper edge is.
func follow(health: HealthComponent, height: float, delta: float) -> float:
	var now := maxf(health.current, 0.0)
	if now < _before:
		_wait = LINGER
	_before = now
	_wait -= delta
	if _wait <= 0.0:
		_lost = lerpf(_lost, now, 1.0 - exp(-FADE * delta))
	_lost = maxf(_lost, now)
	var grow := 1.0
	var camera := get_viewport().get_camera_3d()
	if camera:
		grow = clampf(camera.global_position.distance_to(global_position) / FULL_SIZE_AT, 1.0, MOST)
	scale = Vector3.ONE * grow
	position = Vector3(0.0, height + SIZE.y * 0.5 * grow, 0.0)
	set_instance_shader_parameter(&"shown", now)
	set_instance_shader_parameter(&"lost", _lost)
	set_instance_shader_parameter(&"ticks", health.maximum)
	set_instance_shader_parameter(&"low", 1.0 if now <= HealthBar.LOW_FROM else 0.0)
	return height + SIZE.y * grow
