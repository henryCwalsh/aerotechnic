class_name RemotePlayer
## Turns the first-person player scene into one that others can look at: the
## same weapons, arms and animations, plus a body, a name and sounds with a place.

const COLORS: Array[Color] = [
	Color(0.80, 0.33, 0.27), Color(0.27, 0.52, 0.80), Color(0.36, 0.66, 0.38), Color(0.86, 0.66, 0.24),
	Color(0.60, 0.40, 0.75), Color(0.25, 0.68, 0.70), Color(0.85, 0.50, 0.65), Color(0.55, 0.55, 0.58)]
## Sounds that only tell the shooter something.
const PRIVATE_SOUNDS: Array[String] = ["Hit", "Kill", "GrappleReady"]

static var _world_materials: Dictionary[Material, Material] = {}


## Call before the player enters the tree.
static func dress(player: Player, id: int) -> void:
	var view := player.get_node(^"PlayerView") as PlayerView
	view.is_remote = true
	(view.get_node(^"Camera3D") as Camera3D).current = false
	view.get_node(^"Camera3D/ViewModelLight").free()
	for part: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
		_show_in_world(part)
	for sound: AudioStreamPlayer in view.find_children("*", "AudioStreamPlayer", true, false):
		_give_place(sound)
	var body := RemoteBody.new()
	body.name = "Body"
	if Net.roster.has(id):
		body.color = COLORS[int(Net.roster[id].color) % COLORS.size()]
	body.id = id
	player.add_child(body)


## Held weapons are drawn close to the camera and only lit by their own light.
static func _show_in_world(part: MeshInstance3D) -> void:
	part.layers = 1
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if part.material_override:
		part.material_override = _for_world(part.material_override)
		return
	if part.mesh:
		for i: int in part.mesh.get_surface_count():
			var material := part.get_active_material(i)
			if material:
				part.set_surface_override_material(i, _for_world(material))


static func _for_world(material: Material) -> Material:
	if not _world_materials.has(material):
		var copy := material.duplicate() as Material
		if copy is ShaderMaterial:
			(copy as ShaderMaterial).set_shader_parameter(&"z_clip", 1.0)
		elif copy is BaseMaterial3D:
			(copy as BaseMaterial3D).use_z_clip_scale = false
		_world_materials[material] = copy
	return _world_materials[material]


static func _give_place(sound: AudioStreamPlayer) -> void:
	var placed := AudioStreamPlayer3D.new()
	placed.stream = sound.stream
	placed.volume_db = sound.volume_db + 6.0 if sound.name not in PRIVATE_SOUNDS else -80.0
	placed.max_polyphony = sound.max_polyphony
	placed.unit_size = 10.0
	var parent := sound.get_parent()
	var title := sound.name
	parent.remove_child(sound)
	sound.free()
	placed.name = title
	parent.add_child(placed)
