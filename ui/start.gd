extends Node
## The first scene of the game. It is empty, so the loading screen is there at
## once and covers the first map.


func _ready() -> void:
	Net.open_first_map.call_deferred()
