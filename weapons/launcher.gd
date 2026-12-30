class_name Launcher
extends RefCounted
## Lobs bouncing grenades. Keeps no state of its own; see WeaponData.

var tuning: LauncherTuning


func _init(launcher_tuning: LauncherTuning) -> void:
	tuning = launcher_tuning


## Runs every tick, even while the launcher is put away.
func cool_down(data: WeaponData) -> void:
	data.launcher_cooldown_ticks = maxi(0, data.launcher_cooldown_ticks - 1)


## Runs every tick while the launcher is held and ready.
func tick(holder: WeaponHolder, command: InputCommand) -> void:
	var data := holder.data
	if data.reload_ticks > 0:
		data.reload_ticks -= 1
		if data.reload_ticks == 0:
			data.grenades = tuning.magazine_size
			holder.reload_finished.emit()
		return
	var wants_reload := (holder.was_pressed(InputCommand.Action.RELOAD)
			and data.grenades < tuning.magazine_size)
	if data.grenades == 0 or wants_reload:
		data.reload_ticks = maxi(1, Ticks.from_seconds(tuning.reload_time))
		holder.reload_started.emit()
	elif command.is_held(InputCommand.Action.FIRE) and data.launcher_cooldown_ticks == 0:
		_fire(holder, command)


func _fire(holder: WeaponHolder, command: InputCommand) -> void:
	var grenade := ProjectileData.new()
	grenade.kind = ProjectileData.Kind.GRENADE
	grenade.velocity = holder.aim_direction(command) * tuning.speed
	grenade.ticks_left = maxi(1, Ticks.from_seconds(tuning.fuse_time))
	holder.data.grenades -= 1
	holder.data.launcher_cooldown_ticks = maxi(1, Ticks.from_seconds(tuning.time_between_shots))
	holder.launch(grenade)
