class_name Classes
## Sets of moves. Players do not choose one: everybody plays the Avatar, with
## two weapons from the loadout screen and moves from the abilities screen. The
## others are what the game was built and is still tested with, and
## AvatarPresets offers most of them to start from.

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

## True once this computer's player has picked weapons. Survives changing maps.
static var picked: bool = false


## The button that gives the player their own build, or 0 if they have it.
static func button_for(data: WeaponData) -> int:
	return LOADOUT_ACTIONS[AVATAR] if picked and data.loadout != AVATAR else 0
