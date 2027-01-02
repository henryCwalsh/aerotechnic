class_name Loadouts
## The weapons a player can pick in the loadout menu, and what they picked last
## on this computer.
## To add a weapon here, add a line to WEAPONS. The bow and the grenade launcher
## are left out until they have real models.

## Kit, name, one line about it, model, how far the model is rolled in degrees
## to lie on its side (or "turn", how it is turned instead, for what is not seen
## from the side), its tuning file, and three facts as [title, text]. A
## StringName is a value of the tuning file instead, and with a true after it
## that is damage in ticks of health, shown out of 100. With "second" it only
## fits in the second place. With "pair" two of them are shown.
const WEAPONS: Array[Dictionary] = [
	{"kit": WeaponHolder.Kit.GUN, "name": "Rifle", "about": "Steady at medium range", "model": "res://models/rifle.tscn", "roll": 0.0,
		"tuning": "rifle", "facts": [["Damage", &"damage", true], ["Range", "Medium"], ["Rounds", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.SHOTGUN, "name": "Shotgun", "about": "Right click fires a Flint-Knock: a long shot that throws you back, and enemies too",
		"model": "res://models/shotgun.tscn", "roll": 0.0, "tuning": "shotgun", "facts": [["Up close", &"full_blast", true], ["Pellets", &"pellets"], ["Shells", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.SNIPER, "name": "Sniper rifle", "about": "One shot to the head kills, two to the body", "model": "res://models/sniper.tscn", "roll": 0.0,
		"tuning": "sniper", "facts": [["Damage", &"damage", true], ["Range", "Any"], ["Rounds", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.SWORD, "name": "Katana", "about": "Slash, block bullets, and stab from behind", "model": "res://models/katana.tscn", "roll": -90.0,
		"tuning": "sword", "facts": [["Slash", &"damage", true], ["Stab", &"stab_damage", true], ["Backstab", "Kills"]]},
	{"kit": WeaponHolder.Kit.DEAGLE, "name": "Heavy pistol", "about": "One shot to the head kills, two to the body. Kicks hard", "model": "res://models/deagle.tscn", "roll": 0.0,
		"tuning": "deagle", "facts": [["Damage", &"damage", true], ["Range", "Medium"], ["Rounds", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.UZIS, "name": "Twin SMGs", "about": "One in each hand. Very fast, and best up close", "model": "res://models/uzi.tscn", "roll": 0.0, "pair": true,
		"tuning": "uzis", "facts": [["Damage", &"damage", true], ["Per second", &"shots_per_second"], ["Rounds", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.RAILGUN, "name": "Railgun", "about": "Hold fire to charge. One hit kills, and no block stops it", "model": "res://models/railgun.tscn", "roll": 0.0,
		"tuning": "railgun", "facts": [["Any hit", "Kills"], ["Range", "Any"], ["Rounds", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.GOLDEN, "name": "Golden gun", "about": "One bullet, one kill, then a reload", "model": "res://models/golden_gun.tscn", "roll": 0.0,
		"tuning": "golden", "facts": [["Any hit", "Kills"], ["Range", "Any"], ["Rounds", &"magazine_size"]]},
	{"kit": WeaponHolder.Kit.GRIMOIRE, "name": "Grimoire", "about": "Casts fire that keeps burning whoever it hits", "model": "res://models/grimoire.tscn", "turn": Vector3(55, 0, 0),
		"tuning": "grimoire", "facts": [["Hit", &"damage", true], ["Burn", &"burn_damage", true], ["Range", "Medium"]]},
	{"kit": WeaponHolder.Kit.SHURIKEN, "name": "Shuriken", "about": "Thrown. Two to the head kill, three to the body", "model": "res://models/shuriken.tscn", "turn": Vector3(65, 0, 0),
		"tuning": "shuriken", "facts": [["Damage", &"damage", true], ["To the head", &"head_damage", true], ["Range", "Medium"]]},
	{"kit": WeaponHolder.Kit.BOLA, "name": "Bola", "about": "Ties up their legs: slow, and no jumps or abilities. Second weapon only", "model": "res://models/bola.tscn", "roll": 0.0,
		"second": true, "tuning": "bola", "facts": [["Damage", "None"], ["Holds", "1.5 s"], ["Recharge", "8 s"]]},
]
const COUNT: int = 2
const SECTION: String = "loadouts"
const KEY: String = "picked"
## The number of a gun that is gone, in what was saved before.
const OLD_SNIPER_SHOTGUN: int = 6
const DEFAULT: Array[int] = [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SHOTGUN]


static func info_of(kit: int) -> Dictionary:
	for weapon: Dictionary in WEAPONS:
		if weapon.kit == kit:
			return weapon
	return {}


## The text of one fact.
static func fact(weapon: Dictionary, line: Array) -> String:
	if line[1] is String:
		return line[1]
	var number: float = (load("res://tuning/%s.tres" % weapon.tuning) as Resource).get(line[1])
	if line.size() > 2:
		return str(DamageStyle.out_of_100(number))
	return str(roundi(number))


## Whether a weapon on offer can go in this place, 0 or 1.
static func fits(kit: int, place: int) -> bool:
	var weapon := info_of(kit)
	return not weapon.is_empty() and (place > 0 or not weapon.get("second", false))


## Two different weapons that are really on offer.
static func is_valid(kits: Array[int]) -> bool:
	return kits.size() == COUNT and kits[0] != kits[1] and fits(kits[0], 0) and fits(kits[1], 1)


## What was picked last on this computer.
static func saved() -> Array[int]:
	var found: Variant = AvatarBuild.settings().get_value(SECTION, KEY, DEFAULT)
	var kits: Array[int] = []
	if found is Array and (found as Array).all(func(one: Variant) -> bool: return one is int):
		kits.assign(found)
	var gone := kits.find(OLD_SNIPER_SHOTGUN)
	if gone >= 0:
		kits[gone] = WeaponHolder.Kit.GUN if kits.has(WeaponHolder.Kit.SHOTGUN) else WeaponHolder.Kit.SHOTGUN
	return kits if is_valid(kits) else DEFAULT.duplicate()


static func save(kits: Array[int]) -> void:
	var settings := AvatarBuild.settings()
	settings.set_value(SECTION, KEY, kits)
	AvatarBuild.write_settings(settings)
