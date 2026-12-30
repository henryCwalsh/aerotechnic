class_name StaminaComponent
extends Node
## Stamina that refills after a pause. `current` and `regen_delay_ticks` are its
## complete state.

var current: float = 100.0
var regen_delay_ticks: int = 0

var _tuning: PlayerTuning


func setup(player_tuning: PlayerTuning) -> void:
	_tuning = player_tuning
	reset()


func reset() -> void:
	current = _tuning.max_stamina
	regen_delay_ticks = 0


func maximum() -> float:
	return _tuning.max_stamina


func simulate() -> void:
	if regen_delay_ticks > 0:
		regen_delay_ticks -= 1
	else:
		current = minf(current + _tuning.stamina_regen_per_second * Ticks.DELTA, _tuning.max_stamina)


## Uses stamina and restarts the pause before it refills. True if any is left.
func spend(amount: float) -> bool:
	current = maxf(0.0, current - amount)
	regen_delay_ticks = Ticks.from_seconds(_tuning.stamina_regen_delay)
	return current > 0.0
