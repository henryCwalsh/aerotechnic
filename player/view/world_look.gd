class_name WorldLook
## Draws parts of the first-person view as things that stand in the world.

static var _world_materials: Dictionary[Material, Material] = {}
## Model file to its light meshes, by the name of the part.
static var _light_meshes: Dictionary[String, Dictionary] = {}


## Held weapons are drawn close to the camera and only lit by their own light.
## This makes them ordinary things in the world.
static func apply(root: Node) -> void:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		_show_part(part)


static func _show_part(part: MeshInstance3D) -> void:
	part.layers = 1
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if part.material_override:
		part.material_override = _for_world(part.material_override)
		return
	_make_light(part)
	if part.mesh:
		for i: int in part.mesh.get_surface_count():
			var material := part.get_active_material(i)
			if material:
				part.set_surface_override_material(i, _for_world(material))


## Models made for your own hands have a cheaper one beside them, <name>_light.glb
## with the same parts.
static func _make_light(part: MeshInstance3D) -> void:
	var file := part.mesh.resource_path.get_slice("::", 0) if part.mesh else ""
	if not file.ends_with(".glb"):
		return
	if not _light_meshes.has(file):
		_light_meshes[file] = _read_light(file.trim_suffix(".glb") + "_light.glb")
	var light := _light_meshes[file].get(part.name) as Mesh
	if light == null or light == part.mesh:
		return
	# Its surfaces can come in another order.
	var known: Dictionary[String, Material] = {}
	for i: int in part.mesh.get_surface_count():
		known[part.mesh.surface_get_material(i).resource_name] = part.get_active_material(i)
	part.mesh = light
	for i: int in light.get_surface_count():
		part.set_surface_override_material(i, known.get(light.surface_get_material(i).resource_name) as Material)


static func _read_light(file: String) -> Dictionary:
	var meshes: Dictionary = {}
	if ResourceLoader.exists(file):
		var model := (load(file) as PackedScene).instantiate()
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			meshes[part.name] = part.mesh
		model.free()
	return meshes


static func _for_world(material: Material) -> Material:
	if not _world_materials.has(material):
		var copy := material.duplicate() as Material
		if copy is ShaderMaterial:
			(copy as ShaderMaterial).set_shader_parameter(&"z_clip", 1.0)
		elif copy is BaseMaterial3D:
			(copy as BaseMaterial3D).use_z_clip_scale = false
		_world_materials[material] = copy
	return _world_materials[material]
