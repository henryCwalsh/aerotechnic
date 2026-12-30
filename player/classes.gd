class_name Classes
## The classes a player can choose, and the choice made on this computer.
## To add one: give its weapon a Kit and a TAKE_ action, add a line to ALL, and
## make its picture with art/class_pictures.gd.
## The bow and the launcher still work but are left out of ALL for now.

const ALL: Array[Dictionary] = [
	{
		"name": "Rifle", "kit": WeaponHolder.Kit.GUN, "take": InputCommand.Action.TAKE_GUN,
		"about": "Best at medium range",
		"moves": [[&"fire", "Shoot"], [&"reload", "Reload"], [&"dash", "Blink"], [&"jump", "Hover in the air"]],
		"picture": "res://ui/class_pictures/rifle.png",
	},
	{
		"name": "Katana", "kit": WeaponHolder.Kit.SWORD, "take": InputCommand.Action.TAKE_SWORD,
		"about": "Fast, and deadly up close",
		"moves": [[&"fire", "Slash"], [&"block", "Block and deflect"], [&"dash", "Dash"], [&"grapple", "Grapple"]],
		"picture": "res://ui/class_pictures/katana.png",
	},
]

## Index in ALL, or -1 before the first choice. Survives changing maps.
static var chosen: int = -1


## The button that takes up the chosen weapon, or 0 if it is already in hand.
static func button_for(kit: int) -> int:
	if chosen < 0 or ALL[chosen].kit == kit:
		return 0
	return ALL[chosen].take
