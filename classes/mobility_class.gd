class_name MobilityClass
extends Resource
## Which movement abilities a player class has. Each class is one .tres file in
## this folder. Turning a move off only stops it from starting; its code and
## tuning stay in place for the classes that use it.

@export var display_name: String = ""

@export_group("Sword moves")
@export var wall_run: bool = true
@export var grapple: bool = true

@export_group("Gun moves")
@export var blink: bool = true
