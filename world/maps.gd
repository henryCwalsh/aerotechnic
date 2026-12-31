class_name Maps
## The maps a match can be on. The number in this list is sent to the others.

const ALL: Array[Dictionary] = [
	{"name": "Arena", "path": "res://world/arena.tscn", "about": "The house, the alley and the long lane"},
	{"name": "Twin Keeps", "path": "res://world/twin_keeps.tscn", "about": "Two forts with a bridge between them. Made for flags"},
	{"name": "Spire", "path": "res://world/spire.tscn", "about": "One tall tower and a lot of sky. Made for the hill"},
	{"name": "Foundry", "path": "res://world/foundry.tscn", "about": "Small, two floors, close fights. Made for teams"},
	{"name": "Slipstream", "path": "res://world/slipstream.tscn", "about": "Long ramps to surf and wide floors to bunny hop"},
]


static func path_of(index: int) -> String:
	return ALL[index].path


## The map after this one.
static func after(index: int) -> int:
	return (index + 1) % ALL.size()
