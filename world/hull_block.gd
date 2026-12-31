class_name HullBlock
extends StaticBody3D
## A solid with any number of flat sides around its points, for what is no box:
## spires, barrels, braces, arches. Never drawn: the map's look does that.

@export var points: PackedVector3Array


func _ready() -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
