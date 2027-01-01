class_name BreachView
extends Node3D
## Shows the two points of Breach and the charge with its light, its beeps and
## its blast. Only reads the rules.

const CHARGE: PackedScene = preload("res://models/satchel.tscn")
const RING: Shader = preload("res://world/hill_ring.gdshader")
const RING_HEIGHT: float = 0.9
const CHARGE_SIZE: float = 1.7
const ARMED: Color = Color(1.0, 0.30, 0.12)
const BLAST_RADIUS: float = 7.0
const BLAST_TIME: float = 0.9
## Seconds between two beeps, with all of the time left and at the end.
const SLOW: float = 1.0
const FAST: float = 0.14
const FLASH: float = 0.09

var _rules: MatchRules
var _rings: Array[MeshInstance3D] = []
var _charge: Node3D
var _light: OmniLight3D
var _was: int = Breach.Stage.WAITING
var _to_beep: float = 0.0
## Goes on between the whole seconds that are sent.
var _left: float = 0.0


func _ready() -> void:
	_rules = Net.match_.rules
	_was = _rules.breach.stage
	for index: int in 2:
		_rings.append(_new_ring())
	_charge = CHARGE.instantiate()
	_charge.scale = Vector3.ONE * CHARGE_SIZE
	add_child(_charge)
	_light = OmniLight3D.new()
	_light.light_color = ARMED
	_light.omni_range = 4.0
	_light.shadow_enabled = false
	add_child(_light)


func _process(delta: float) -> void:
	var breach := _rules.breach
	for index: int in 2:
		var ring := _rings[index]
		ring.global_position = breach.place(index) + Vector3.UP * (RING_HEIGHT * 0.5 + 0.02)
		ring.visible = breach.site < 0 or breach.site == index and breach.stage == Breach.Stage.ARMED
		var material := ring.material_override as ShaderMaterial
		var now: Color = material.get_shader_parameter(&"color")
		material.set_shader_parameter(&"color", now.lerp(color_of(breach, index), 1.0 - exp(-10.0 * delta)))
	if breach.stage != _was:
		if breach.stage == Breach.Stage.DONE and breach.how == Breach.How.BLOWN:
			_blow(breach.place(breach.site))
		_was = breach.stage
		_to_beep = 0.0
		_left = breach.seconds
	var is_armed := breach.stage == Breach.Stage.ARMED
	_charge.visible = is_armed or breach.stage == Breach.Stage.DONE and breach.how == Breach.How.DEFUSED
	_light.visible = is_armed
	if _charge.visible:
		_charge.global_position = breach.place(breach.site) + Vector3.UP * 0.02
		_light.global_position = _charge.global_position + Vector3.UP * 0.45
	if is_armed:
		_beep(breach, delta)


func _beep(breach: Breach, delta: float) -> void:
	_left = clampf(_left - delta, breach.seconds - 1.0, breach.seconds)
	_to_beep -= delta
	var wait := lerpf(FAST, SLOW, clampf(_left / _rules.tuning.fuse_time, 0.0, 1.0))
	if _to_beep <= 0.0:
		_to_beep = wait
		WorldSounds.at(Sounds.of(&"core_countdown"), _charge.global_position, -6.0, 9.0, 1.5)
	_light.light_energy = 3.0 * smoothstep(wait - FLASH * 2.0, wait, _to_beep)


func _blow(place: Vector3) -> void:
	BulletEffects.explode(self, place + Vector3.UP * 0.4, BLAST_RADIUS, BLAST_TIME)
	WorldSounds.at(Sounds.of(&"satchel_blast"), place, 4.0, 24.0, 0.8)


## The colour of whoever holds it: the defenders, until the charge is armed.
static func color_of(breach: Breach, index: int) -> Color:
	if breach.contested[index]:
		return Objectives.CONTESTED
	if breach.stage == Breach.Stage.ARMED and breach.site == index:
		return ARMED
	return MatchRules.TEAM_COLORS[breach.defenders()]


func _new_ring() -> MeshInstance3D:
	var tube := CylinderMesh.new()
	tube.top_radius = _rules.tuning.breach_radius
	tube.bottom_radius = _rules.tuning.breach_radius
	tube.height = RING_HEIGHT
	tube.radial_segments = 64
	tube.cap_top = false
	tube.cap_bottom = false
	var material := ShaderMaterial.new()
	material.shader = RING
	material.set_shader_parameter(&"color", Objectives.NEUTRAL)
	var ring := MeshInstance3D.new()
	ring.mesh = tube
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	return ring
