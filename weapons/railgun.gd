class_name Railgun
extends Rifle
## Hold fire until it is charged, and it fires by itself. Letting go earlier
## costs nothing. The rest is the rifle's. See WeaponData.charge_ticks.


func _pull_trigger(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	data.fire_buffer_ticks = 0
	if not command.is_held(InputCommand.Action.FIRE):
		put_away(holder)
		return
	if data.fire_cooldown_ticks > 0:
		return
	data.charge_ticks += 1
	if data.charge_ticks == 1:
		holder.charge_started.emit()
	if data.charge_ticks >= _full_ticks():
		data.charge_ticks = 0
		_fire(holder, command)


## 0 = idle, 1 = about to fire.
func charge_share(data: WeaponData) -> float:
	return float(data.charge_ticks) / _full_ticks()


## Gives up a charge that has begun.
func put_away(holder: WeaponHolder) -> void:
	if holder.data.charge_ticks > 0:
		holder.data.charge_ticks = 0
		holder.charge_cancelled.emit()


func _full_ticks() -> int:
	return maxi(1, Ticks.from_seconds((tuning as RailgunTuning).charge_time))
