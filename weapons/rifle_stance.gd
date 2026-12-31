class_name RifleStance
## Aiming down the sight and leaning around corners. The rifle and the
## sniper rifle aim, and the shotguns once their push shot is used. Only the rifle
## leans.
## Keeps no state of its own; see WeaponData.aim and MoveData.lean.

const HEAD_CLEARANCE: float = 0.15


## Runs every tick, before any shot, so bullets start where the eyes are now.
static func update(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	var move := holder.motor.data
	move.look_yaw = command.yaw
	var with_rifle := holder.holds_rifle()
	var with_shotgun := holder.holds_shotgun()
	Shotgun.read_click(holder, command, with_shotgun and data.swap_ticks == 0 and data.carry_ticks == 0 and not holder.is_smoking())
	var can_aim := with_rifle or data.kit == WeaponHolder.Kit.SNIPER or (with_shotgun and Shotgun.can_aim(data))
	var ready := can_aim and data.swap_ticks == 0 and data.carry_ticks == 0
	var busy := move.state in [MovementMotor.StateId.MANTLE, MovementMotor.StateId.DASH]
	var aims := ready and not busy and not holder.is_smoking() and data.reload_ticks == 0 and command.is_held(InputCommand.Action.BLOCK)
	data.aim = move_toward(data.aim, 1.0 if aims else 0.0, _step(holder.gun().tuning.aim_time))

	var side := 0.0
	if ready and with_rifle and move.state == MovementMotor.StateId.GROUND:
		side += 1.0 if command.is_held(InputCommand.Action.LEAN_RIGHT) else 0.0
		side -= 1.0 if command.is_held(InputCommand.Action.LEAN_LEFT) else 0.0
	move.lean = move_toward(move.lean, side, _step(holder.motor.tuning.lean_time))
	if move.lean != 0.0:
		_stay_out_of_walls(holder.motor)
	holder.motor.hit_lean = holder.motor.lean_offset()
	holder.motor.hit_yaw = holder.motor.data.look_yaw


static func speed_multiplier(holder: WeaponHolder) -> float:
	return minf(lerpf(1.0, holder.gun().tuning.aim_speed_multiplier, holder.data.aim),
			lerpf(1.0, holder.motor.tuning.lean_speed_multiplier, absf(holder.motor.data.lean)))


static func _step(seconds: float) -> float:
	return 1.0 / maxi(1, Ticks.from_seconds(seconds)) + 0.00001  # Rounding must not cost a tick.


static func _stay_out_of_walls(motor: MovementMotor) -> void:
	var room := motor.free_share(motor.upright_eye_position(), motor.lean_offset(), HEAD_CLEARANCE)
	if room < 1.0:
		# Leaning starts and stops gently, so look for the lean that goes this far.
		var most := MovementMotor.eased_lean(motor.data.lean) * room
		motor.data.lean = MovementMotor.lean_for(most)
