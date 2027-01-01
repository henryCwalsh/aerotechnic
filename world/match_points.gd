class_name MatchPoints
extends Node3D
## Where things happen on a map: spawns, hills, flags and the core. Each map has one.
## Team 1 (red) lives at +Z, team 2 (blue) at -Z.

@export var spawns: Array[Vector3] = []
## Capture the flag always spawns a team at home.
@export var home_spawns_1: Array[Vector3] = []
@export var home_spawns_2: Array[Vector3] = []
## The floor in the middle of each hill. They are used in this order.
@export var hills: Array[Vector3] = []
## The floor in the middle of each of the three zones: one in the middle of the map and
## one on the way of each team. Empty where Zones is not played.
@export var zones: Array[Vector3] = []
@export var flag_1: Vector3
@export var flag_2: Vector3
## The floor under the core at a kickoff. The goals are CoreHoops.
@export var core_start: Vector3
## Where the bomb can be planted: A and B. The foot of each box is the floor.
@export var bomb_sites: Array[AABB] = []


func _enter_tree() -> void:
	add_to_group(&"match_points")


func home_spawns(team: int) -> Array[Vector3]:
	return home_spawns_1 if team == 1 else home_spawns_2


func flag(team: int) -> Vector3:
	return flag_1 if team == 1 else flag_2
