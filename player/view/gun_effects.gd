class_name GunEffects
extends Node3D
## The flash at the muzzle, its light, and the empty cases of the rifle.
## Only for show.

const FLASH_TIME: float = 0.045
const FLASH_SIZE: float = 0.24
const LIGHT_ENERGY: float = 1.6
const CASES: int = 8
const CASE_TIME: float = 0.7
const GRAVITY: float = 9.8

var _flash: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _glow: ShaderMaterial = ShaderMaterial.new()
var _muzzle: Node3D
var _size: float = 1.0
var _flash_left: float = 0.0
var _flash_time: float = FLASH_TIME
var _cases: Array[MeshInstance3D] = []
var _speeds: Array[Vector3] = []
var _spins: Array[Vector3] = []
var _ages: Array[float] = []
var _next: int = 0


func _ready() -> void:
	top_level = true
	_glow.shader = preload("res://player/view/muzzle_flash.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * FLASH_SIZE
	_flash.mesh = quad
	_flash.material_override = _glow
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	add_child(_flash)
	_light.light_color = Color(1.0, 0.72, 0.42)
	_light.omni_range = 4.0
	_light.visible = false
	add_child(_light)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.78, 0.56, 0.25)
	brass.metallic = 0.8
	brass.roughness = 0.35
	var case := CylinderMesh.new()
	case.top_radius = 0.0034
	case.bottom_radius = 0.0040
	case.height = 0.034
	case.radial_segments = 12
	case.rings = 1
	case.material = brass
	for i: int in CASES:
		var part := MeshInstance3D.new()
		part.mesh = case
		part.visible = false
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		_cases.append(part)
		_speeds.append(Vector3.ZERO)
		_spins.append(Vector3.ZERO)
		_ages.append(CASE_TIME)


## It lasts longer in slow motion.
func flash(muzzle: Node3D, size: float, time: float = FLASH_TIME) -> void:
	_muzzle = muzzle
	_size = size * randf_range(0.85, 1.15)
	_flash_left = time
	_flash_time = time
	_glow.set_shader_parameter(&"turn", randf() * TAU)


## Throws a case out to the right of port. carried is how fast the gun moves.
func eject(port: Transform3D, carried: Vector3) -> void:
	var i := _next
	_next = (_next + 1) % CASES
	_cases[i].global_transform = port * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)
	_speeds[i] = carried + port.basis * Vector3(randf_range(1.5, 2.1), randf_range(1.3, 1.9), randf_range(0.2, 0.7))
	_spins[i] = Vector3(randf_range(-14, 14), randf_range(12, 26), randf_range(-14, 14))
	_ages[i] = 0.0


func _process(delta: float) -> void:
	_flash.visible = _flash_left > 0.0 and is_instance_valid(_muzzle) and _muzzle.is_visible_in_tree()
	_light.visible = _flash.visible
	if _flash.visible:
		var share := _flash_left / _flash_time
		_flash.global_position = _muzzle.global_position - _muzzle.global_basis.z * 0.03
		_flash.scale = Vector3.ONE * _size * lerpf(1.25, 0.8, share)
		_light.global_position = _flash.global_position
		_light.light_energy = LIGHT_ENERGY * _size * share
		_glow.set_shader_parameter(&"strength", sqrt(share))
	_flash_left -= delta
	for i: int in CASES:
		_ages[i] += delta
		_cases[i].visible = _ages[i] < CASE_TIME
		if not _cases[i].visible:
			continue
		_speeds[i].y -= GRAVITY * delta
		_cases[i].global_position += _speeds[i] * delta
		_cases[i].rotate_object_local(_spins[i].normalized(), _spins[i].length() * delta)
