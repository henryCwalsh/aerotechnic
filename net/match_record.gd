class_name MatchRecord
extends RefCounted
## The last seconds of a match as the host saw them, for the replay of a death.
## Kept on every computer, from what is sent anyway. See DeathReplay.

const KEEP_TIME: float = 9.0
## Holes in it are bridged up to this many ticks.
const MOST_GAP: int = 40

## Tick to what NetMatch._describe() says about every player, by peer id.
var states: Dictionary[int, Dictionary] = {}
## Tick to what happened in it, as [peer id, place in NetMatch.EVENTS, packed arguments].
var events: Dictionary[int, Array] = {}


func clear() -> void:
	states.clear()
	events.clear()


func keep_state(tick: int, everyone: Dictionary) -> void:
	states[tick] = everyone
	var oldest := tick - Ticks.from_seconds(KEEP_TIME)
	for store: Dictionary in [states, events]:
		# One is added at a time, and dictionaries stay in order.
		while not store.is_empty() and store.keys()[0] < oldest:
			store.erase(store.keys()[0])


func keep_event(tick: int, event: Array) -> void:
	(events.get_or_add(tick, []) as Array).append(event)


## What one player did around this moment as [before, after, share], or nothing.
func state_of(id: int, at: float) -> Array:
	var early := floori(at)
	var a: Variant = _nearest(id, early, -1)
	var b: Variant = _nearest(id, early + 1, 1)
	if a == null:
		return []
	if b == null:
		return [a[1], a[1], 0.0]
	return [a[1], b[1], clampf((at - a[0]) / float(b[0] - a[0]), 0.0, 1.0)]


func _nearest(id: int, from: int, way: int) -> Variant:
	for i: int in MOST_GAP:
		var everyone: Dictionary = states.get(from + i * way, {})
		if everyone.has(id):
			return [from + i * way, everyone[id]]
	return null
