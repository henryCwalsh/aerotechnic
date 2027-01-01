class_name MapGlows
extends Node3D
## Where the neon of a map shines, and in which colour. art/bake_light.gd turns
## this into light on the walls and floors. One per map, called "Glows", a child
## of the map's root. The signs themselves are part of the map's model.

## Just in front of each sign, in the space of the map.
@export var spots: PackedVector3Array
## One for each spot. Alpha is how strong it is: 1 is a big sign.
@export var colors: PackedColorArray


## The ones of a map, or null if it has none.
static func of(map: Node) -> MapGlows:
	var glows := map.get_node_or_null(^"Glows") as MapGlows
	return glows if glows and not glows.spots.is_empty() else null


## How far the light of a spot reaches, in metres.
static func reach(strength: float) -> float:
	return clampf(13.0 * sqrt(strength), 3.0, 20.0)
