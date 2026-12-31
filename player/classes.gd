class_name Classes
## The classes a player can choose, and the choice made on this computer.
## To add one: make its MobilityClass in the classes folder, list it in
## LOADOUTS and LOADOUT_ACTIONS, add a line to ALL, and make its picture with art/class_pictures.gd.
## The bow and the launcher still work but are left out of ALL for now.

## What a class can do, by WeaponData.loadout. The order is sent over the
## network, so add new ones at the end.
const LOADOUTS: Array[MobilityClass] = [
	preload("res://classes/original.tres"), preload("res://classes/new_class.tres"),
	preload("res://classes/falcon.tres"), preload("res://classes/avatar.tres"),
	preload("res://classes/rifle.tres"), preload("res://classes/katana.tres")]
## This one is only what an Avatar starts from: each player has a build of their own.
const AVATAR: int = 3
## The button that changes to each loadout.
const LOADOUT_ACTIONS: Array[int] = [InputCommand.Action.CLASS_ORIGINAL, InputCommand.Action.CLASS_JUNKRAT,
	InputCommand.Action.CLASS_FALCON, InputCommand.Action.CLASS_AVATAR,
	InputCommand.Action.CLASS_RIFLE, InputCommand.Action.CLASS_KATANA]

## A move is its key, what it does and perhaps a second key.
## The weapons are the player's choice, see Loadouts.
const ALL: Array[Dictionary] = [
	{
		"name": "Rifle", "loadout": 4,
		"about": "Best at medium range",
		"moves": [[&"fire", "Shoot"], [&"block", "Aim"], [&"lean_left", "Lean left, right", &"lean_right"],
			[&"dash", "Blink"], [&"jump", "Hover in the air"], [&"swap_kit_satchel", "Swap weapons"]],
		"picture": "res://ui/class_pictures/rifle.png",
	},
	{
		"name": "Katana", "loadout": 5,
		"about": "Fast, and deadly up close",
		"moves": [[&"fire", "Slash"], [&"block", "Block and deflect"], [&"dash", "Dash, cuts through people"], [&"grapple", "Grapple, stab up close"],
			[&"speed_shot", "Speed shot"], [&"swap_kit_satchel", "Swap weapons"]],
		"picture": "res://ui/class_pictures/katana.png",
	},
	{
		"name": "Junkrat", "loadout": 1,
		"about": "Satchels, wall kicks and hops",
		"moves": [[&"fire", "Shoot"], [&"block", "Push shot, then scope"], [&"swap_kit", "Throw or blow up satchel"],
			[&"swap_kit_satchel", "Swap weapons"]],
		"picture": "res://ui/class_pictures/junkrat.png",
	},
	{
		"name": "Falcon", "loadout": 2,
		"about": "Sniper that owns the high ground",
		"moves": [[&"fire", "Shoot"], [&"block", "Scope"],
			[&"dash", "Updraft from the ground"], [&"grapple", "Grapple to build speed"], [&"swap_kit_satchel", "Swap weapons"]],
		"picture": "res://ui/class_pictures/falcon.png",
	},
	{
		"name": "Avatar", "loadout": AVATAR,
		"about": "Every weapon and every move",
		"moves": [[&"avatar_builder", "Choose your abilities"], [&"avatar_sprint", "Sprint"],
			[&"crouch", "Slide"], [&"avatar_pound", "Ground pound"], [&"avatar_dash", "Dash"]],
		"picture": "res://ui/class_pictures/avatar.png",
	},
]

## Index in ALL, or -1 before the first choice. Survives changing maps.
static var chosen: int = -1


## The button that changes the player to the chosen class, or 0 if they already
## are it.
static func button_for(data: WeaponData) -> int:
	if chosen < 0 or data.loadout == ALL[chosen].loadout:
		return 0
	return LOADOUT_ACTIONS[ALL[chosen].loadout]
