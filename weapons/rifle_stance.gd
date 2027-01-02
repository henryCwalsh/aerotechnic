class_name RifleStance
## Aiming down the sight. Most guns do, see RifleTuning.can_aim.
## Keeps no state of its own; see WeaponData.aim.


## Runs every tick, before any shot, so bullets start where the eyes are now.
static func update(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	var move := holder.motor.data
	move.look_yaw = command.yaw
	var can_aim := holder.holds_gun() and holder.gun().tuning.can_aim
	var ready := can_aim and data.swap_ticks == 0 and data.carry_ticks == 0 and data.dagger_tick == 0
	var busy := move.state in [MovementMotor.StateId.MANTLE, MovementMotor.StateId.DASH]
	var aims := ready and not busy and not holder.is_smoking() and data.reload_ticks == 0 and command.is_held(InputCommand.Action.BLOCK)
	data.aim = move_toward(data.aim, 1.0 if aims else 0.0, _step(holder.gun().tuning.aim_time))
	holder.motor.hit_yaw = move.look_yaw


static func speed_multiplier(holder: WeaponHolder) -> float:
	return lerpf(1.0, holder.gun().tuning.aim_speed_multiplier, holder.data.aim)


static func _step(seconds: float) -> float:
	return 1.0 / maxi(1, Ticks.from_seconds(seconds)) + 0.00001  # Rounding must not cost a tick.
