class_name ProjectileHit
extends RefCounted
## How an arrow or grenade ended. Effects and UI read this.

var kind: ProjectileData.Kind
var position: Vector3
var normal: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.ZERO
## Damage dealt to others, never to the shooter.
var damage: float = 0.0
var killed: bool = false
## A sword block stopped the direct hit.
var blocked: bool = false
## Landed in the world rather than on a body.
var hit_world: bool = false
