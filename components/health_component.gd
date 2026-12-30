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


## The health of a body that was hit, or null for walls.
static func of(body: Object) -> HealthComponent:
	return (body as Node).get_node_or_null(^"Health") as HealthComponent if body is Node else null


func is_alive() -> bool:
	return current > 0.0


func reset(new_maximum: float) -> void:
	maximum = new_maximum
	current = new_maximum


## Returns the damage actually dealt.
func apply_damage(amount: float) -> float:
	if not is_alive() or amount <= 0.0:
		return 0.0
	var dealt := minf(amount, current)
	current -= dealt
	damaged.emit(dealt)
	if not is_alive():
		died.emit()
	return dealt
