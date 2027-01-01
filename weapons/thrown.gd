class_name Thrown
extends RefCounted
## Shurikens and bolas: fire throws one, and after a moment there is another.
## Projectiles flies them. Keeps no state of its own; see WeaponData.

var tuning: ThrownTuning
var _kind: ProjectileData.Kind
var _kit: WeaponHolder.Kit


func _init(kind: ProjectileData.Kind, kit: WeaponHolder.Kit, thrown_tuning: ThrownTuning) -> void:
	_kind = kind
	_kit = kit
	tuning = thrown_tuning


## Runs every tick while it is held and ready.
func tick(holder: WeaponHolder, command: InputCommand) -> void:
	if not command.is_held(InputCommand.Action.FIRE) or holder.cooling(_kit) > 0:
		return
	var projectile := ProjectileData.new()
	projectile.kind = _kind
	projectile.damage = tuning.damage
	projectile.velocity = holder.aim_direction(command) * tuning.speed
	projectile.ticks_left = maxi(1, Ticks.from_seconds(tuning.life_time))
	holder.start_cooling(_kit, tuning.cooldown)
	holder.launch(projectile)
