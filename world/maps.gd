class_name Maps
## The maps a match can be on, and which modes each one is for.
## To add a map, put a line at the end: the number in this list is sent to the
## others. "plays" has the keys of MatchRules.MODES that it can be picked for. The
## menu, the host and the change to the next map all go by it. The picture in the
## menu is ui/maps/<name of the scene>.webp, made by art/map_cards.gd, and those for the
## minimap come from art/minimap_pictures.gd.

## What the open version of a map is for: everything but the modes that need rings or bomb sites.
const OPEN: Array[StringName] = [&"free", &"teams", &"hill", &"flags", &"zones", &"tags", &"crown", &"arsenal", &"outbreak", &"gungame", &"breach"]

const ALL: Array[Dictionary] = [
	{"name": "Arena", "path": "res://world/arena.tscn", "about": "The house, the alley and the long lane",
		"plays": [&"free", &"teams", &"hill", &"flags", &"tags", &"crown", &"arsenal", &"gungame", &"outbreak", &"breach"]},
	{"name": "Twin Keeps", "path": "res://world/twin_keeps.tscn", "about": "Two forts with a bridge between them",
		"plays": [&"teams", &"flags", &"zones", &"tags", &"breach"]},
	{"name": "Spire", "path": "res://world/spire.tscn", "about": "One tall tower and a lot of sky",
		"plays": [&"free", &"hill", &"crown", &"arsenal", &"gungame", &"breach"]},
	{"name": "Foundry", "path": "res://world/foundry.tscn", "about": "Small, two floors, close fights",
		"plays": [&"free", &"teams", &"hill", &"zones", &"tags", &"arsenal", &"gungame", &"outbreak", &"breach"]},
	{"name": "Slipstream", "path": "res://world/slipstream.tscn", "about": "Long ramps to surf and wide floors to bunny hop",
		"plays": [&"free", &"teams", &"flags", &"breach"]},
	{"name": "Skyring", "path": "res://world/skyring.tscn", "about": "Two rings in the sky",
		"plays": [&"core", &"bedlam", &"breach"]},
	{"name": "Thornwick", "path": "res://world/thornwick.tscn", "about": "A castle school with a pitch in its yard",
		"plays": [&"core", &"bedlam"]},
	{"name": "Brutal", "path": "res://world/brutal.tscn", "about": "Concrete towers, slopes and a bridge",
		"plays": [&"core", &"bedlam"]},
	{"name": "Azulejo", "path": "res://world/azulejo.tscn", "about": "A tiled town by the sea with two bomb sites",
		"plays": [&"bomb"]},
	{"name": "Monolith", "path": "res://world/monolith.tscn", "about": "A quartz temple over the sea, with columns, arches and gold",
		"plays": [&"free", &"teams", &"zones", &"tags", &"crown"]},
	{"name": "Paper West", "path": "res://world/paperwest.tscn", "about": "A frontier town folded from a picture book",
		"plays": [&"free", &"teams", &"flags", &"tags", &"arsenal", &"gungame", &"outbreak"]},
	{"name": "Inkwash", "path": "res://world/inkwash.tscn", "about": "A garden painted in ink, with a running stream under castle and mountains",
		"plays": [&"free", &"hill", &"crown", &"arsenal", &"gungame"]},
	{"name": "Afterglow", "path": "res://world/afterglow.tscn", "about": "A night market under a sun that never sets",
		"plays": [&"free", &"teams", &"tags", &"arsenal", &"gungame", &"outbreak"]},
	{"name": "Mirage", "path": "res://world/mirage.tscn", "about": "Stairs, arches and terraces in sunset colors",
		"plays": [&"free", &"hill", &"zones", &"crown"]},
	{"name": "Sunken", "path": "res://world/sunken.tscn", "about": "A drowned temple below the waves",
		"plays": [&"teams", &"flags", &"zones", &"tags"]},
	{"name": "Neon Ward", "path": "res://world/neon.tscn", "about": "A city block at night, in the dry or in the rain",
		"plays": [&"core", &"bedlam"], "weathers": ["Clear", "Rain"]},
	{"name": "Thornwick Open", "path": "res://world/thornwick_open.tscn", "about": "The castle around one wide yard",
		"plays": OPEN},
	{"name": "Thornwick Defusal", "path": "res://world/thornwick_bomb.tscn", "about": "The castle and its village, with two bomb sites",
		"plays": [&"bomb"]},
	{"name": "Brutal Open", "path": "res://world/brutal_open.tscn", "about": "A wide concrete plaza under the towers",
		"plays": OPEN},
	{"name": "Brutal Defusal", "path": "res://world/brutal_bomb.tscn", "about": "An open plaza, a pump hall and a drum between them",
		"plays": [&"bomb"]},
	{"name": "Neon Ward Open", "path": "res://world/neon_open.tscn", "about": "A wide crossing at night, in the dry or in the rain",
		"plays": OPEN, "weathers": ["Clear", "Rain"]},
	{"name": "Neon Ward Defusal", "path": "res://world/neon_bomb.tscn", "about": "Streets and alleys at night, with two bomb sites",
		"plays": [&"bomb"], "weathers": ["Clear", "Rain"]},
]
const CARD: String = "res://ui/maps/%s.webp"


static func path_of(index: int) -> String:
	return ALL[index].path


## The name of the scene, which its light, its mood and its picture share.
static func scene_of(index: int) -> String:
	return path_of(index).get_file().get_basename()


## The name, and the weather where there is a choice.
static func title_of(index: int, weather: int) -> String:
	var choice := weathers_of(index)
	return "%s, %s" % [ALL[index].name, choice[fitting_weather(index, weather)]] if choice else ALL[index].name


## Names of the weathers a map can have, or none.
static func weathers_of(index: int) -> Array:
	return ALL[index].get("weathers", [])


## This weather if the map has it, or else the first. 0 on maps without a choice.
static func fitting_weather(index: int, weather: int) -> int:
	return weather if weather > 0 and weather < weathers_of(index).size() else 0


## The weather after this one, or before it.
static func weather_after(index: int, weather: int, way: int = 1) -> int:
	return posmod(weather + way, maxi(1, weathers_of(index).size()))



static func plays(index: int, mode: StringName) -> bool:
	return mode in ALL[index].plays


## Every map that can be picked for a mode. Without one, all of them.
static func for_mode(mode: StringName = &"") -> Array[int]:
	var found: Array[int] = []
	for i: int in ALL.size():
		if mode.is_empty() or plays(i, mode):
			found.append(i)
	return found


## The map after this one that the mode can be played on.
static func after(index: int, mode: StringName) -> int:
	return fitting(posmod(index + 1, ALL.size()), mode)


## This map, or the next one that the mode can be played on.
static func fitting(index: int, mode: StringName) -> int:
	for i: int in ALL.size():
		var one := posmod(index + i, ALL.size())
		if plays(one, mode):
			return one
	return index
