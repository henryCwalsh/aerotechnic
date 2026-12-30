class_name ArmPose
extends Resource
## How one hand holds one weapon. Written by art/arms.py.

## The hand in the space of the weapon model.
@export var hand: Transform3D
## How far each finger bone turns from rest, in the axes of the arm model.
@export var turns: Dictionary[String, Quaternion]
