class_name Pen
extends RefCounted
## The third weapon: you run faster with it. Fire takes a hit and block twirls
## it, both only for show. It does no harm. Keeps no state of its own; see WeaponData.

var tuning: PenTuning
## It looks like the butterfly knife, whose trick takes longer.
var butterfly: bool = false


func _init(pen_tuning: PenTuning) -> void:
	tuning = pen_tuning


## Runs every tick while the pen is held and ready.
func tick(holder: WeaponHolder) -> void:
	var data := holder.data
	if data.pen_tick > 0:
		data.pen_tick += 1
		if data.pen_tick > tuning.hit_ticks():
			data.pen_tick = 0
		return
	if holder.was_pressed(InputCommand.Action.FIRE):
		data.pen_tick = 1
		data.flip_tick = 0
		return
	if data.flip_tick > 0:
		data.flip_tick += 1
		if data.flip_tick > tuning.flip_ticks(butterfly):
			data.flip_tick = 0
	elif holder.was_pressed(InputCommand.Action.BLOCK):
		data.flip_tick = 1


func put_away(data: WeaponData) -> void:
	data.pen_tick = 0
	data.flip_tick = 0
