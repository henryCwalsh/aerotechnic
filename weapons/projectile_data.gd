class_name ProjectileData
extends RefCounted
## One arrow, grenade, shuriken or bola in flight. Part of WeaponData, so it can be saved and
## restored with it.

## The number is sent over the network, so add new ones at the end.
enum Kind { ARROW, GRENADE, SHURIKEN, BOLA }

var id: int = 0
var kind: Kind = Kind.ARROW
var position: Vector3 = Vector3.ZERO
## Where it was a tick ago, so drawing can be smooth.
var previous_position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var ticks_left: int = 0
## Arrows and shurikens. For an arrow it is set by how far the bow was drawn.
var damage: float = 0.0
## Sent back by a sword block. It then belongs to whoever blocked it.
var deflected: bool = false


func copy() -> ProjectileData:
	var other := ProjectileData.new()
	other.id = id
	other.kind = kind
	other.position = position
	other.previous_position = previous_position
	other.velocity = velocity
	other.ticks_left = ticks_left
	other.damage = damage
	other.deflected = deflected
	return other
