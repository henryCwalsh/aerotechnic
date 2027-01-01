class_name Objectives
extends Node3D
## Shows the hill or the flags of the running match. Only reads the rules.

const FLAG: PackedScene = preload("res://models/flag.tscn")
const RING: Shader = preload("res://world/hill_ring.gdshader")
const NEUTRAL: Color = Color(0.95, 0.95, 0.92)
const CONTESTED: Color = Color(1.0, 0.62, 0.15)
const RING_HEIGHT: float = 1.1

var _ring: MeshInstance3D
var _ring_material: ShaderMaterial
var _flags: Array[Node3D] = [null]
var _cloths: Array[ShaderMaterial] = [null]
var _rules: MatchRules


func _ready() -> void:
	process_priority = 30  # After the players have been moved.
	_rules = Net.match_.rules
	if _rules.mode == MatchRules.Mode.HILL:
		_add_ring()
	else:
		for team: int in [1, 2]:
			_add_flag(team)


func _process(delta: float) -> void:
	if _ring:
		_ring.global_position = _rules.hill_place() + Vector3.UP * (RING_HEIGHT * 0.5 + 0.02)
		var wanted := hill_color(_rules)
		var now: Color = _ring_material.get_shader_parameter(&"color")
		_ring_material.set_shader_parameter(&"color", now.lerp(wanted, 1.0 - exp(-10.0 * delta)))
	for team: int in range(1, _flags.size()):
		_place_flag(team)


## The colour of whoever holds it.
static func hill_color(rules: MatchRules) -> Color:
	if rules.hill_owner == MatchRules.CONTESTED:
		return CONTESTED
	return Net.color_of(rules.hill_owner) if rules.hill_owner else NEUTRAL


## Where the flag is on this screen right now.
static func flag_place(rules: MatchRules, team: int) -> Vector3:
	var flag: Array = rules.flags[team]
	var carrier: Player = Net.match_.players.get(flag[1]) if flag[0] == MatchRules.FlagState.CARRIED else null
	if carrier == null:
		return flag[2]
	return carrier.previous_position.lerp(carrier.global_position, Engine.get_physics_interpolation_fraction())


func _place_flag(team: int) -> void:
	var state: int = _rules.flags[team][0]
	var id: int = _rules.flags[team][1]
	var flag := _flags[team]
	var carried := state == MatchRules.FlagState.CARRIED
	(flag.get_node(^"Foot") as Node3D).visible = not carried
	# Your own back would only be in the way.
	flag.visible = not (carried and id == Net.match_.local_id)
	flag.global_position = flag_place(_rules, team)
	_cloths[team].set_shader_parameter(&"wind", 2.0 if carried else 1.0)
	if carried and Net.match_.players.has(id):
		var player := Net.match_.players[id]
		var low := player.motor.tuning.stand_height - player.motor.data.body_height
		flag.rotation = Vector3(deg_to_rad(14.0), player.input.yaw, 0.0)
		flag.global_position += flag.basis * Vector3(0.0, 0.55 - low, 0.30)
		(flag.get_node(^"Cloth") as Node3D).rotation.y = -PI * 0.5  # Streams behind.
	else:
		(flag.get_node(^"Cloth") as Node3D).rotation.y = 0.0
		# A dropped one leans, so it does not look as if it belongs there.
		flag.rotation = Vector3(0.0, 0.6 * team, deg_to_rad(16.0) if state == MatchRules.FlagState.DROPPED else 0.0)


func _add_flag(team: int) -> void:
	var flag := FLAG.instantiate() as Node3D
	add_child(flag)
	var cloth := flag.get_node(^"Cloth") as MeshInstance3D
	var material := cloth.get_surface_override_material(0).duplicate() as ShaderMaterial
	material.set_shader_parameter(&"color", MatchRules.TEAM_COLORS[team])
	cloth.set_surface_override_material(0, material)
	cloth.extra_cull_margin = 0.5
	_flags.append(flag)
	_cloths.append(material)


func _add_ring() -> void:
	_ring = make_ring(_rules.tuning.hill_radius)
	_ring_material = _ring.material_override as ShaderMaterial
	add_child(_ring)


## A low wall of light. Its material has the "color".
static func make_ring(radius: float) -> MeshInstance3D:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = RING_HEIGHT
	tube.radial_segments = 64
	tube.cap_top = false
	tube.cap_bottom = false
	var material := ShaderMaterial.new()
	material.shader = RING
	material.set_shader_parameter(&"color", NEUTRAL)
	var ring := MeshInstance3D.new()
	ring.mesh = tube
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring
