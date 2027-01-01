class_name ArsenalRules
extends ModeRules
## Everyone has the same weapon to start with, and gets the next one every few
## kills. Whoever kills with the last one wins.

const LADDER: Array[int] = [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.SNIPER, WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN]
const NAMES: Array[String] = ["Rifle", "Shotgun", "Sniper", "Katana", "Pen"]


## One with the last weapon is enough.
func goal() -> int:
	return rules.tuning.arsenal_kills * (LADDER.size() - 1) + 1


func aim() -> String:
	return "A new weapon every %d kills, the pen wins" % rules.tuning.arsenal_kills


## Number in LADDER.
func step_of(score: int) -> int:
	return clampi(score / rules.tuning.arsenal_kills, 0, LADDER.size() - 1)


func host_tick(players: Dictionary[int, Player]) -> void:
	for id: int in players:
		if Net.roster.has(id):
			players[id].weapons.force_kit(LADDER[step_of(Net.roster[id].score)])


func on_kill(killer: int, _victim: int, killed_with: String) -> void:
	# Satchels help on the way, but the last one is for the pen.
	if step_of(Net.roster[killer].score) == LADDER.size() - 1 and killed_with != "pen":
		return
	rules.add_score(killer, 1)
