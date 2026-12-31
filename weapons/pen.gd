class_name Pen
extends RefCounted
## The third weapon: fire takes a hit that gives health back, block twirls it.
## It does no harm. Keeps no state of its own; see WeaponData.

var tuning: PenTuning


func _init(pen_tuning: PenTuning) -> void:
	tuning = pen_tuning


## Runs every tick, even while the pen is put away.
func cool_down(data: WeaponData) -> void:
	data.pen_cooldown_ticks = maxi(0, data.pen_cooldown_ticks - 1)


## Runs every tick while the pen is held and ready.
func tick(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	if data.pen_tick > 0:
		data.pen_tick += 1
		if data.pen_tick == tuning.works_at():
			_heal(holder)
		elif data.pen_tick > tuning.hit_ticks():
			data.pen_tick = 0
		return
	if command.is_held(InputCommand.Action.FIRE) and data.pen_cooldown_ticks == 0:
		data.pen_tick = 1
		data.flip_tick = 0
		return
	if data.flip_tick > 0:
		data.flip_tick += 1
		if data.flip_tick > Ticks.from_seconds(tuning.flip_time):
			data.flip_tick = 0
	elif holder.was_pressed(InputCommand.Action.BLOCK):
		data.flip_tick = 1


func put_away(data: WeaponData) -> void:
	data.pen_tick = 0
	data.flip_tick = 0


func _heal(holder: WeaponHolder) -> void:
	holder.data.pen_cooldown_ticks = Ticks.from_seconds(tuning.cooldown)
	var health := HealthComponent.of(holder.body)
	# In a joined game the host says how much health there is.
	if health and health.authority and health.is_alive():
		health.current = maxf(health.current, minf(health.maximum, health.current + tuning.heal))
