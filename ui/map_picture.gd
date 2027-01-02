class_name MapPicture
extends Resource
## What the minimap knows about a map: a picture of each floor from straight above,
## and which part of the world they show. Made by art/minimap_pictures.gd, which
## also says how to make them again.

const FOLDER: String = "res://ui/minimaps/"

## The part of the world in the pictures, in meters: x to the right, z downwards.
## The top of a picture is -Z, which the minimap calls north.
@export var area: Rect2
## The height from which each floor counts, lowest first.
@export var floors: PackedFloat32Array

var pictures: Array[Texture2D] = []


## Null if there is none for this scene, like for the test room.
static func of(scene: String) -> MapPicture:
	var path := FOLDER + scene + ".tres"
	if not ResourceLoader.exists(path):
		return null
	var found := load(path) as MapPicture
	if found.pictures.is_empty():
		for i: int in found.floors.size():
			if not ResourceLoader.exists(picture_path(scene, i)):
				found.pictures.clear()
				return null
			found.pictures.append(load(picture_path(scene, i)) as Texture2D)
	return found


static func picture_path(scene: String, level: int) -> String:
	return "%s%s_%d.webp" % [FOLDER, scene, level]


## Where a place is in the pictures: 0 to 1 from the top left corner.
func share_of(place: Vector3) -> Vector2:
	return (Vector2(place.x, place.z) - area.position) / area.size


## The floor for someone whose feet are at this height. now is the one they were on:
## it only changes in the air once they are well above the next, so that a jump
## does not change the picture.
func floor_at(height: float, now: int = -1, in_air: bool = false) -> int:
	var found := 0
	for i: int in floors.size():
		if height >= floors[i] + (1.5 if in_air and i > now and now >= 0 else -0.4 if i <= now else 0.0):
			found = i
	return found
