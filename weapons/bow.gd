class_name Bow
extends RefCounted
## Hold fire to draw, let go to shoot. Block lowers the bow without shooting.
## Keeps no state of its own; see WeaponData.

var tuning: BowTuning


func _init(bow_tuning: BowTuning) -> void:
	tuning = bow_tuning


## Runs every tick, even while the bow is put away.
func cool_down(data: WeaponData) -> void:
	data.nock_ticks = maxi(0, data.nock_ticks - 1)


## Runs every tick while the bow is held and ready.
func tick(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	var holding := command.is_held(InputCommand.Action.FIRE)
	if not holding:
		data.draw_cancelled = false
	elif command.is_held(InputCommand.Action.BLOCK):
		data.draw_cancelled = true
		data.draw_ticks = 0
	if data.nock_ticks > 0 or data.draw_cancelled:
		return
	if holding:
		data.draw_ticks = mini(data.draw_ticks + 1, _full_ticks())
		if data.draw_ticks == 1:
			holder.bow_drawn.emit()
	elif data.draw_ticks > 0:
		var power := draw_share(data)
		data.draw_ticks = 0
		if power >= tuning.minimum_draw:
			_shoot(holder, command, power)


## 0 = relaxed, 1 = full power.
func draw_share(data: WeaponData) -> float:
	return float(data.draw_ticks) / _full_ticks()


func put_away(data: WeaponData) -> void:
	data.draw_ticks = 0
	data.draw_cancelled = false


func _shoot(holder: WeaponHolder, command: InputCommand, power: float) -> void:
	var arrow := ProjectileData.new()
	arrow.kind = ProjectileData.Kind.ARROW
	arrow.damage = lerpf(tuning.damage_weak, tuning.damage_full, power)
	arrow.velocity = holder.aim_direction(command) * lerpf(tuning.speed_weak, tuning.speed_full, power)
	arrow.ticks_left = Ticks.from_seconds(tuning.life_time)
	holder.data.nock_ticks = Ticks.from_seconds(tuning.nock_time)
	holder.launch(arrow)


func _full_ticks() -> int:
	return maxi(1, Ticks.from_seconds(tuning.draw_time))
