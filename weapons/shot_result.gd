class_name ShotResult
extends RefCounted
## What one bullet did. Effects and UI read this.

var from: Vector3
var to: Vector3
var normal: Vector3 = Vector3.ZERO
var hit_something: bool = false
## Above zero only if something with health was hurt.
var damage: float = 0.0
## Whoever it hit, hurt or not. Null for walls.
var victim: Node3D
var killed: bool = false
var headshot: bool = false
## Stopped by a sword block, and sent back if it was a bullet.
var blocked: bool = false
## Fired by the left one of two guns, see RifleTuning.is_pair.
var left: bool = false
