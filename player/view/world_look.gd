class_name WorldLook
## Draws parts of the first-person view as things that stand in the world.

static var _world_materials: Dictionary[Material, Material] = {}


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
