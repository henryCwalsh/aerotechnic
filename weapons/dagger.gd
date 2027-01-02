class_name Dagger
extends RefCounted
## The melee key: a quick stab with a dagger, whatever weapon is in hand. Only
## the katana has its own stab, and where the match gave out the katana there is
## no dagger beside the pen either. Keeps no state of its own; see WeaponData.

## Finer than the usual half tick, so the damage in DaggerTuning is exact.
const STEP: float = 0.25

var tuning: DaggerTuning


func _init(dagger_tuning: DaggerTuning) -> void:
	tuning = dagger_tuning


## Runs every tick, also while something else keeps the hands busy.
func listen(holder: WeaponHolder) -> void:
	var data := holder.data
	data.dagger_buffer_ticks = maxi(0, data.dagger_buffer_ticks - 1)
	if holder.was_pressed(InputCommand.Action.STAB) and WeaponHolder.Kit.SWORD not in [data.kit, data.issued_kit]:
		data.dagger_buffer_ticks = Ticks.from_seconds(tuning.buffer_time) + 1


## Runs every tick while the hands are free for it. True while the dagger is
## out, so the weapon has to wait.
func tick(holder: WeaponHolder, command: InputCommand) -> bool:
	var data := holder.data
	if data.dagger_tick > 0:
		data.dagger_tick += 1
		if data.dagger_tick > Ticks.from_seconds(tuning.stab_time):
			put_away(data)
	if (data.dagger_tick == 0 and data.dagger_buffer_ticks > 0
			and holder.motor.data.state != MovementMotor.StateId.MANTLE):
		data.dagger_buffer_ticks = 0
		data.dagger_tick = 1
		holder.lower_weapon()
		holder.dagger_drawn.emit()
	var windup := Ticks.from_seconds(tuning.windup_time)
	if data.dagger_tick > windup and data.dagger_tick <= windup + maxi(1, Ticks.from_seconds(tuning.active_time)):
		_strike(holder, command)
	return data.dagger_tick > 0


func put_away(data: WeaponData) -> void:
	data.dagger_tick = 0
	data.dagger_hits.clear()


func _strike(holder: WeaponHolder, command: InputCommand) -> void:
	var area := Vector3(tuning.hit_width, tuning.hit_height, tuning.reach)
	for target: Node3D in holder.sword.targets_ahead(holder, command.yaw, command.pitch, area):
		var id := target.get_instance_id()
		if holder.data.dagger_hits.has(id):
			continue
		holder.data.dagger_hits.append(id)
		var health := HealthComponent.of(target)
		var hit := MeleeHit.new()
		hit.stab = true
		hit.dagger = true
		hit.position = target.global_position + Vector3.UP * 0.8
		HealthComponent.cause = &"dagger"
		hit.damage = health.apply_damage(tuning.damage, false, STEP)
		HealthComponent.cause = &""
		hit.killed = not health.is_alive()
		if health.authority:
			holder.melee_hit.emit(hit)
