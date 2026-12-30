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
## Also works with the sniper rifle.
@export var grapple: bool = true

@export_group("Gun moves")
@export var blink: bool = true
@export var hover: bool = true

@export_group("Weapons")
## The rifle, or the shotgun for classes that have it.
@export var gun: bool = true
@export var bow: bool = true
@export var launcher: bool = true

@export_group("Demolition")
## Carries a shotgun in place of the rifle.
@export var shotgun: bool = false
## Carries a sniper rifle in place of the sword.
@export var sniper: bool = false
## Satchels take over the swap key, and swapping moves to F.
@export var satchels: bool = false
## Kicks off any wall hit in the air.
@export var wall_kick: bool = false

@export_group("Height")
## Launches straight up from the ground.
@export var updraft: bool = false
## The grapple ends by throwing you above what it hooked. See updraft.tres.
@export var grapple_throw: bool = false
