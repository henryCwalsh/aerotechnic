class_name MobilityClass
extends Resource
## What a player class can do. Each class is one .tres file in this folder.
## Turning something off only stops it from starting; its code and tuning stay
## in place for the classes that use it. The defaults are the original class.

## Which weapon the class's moves come with. BY_WEAPON changes them with what is
## in hand; the others keep one set whatever weapon the player picked.
enum Moves { BY_WEAPON, NONE, GUN, SWORD, SNIPER }

@export var display_name: String = ""
## One line for the class menu.
@export var summary: String = ""

@export var moves: Moves = Moves.BY_WEAPON
## The weapons it starts with, as WeaponHolder.Kit numbers, the first in hand.
## The loadout menu changes them. Empty for classes that use the switches under
## Weapons and Demolition instead.
@export var kits: Array[int] = []

@export_group("Movement")
## Jumping just as you land keeps and builds speed. See movement.tres.
@export var bunny_hop: bool = true

@export_group("Sword moves")
@export var wall_run: bool = true
## Kicks off walls hit nearly head-on, with the sword out.
@export var head_on_kick: bool = true
## Also works with the sniper rifle.
@export var grapple: bool = true
@export var speed_shot: bool = true

@export_group("Gun moves")
@export var blink: bool = true
@export var hover: bool = true

@export_group("Weapons")
## The rifle.
@export var gun: bool = true
@export var bow: bool = true
@export var launcher: bool = true
@export var sword: bool = false
## The shotgun with an iron sight.
@export var shotgun: bool = false
## The one with a scope.
@export var sniper_shotgun: bool = false
@export var sniper: bool = false

@export_group("Demolition")
## Satchels take over the swap key, and swapping moves to F.
@export var satchels: bool = false
## Kicks off any wall hit in the air.
@export var wall_kick: bool = false

@export_group("Height")
## Launches straight up from the ground.
@export var updraft: bool = false
## A longer, quicker grapple that builds speed with every hook and helps you
## aim, with a bunny hop after. See updraft.tres.
@export var fast_harpoon: bool = false

@export_group("Avatar")
## Every move works with every weapon and has its own key, and any number of
## weapons can be carried. Everything below only matters with this.
@export var free_moves: bool = false
@export var dash: bool = false
## Does nothing now: with free moves the updraft always works once in the air.
@export var air_updraft: bool = false
## Blink goes the way you are moving instead of straight back.
@export var blink_any_way: bool = false
@export_subgroup("Running and sliding")
@export var sprint: bool = false
## Sprints without holding the key. The key walks instead.
@export var always_sprint: bool = false
## Sliding out of a sprint starts faster and lasts longer.
@export var power_slide: bool = false
## Jumping out of a slide throws you forward.
@export var slide_jump: bool = false
@export_subgroup("Jumping")
@export var air_jump: bool = false
## Crouch on the ground to charge a high jump.
@export var charge_jump: bool = false
## Holding jump hops every time you land, perfectly timed. Needs bunny_hop.
@export var auto_hop: bool = false
## Strafing and turning in the air builds speed.
@export var air_strafe: bool = false
@export_subgroup("In the air")
@export var ground_pound: bool = false
@export var glide: bool = false
## Hold jump against a wall to run up it.
@export var wall_climb: bool = false


## The same class with other weapons.
func with_kits(wanted: Array[int]) -> MobilityClass:
	if wanted.is_empty() or wanted == kits or kits.is_empty():
		return self
	var made := duplicate() as MobilityClass
	made.kits = wanted
	return made
