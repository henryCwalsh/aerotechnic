class_name ModeProps
extends Node3D
## What the modes in net/modes have on the map: the zones, the tags and the crown.
## Only reads the rules.

const GOLD: Color = Color(1.0, 0.76, 0.26)
const TAG_HIGH: float = 0.85
## From the top of the body of whoever wears it, which is a little above the helmet.
const CROWN_ABOVE: float = -0.12

var _rules: MatchRules
var _rings: Array[ShaderMaterial] = []
var _letters: Array[Label3D] = []
## Tag number to what shows it.
var _tags: Dictionary[int, Node3D] = {}
var _crown: Node3D
var _time: float = 0.0


func _ready() -> void:
	process_priority = 30  # After the players have been moved.
	_rules = Net.match_.rules
	if _rules.extra is ZonesRules:
		for i: int in (_rules.extra as ZonesRules).places().size():
			_add_zone(i)
	elif _rules.extra is CrownRules:
		_crown = make_crown()
		add_child(_crown)


func _process(delta: float) -> void:
	_time += delta
	if _rules.extra is ZonesRules:
		_show_zones(_rules.extra, delta)
	elif _rules.extra is TagsRules:
		_show_tags(_rules.extra)
	elif _rules.extra is CrownRules:
		_show_crown(_rules.extra)


# --- Zones ---

static func zone_color(zones: ZonesRules, zone: int) -> Color:
	if zones.contested[zone]:
		return Objectives.CONTESTED
	return MatchRules.TEAM_COLORS[zones.owners[zone]].lightened(0.1) if zones.owners[zone] else Objectives.NEUTRAL


func _add_zone(zone: int) -> void:
	var ring := Objectives.make_ring(_rules.tuning.zone_radius)
	add_child(ring)
	var place := (_rules.extra as ZonesRules).places()[zone]
	ring.global_position = place + Vector3.UP * (Objectives.RING_HEIGHT * 0.5 + 0.02)
	_rings.append(ring.material_override as ShaderMaterial)
	# Its letter lies on the floor.
	for turn: float in [0.0, PI]:
		var letter := Label3D.new()
		letter.text = ZonesRules.NAMES[zone]
		letter.font = MenuStyle.title_font()
		letter.font_size = 220
		letter.outline_size = 0
		letter.pixel_size = 0.007
		letter.double_sided = false
		letter.rotation = Vector3(-PI * 0.5, turn, 0.0)
		add_child(letter)
		letter.global_position = place + Vector3(0.0, 0.04, 1.5 * cos(turn))
		_letters.append(letter)


func _show_zones(zones: ZonesRules, delta: float) -> void:
	for i: int in _rings.size():
		var now: Color = _rings[i].get_shader_parameter(&"color")
		now = now.lerp(zone_color(zones, i), 1.0 - exp(-10.0 * delta))
		_rings[i].set_shader_parameter(&"color", now)
		_letters[i * 2].modulate = Color(now, 0.7)
		_letters[i * 2 + 1].modulate = Color(now, 0.7)


# --- Tags ---

func _show_tags(tags: TagsRules) -> void:
	var here: Dictionary[int, bool] = {}
	for tag: Array in tags.tags:
		here[tag[0]] = true
		if not _tags.has(tag[0]):
			_tags[tag[0]] = make_tag(MatchRules.TEAM_COLORS[tag[1]])
			add_child(_tags[tag[0]])
		_tags[tag[0]].global_position = (tag[2] as Vector3) + Vector3.UP * (TAG_HIGH + 0.07 * sin(_time * 2.4 + tag[0]))
		_tags[tag[0]].rotation.y = _time * 1.9 + tag[0]
	for number: int in _tags.keys():
		if not here.has(number):
			_tags[number].queue_free()
			_tags.erase(number)


static func make_tag(color: Color) -> Node3D:
	var tag := Node3D.new()
	var metal := _shine(color, 0.9)
	var plate := CylinderMesh.new()
	plate.top_radius = 0.19
	plate.bottom_radius = 0.19
	plate.height = 0.035
	plate.radial_segments = 24
	plate.rings = 1
	_piece(tag, plate, metal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(0.8, 1.35, 1.0)), Vector3.ZERO))
	# Its name, hammered into it.
	for i: int in 3:
		var line := BoxMesh.new()
		line.size = Vector3(0.16 if i < 2 else 0.10, 0.02, 0.05)
		_piece(tag, line, _shine(Color(0.05, 0.05, 0.06), 0.0), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.07 - i * 0.065, 0.0)))
	var loop := TorusMesh.new()
	loop.inner_radius = 0.055
	loop.outer_radius = 0.075
	_piece(tag, loop, metal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.31, 0.0)))
	return tag


# --- Crown ---

## Where the crown is on this screen right now.
static func crown_place(crown: CrownRules) -> Vector3:
	var wearer: Player = Net.match_.players.get(crown.wearer) if crown.wearer else null
	if wearer == null:
		return crown.place + Vector3.UP * 0.9
	return (wearer.previous_position.lerp(wearer.global_position, Engine.get_physics_interpolation_fraction())
			+ Vector3.UP * (wearer.motor.data.body_height + CROWN_ABOVE))


func _show_crown(crown: CrownRules) -> void:
	# Your own would hang in front of your eyes.
	_crown.visible = crown.wearer == 0 or crown.wearer != Net.match_.local_id
	_crown.global_position = crown_place(crown)
	if crown.wearer and Net.match_.players.has(crown.wearer):
		_crown.rotation = Vector3(0.12, Net.match_.players[crown.wearer].input.yaw, 0.08)
		_crown.scale = Vector3.ONE
	else:
		_crown.global_position.y += 0.08 * sin(_time * 2.0)
		_crown.rotation = Vector3(0.0, _time * 1.2, 0.0)
		_crown.scale = Vector3.ONE * 1.9


static func make_crown() -> Node3D:
	var crown := Node3D.new()
	var gold := _shine(GOLD, 0.55)
	var band := CylinderMesh.new()
	band.top_radius = 0.165
	band.bottom_radius = 0.15
	band.height = 0.07
	band.radial_segments = 20
	band.cap_top = false
	band.cap_bottom = false
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	_piece(crown, band, gold, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.035, 0.0)))
	for i: int in 7:
		var way := Basis(Vector3.UP, TAU * i / 7.0)
		var spike := PrismMesh.new()
		spike.size = Vector3(0.145, 0.12, 0.014)
		_piece(crown, spike, gold, Transform3D(way * Basis(Vector3.RIGHT, 0.16), way * Vector3(0.0, 0.125, 0.168)))
		var pearl := SphereMesh.new()
		pearl.radius = 0.02
		pearl.height = 0.04
		pearl.radial_segments = 10
		pearl.rings = 5
		_piece(crown, pearl, _shine(Color(0.95, 0.95, 0.97), 0.3), Transform3D(Basis.IDENTITY, way * Vector3(0.0, 0.19, 0.178)))
	return crown


static func _shine(color: Color, glow: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.6
	material.roughness = 0.3
	material.emission_enabled = glow > 0.0
	material.emission = color
	material.emission_energy_multiplier = glow
	return material


static func _piece(parent: Node3D, mesh: Mesh, material: Material, at: Transform3D) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.transform = at
	parent.add_child(piece)
