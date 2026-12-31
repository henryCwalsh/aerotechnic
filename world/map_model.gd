@tool
class_name MapModel
extends Node3D
## The look of a map: puts the materials on the model below it, by the names that
## the model's surfaces have. The solid part of a map is separate and not drawn.

const MATERIALS: String = "res://models/maps/materials/%s.tres"

## Off for what is far away.
@export var shadows: bool = true


func _ready() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		# The lamps skip this layer: their light on the map is worked out ahead of time.
		part.layers = GrayboxBlock.LAYER
		if not shadows:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i: int in part.mesh.get_surface_count():
			var name_of := part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i, load(MATERIALS % name_of) as Material)
