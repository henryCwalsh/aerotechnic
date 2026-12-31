class_name Loadouts
## The weapons a player can pick in the loadout menu, and what they picked last
## for each class. Avatars choose theirs on the Avatar screen instead.
## To add a weapon here, add a line to WEAPONS. The bow and the grenade launcher
## are left out until they have real models.

## Kit, name, one line about it, model, how far the model is rolled in degrees
## to lie on its side, its tuning file, and three facts as [title, text]. A
## StringName is a value of the tuning file instead.
const WEAPONS: Array[Dictionary] = [
	{"kit": WeaponHolder.Kit.GUN, "name": "Rifle", "about": "Steady at medium range", "model": "res://models/rifle.tscn", "roll": 0.0,
		"tuning": "rifle", "facts": [["Damage", &"damage"], ["Range", "Medium"], ["Rounds", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.SHOTGUN, "name": "Shotgun", "about": "Right click fires a push shot, then aims down the iron sight for a tighter blast",
		"model": "res://models/shotgun.tscn", "roll": 0.0, "tuning": "shotgun", "facts": [["Pellets", &"pellets"], ["Each", &"damage"], ["Shells", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.SNIPER_SHOTGUN, "name": "Sniper shotgun", "about": "Right click fires a push shot, then opens the scope for one exact bullet",
		"model": "res://models/shotgun.tscn", "roll": 0.0, "tuning": "sniper_shotgun", "facts": [["Scoped", &"slug_damage"], ["Scoped head", &"slug_head_damage"], ["Shells", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.SNIPER, "name": "Sniper rifle", "about": "One hit, one kill", "model": "res://models/sniper.tscn", "roll": 0.0,
		"tuning": "sniper", "facts": [["Damage", &"damage"], ["Range", "Any"], ["Rounds", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.SWORD, "name": "Katana", "about": "Slash, block bullets, and stab from behind", "model": "res://models/katana.tscn", "roll": -90.0,
		"tuning": "sword", "facts": [["Slash", &"damage"], ["Stab", &"stab_damage"], ["Backstab", "Kills"]]},
]
const COUNT: int = 2
const SECTION: String = "loadouts"


static func info_of(kit: int) -> Dictionary:
	for weapon: Dictionary in WEAPONS:
		if weapon.kit == kit:
			return weapon
	return {}


## The text of one fact.
static func fact(weapon: Dictionary, line: Array) -> String:
	if line[1] is String:
		return line[1]
	return str(roundi((load("res://tuning/%s.tres" % weapon.tuning) as Resource).get(line[1])))


## Two different weapons that are really on offer.
static func is_valid(kits: Array[int]) -> bool:
	return kits.size() == COUNT and kits[0] != kits[1] and not info_of(kits[0]).is_empty() and not info_of(kits[1]).is_empty()


static func default_for(card: int) -> Array[int]:
	return Classes.LOADOUTS[Classes.ALL[card].loadout].kits.duplicate()


## What was picked last for a class, by its place in Classes.ALL. Empty for an Avatar.
static func saved_for(card: int) -> Array[int]:
	var usual := default_for(card)
	var saved: Variant = AvatarBuild.settings().get_value(SECTION, Classes.ALL[card].name, usual)
	var kits: Array[int] = []
	if saved is Array and (saved as Array).all(func(one: Variant) -> bool: return one is int):
		kits.assign(saved)
	return kits if is_valid(kits) else usual


static func save_for(card: int, kits: Array[int]) -> void:
	var settings := AvatarBuild.settings()
	settings.set_value(SECTION, Classes.ALL[card].name, kits)
	AvatarBuild.write_settings(settings)


## Hides the sight that this variant of a model does not have.
static func fit(model: Node, kit: int) -> void:
	for part: Array in [[^"Scope", WeaponHolder.Kit.SNIPER_SHOTGUN], [^"Sight", WeaponHolder.Kit.SHOTGUN]]:
		if model.has_node(part[0]):
			(model.get_node(part[0]) as Node3D).visible = kit == part[1]
