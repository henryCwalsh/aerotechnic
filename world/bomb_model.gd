class_name BombModel
extends Node3D
## The bomb: a small case with three sticks, a keypad and a light. About 40 cm
## long, with its origin on the floor below it. Only the light ever changes.

const DARK: Color = Color(0.09, 0.095, 0.10)
const STICK: Color = Color(0.62, 0.16, 0.10)
const TAPE: Color = Color(0.74, 0.70, 0.60)
const BRASS: Color = Color(0.72, 0.52, 0.22)

## 0 is off, 1 is the brightest moment of a beep.
var glow: float = 0.0
var light_color: Color = Color(1.0, 0.16, 0.08)

var _bulb: StandardMaterial3D
var _screen: StandardMaterial3D
var _light: OmniLight3D = OmniLight3D.new()


func _ready() -> void:
	_box(Vector3(0.40, 0.07, 0.27), Vector3(0, 0.035, 0), DARK, 0.5)
	for i: int in 3:
		var stick := CylinderMesh.new()
		stick.top_radius = 0.037
		stick.bottom_radius = 0.037
		stick.height = 0.36
		stick.radial_segments = 14
		_part(stick, Vector3(0, 0.10, -0.085 + i * 0.076), STICK, 0.75).rotation.z = PI * 0.5
	for side: float in [-0.11, 0.11]:
		_box(Vector3(0.035, 0.083, 0.245), Vector3(side, 0.10, -0.009), TAPE, 0.9)
	_box(Vector3(0.13, 0.045, 0.16), Vector3(0, 0.155, -0.01), DARK, 0.45)
	_screen = _box(Vector3(0.095, 0.006, 0.045), Vector3(0, 0.179, -0.05), Color(0.02, 0.05, 0.03), 0.2)
	for i: int in 9:
		_box(Vector3(0.02, 0.008, 0.016), Vector3(-0.03 + (i % 3) * 0.03, 0.18, -0.005 + (i / 3) * 0.023), Color(0.55, 0.56, 0.54), 0.6)
	var aerial := CylinderMesh.new()
	aerial.top_radius = 0.003
	aerial.bottom_radius = 0.004
	aerial.height = 0.16
	_part(aerial, Vector3(0.17, 0.15, 0.09), BRASS, 0.35)
	var bulb := SphereMesh.new()
	bulb.radius = 0.014
	bulb.height = 0.028
	_part(bulb, Vector3(0.17, 0.235, 0.09), Color(0.3, 0.02, 0.01), 0.3)
	_bulb = (get_child(-1) as MeshInstance3D).material_override
	for material: StandardMaterial3D in [_bulb, _screen]:
		material.emission_enabled = true
	_light.position = Vector3(0.17, 0.32, 0.09)
	_light.omni_range = 3.5
	_light.shadow_enabled = false
	add_child(_light)


func _process(_delta: float) -> void:
	_bulb.emission = light_color
	_bulb.emission_energy_multiplier = 0.1 + glow * 7.0
	_screen.emission = Color(0.25, 1.0, 0.45)
	_screen.emission_energy_multiplier = 0.35 + glow * 0.6
	_light.light_color = light_color
	_light.light_energy = glow * 1.6
	_light.visible = glow > 0.02


func _box(size: Vector3, at: Vector3, color: Color, rough: float) -> StandardMaterial3D:
	var box := BoxMesh.new()
	box.size = size
	return _part(box, at, color, rough).material_override


func _part(mesh: Mesh, at: Vector3, color: Color, rough: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	material.metallic = 0.8 if color == BRASS else 0.0
	part.mesh = mesh
	part.material_override = material
	part.position = at
	add_child(part)
	return part
