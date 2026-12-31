class_name HealthComponent
extends Node
## Health for anything that can be shot. Must be a direct child named "Health"
## of the physics body, so attacks can find it.

signal damaged(amount: float)
signal died

var maximum: float = 100.0
var current: float = 100.0
## Set for players, whose sword can block bullets. Null for dummies.
var guard: WeaponHolder
## False when another computer decides what hurts, as in a joined game.
var authority: bool = true
## Players of the same team cannot hurt each other. 0 is no team.
var team: int = 0

## Whose attack is being worked out right now. Null when playing alone.
static var acting: HealthComponent
## After a match nobody gets hurt any more.
static var peace: bool = false


## The health of a body that was hit, or null for walls.
static func of(body: Object) -> HealthComponent:
	return (body as Node).get_node_or_null(^"Health") as HealthComponent if body is Node else null


func is_alive() -> bool:
	return current > 0.0


## True if whoever attacks now is on this side or carries the core, or the match
## is over.
func is_spared() -> bool:
	return acting != null and (peace or (acting != self and (is_friend_of(acting) or acting._has_core())))


func _has_core() -> bool:
	return guard != null and guard.has_core()


func is_friend_of(other: HealthComponent) -> bool:
	return other != null and team > 0 and team == other.team


func reset(new_maximum: float) -> void:
	maximum = new_maximum
	current = new_maximum


## True if a sword block stops something that came from this point.
## cost_share is how much of a bullet it counts as.
func blocks(from: Vector3, cost_share: float = 1.0) -> bool:
	if guard == null or is_spared():
		return false
	# In a joined game this is only a good guess. The host spends the stamina.
	return guard.try_block_bullet(from, cost_share) if authority else guard.is_covered(from)


## Takes over the health the host reports.
func follow(value: float) -> void:
	var lost := current - value
	current = value
	if lost > 0.0:
		damaged.emit(lost)


## Returns the damage actually dealt.
func apply_damage(amount: float) -> float:
	if not authority or not is_alive() or amount <= 0.0 or is_spared():
		return 0.0
	var dealt := minf(amount, current)
	current -= dealt
	damaged.emit(dealt)
	if not is_alive():
		died.emit()
	return dealt
