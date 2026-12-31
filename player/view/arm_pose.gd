class_name ArmPose
extends Resource
## How one hand holds one weapon. Written by art/arms.py.

## The hand in the space of the weapon model.
@export var hand: Transform3D
## How far each finger bone turns from rest, in the axes of the arm model.
@export var turns: Dictionary[String, Quaternion]
## The same grip with the fingers lifted off a little, for a hand at ease.
@export var loose: Dictionary[String, Quaternion]
## With the trigger pulled. Only where there is one.
@export var squeeze: Dictionary[String, Quaternion]
