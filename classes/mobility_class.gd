class_name MobilityClass
extends Resource
## What a player class can do. Each class is one .tres file in this folder.
## Turning something off only stops it from starting; its code and tuning stay
## in place for the classes that use it. The defaults are the original class.

@export var display_name: String = ""
## One line for the class menu.
@export var summary: String = ""

@export_group("Movement")
## Jumping just as you land keeps and builds speed. See movement.tres.
@export var bunny_hop: bool = true

@export_group("Sword moves")
@export var wall_run: bool = true
@export var grapple: bool = true
@export var speed_shot: bool = true

@export_group("Gun moves")
@export var blink: bool = true
@export var hover: bool = true

@export_group("Weapons")
@export var bow: bool = true
@export var launcher: bool = true

@export_group("Demolition")
## Carries a shotgun in place of the rifle.
@export var shotgun: bool = false
## Satchels take over the swap key, and swapping moves to F.
@export var satchels: bool = false
## Kicks off any wall hit in the air.
@export var wall_kick: bool = false
