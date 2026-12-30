class_name MeleeHit
extends RefCounted
## One target struck by a swing. Effects and UI read this.

var position: Vector3
var damage: float = 0.0
var killed: bool = false
var stab: bool = false
var dash: bool = false
var from_behind: bool = false
