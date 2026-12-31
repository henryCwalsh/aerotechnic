class_name Grimoire
extends RefCounted
## A spell book. Casts a bolt of fire that hits at once and leaves whoever it
## hurt burning, see HealthComponent.ignite(). It never runs out, but needs a
## moment after each bolt. Keeps no state of its own; see WeaponData.

var tuning: GrimoireTuning


func _init(grimoire_tuning: GrimoireTuning) -> void:
	tuning = grimoire_tuning


## Runs every tick while the book is held and ready.
func tick(holder: WeaponHolder, command: InputCommand) -> void:
	if command.is_held(InputCommand.Action.FIRE) and holder.cooling(WeaponHolder.Kit.GRIMOIRE) == 0:
		_cast(holder, command)


func _cast(holder: WeaponHolder, command: InputCommand) -> void:
	holder.start_cooling(WeaponHolder.Kit.GRIMOIRE, tuning.cooldown)
	var shot := Hitscan.fire(holder.body, holder.motor.eye_position(), holder.aim_direction(command), tuning.max_range,
			func(_distance: float) -> float: return tuning.damage, 0, tuning.block_cost, 1.0, Hitscan.Kind.FIRE)
	if shot.damage > 0.0 and not shot.killed:
		HealthComponent.of(shot.victim).ignite(HealthComponent.of(holder.body), tuning.burn_damage, tuning.burn_time)
	holder.bolt_cast.emit(shot)
