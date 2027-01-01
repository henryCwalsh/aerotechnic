class_name ModeRules
extends RefCounted
## The rules of one game mode, for MatchRules. The host decides everything. The
## others get pack() whenever it changed and only show it. Each of the modes has a
## script of its own in this folder.

## The match this belongs to. Does not keep it alive.
var rules: MatchRules:
	get:
		return _match.get_ref()

var _match: WeakRef


static func of(mode: MatchRules.Mode) -> ModeRules:
	match mode:
		MatchRules.Mode.ZONES: return ZonesRules.new()
		MatchRules.Mode.TAGS: return TagsRules.new()
		MatchRules.Mode.CROWN: return CrownRules.new()
		MatchRules.Mode.ARSENAL: return ArsenalRules.new()
		MatchRules.Mode.OUTBREAK: return OutbreakRules.new()
	return null


func start(of_match: MatchRules) -> void:
	_match = weakref(of_match)
	_begin()


func _begin() -> void:
	pass


## What it takes to win.
func goal() -> int:
	return 1


## The line under the clock when a match starts.
func aim() -> String:
	return "%d to win" % goal()


func match_time() -> float:
	return rules.tuning.match_time


func pack() -> Array:
	return []


func follow(_sent: Array) -> void:
	pass


# --- Host ---

func host_tick(_players: Dictionary[int, Player]) -> void:
	pass


## The killer is in the match, and not the victim.
func on_kill(_killer: int, _victim: int, _killed_with: String) -> void:
	pass


## Died, fell or left. Before they are anywhere else.
func on_gone(_id: int, _at: Vector3) -> void:
	pass


## The clock ran out. True if this settled who wins.
func on_time_up() -> bool:
	return false


static func is_near(at: Vector3, place: Vector3, reach: float, high: float = 2.0) -> bool:
	var away := at - place
	return Vector2(away.x, away.z).length() <= reach and away.y > -1.0 and away.y < high
