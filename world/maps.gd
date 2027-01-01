class_name Maps
## The maps a match can be on. The number in this list is sent to the others.

const ALL: Array[Dictionary] = [
	{"name": "Arena", "path": "res://world/arena.tscn", "about": "The house, the alley and the long lane"},
	{"name": "Twin Keeps", "path": "res://world/twin_keeps.tscn", "about": "Two forts with a bridge between them. Made for flags"},
	{"name": "Spire", "path": "res://world/spire.tscn", "about": "One tall tower and a lot of sky. Made for the hill"},
	{"name": "Foundry", "path": "res://world/foundry.tscn", "about": "Small, two floors, close fights. Made for teams"},
	{"name": "Slipstream", "path": "res://world/slipstream.tscn", "about": "Long ramps to surf and wide floors to bunny hop"},
	{"name": "Skyring", "path": "res://world/skyring.tscn", "about": "Two rings in the sky. Made for the core", "hoops": true},
	{"name": "Thornwick", "path": "res://world/thornwick.tscn", "about": "A castle school with a pitch in its yard. Made for the core", "hoops": true},
	{"name": "Brutal", "path": "res://world/brutal.tscn", "about": "Concrete towers, slopes and a bridge. Made for the core", "hoops": true},
	{"name": "Neon Ward", "path": "res://world/neon.tscn", "about": "A city block at night, in the dry or in the rain. Made for the core", "hoops": true, "weathers": ["Clear", "Rain"]},
]


static func path_of(index: int) -> String:
	return ALL[index].path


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


## The map after this one, or before it. Some modes need a map with hoops.
static func after(index: int, needs_hoops: bool = false, way: int = 1) -> int:
	return fitting(posmod(index + way, ALL.size()), needs_hoops, way)


## This map, or the next one that has what the mode needs.
static func fitting(index: int, needs_hoops: bool, way: int = 1) -> int:
	while needs_hoops and not ALL[index].has("hoops"):
		index = posmod(index + way, ALL.size())
	return index
