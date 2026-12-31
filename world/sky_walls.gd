class_name SkyWalls
extends StaticBody3D
## Invisible walls above the edge of a map, so that nobody flies out of it.
## They stop players and the core: bullets, arrows and harpoons go through.

const SKY_LAYER: int = 4
const THICKNESS: float = 4.0

## From the middle of the map to the outside of its walls.
@export var half_size: Vector2 = Vector2(27.0, 33.0)
@export var height: float = 100.0


func _ready() -> void:
	collision_layer = SKY_LAYER
	collision_mask = 0
	for side: float in [-1.0, 1.0]:
		_add(Vector3(side * (half_size.x + THICKNESS * 0.5), 0, 0), Vector3(THICKNESS, height, half_size.y * 2.0 + THICKNESS * 2.0))
		_add(Vector3(0, 0, side * (half_size.y + THICKNESS * 0.5)), Vector3(half_size.x * 2.0 + THICKNESS * 2.0, height, THICKNESS))


func _add(foot: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = foot + Vector3.UP * height * 0.5
	add_child(collider)
