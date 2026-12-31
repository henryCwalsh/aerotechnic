class_name SniperShotgun
extends Shotgun
## The shotgun with a scope. From the hip it is a shotgun like the other one.
## Through the scope it fires one exact bullet, like a sniper rifle.

## How far WeaponData.aim must be for that. The picture through the scope shows
## from here on too, see PlayerView.SCOPE_FROM.
const SCOPED_FROM: float = 0.567


static func is_scoped(data: WeaponData) -> bool:
	return data.kit == WeaponHolder.Kit.SNIPER_SHOTGUN and data.aim >= SCOPED_FROM


func _blast(holder: WeaponHolder, aim: Basis, random: RandomNumberGenerator) -> Array[ShotResult]:
	if not is_scoped(holder.data):
		return super(holder, aim, random)
	var values := tuning as SniperShotgunTuning
	# A hair more, so that rounding never leaves someone alive with nothing.
	var head := values.slug_head_damage / maxf(values.slug_damage, 0.01) + 0.000001
	return [Hitscan.fire(holder.body, holder.motor.eye_position(), aim * Vector3.FORWARD, values.slug_range,
			func(_distance: float) -> float: return values.slug_damage, 0, 1.0, head)]
