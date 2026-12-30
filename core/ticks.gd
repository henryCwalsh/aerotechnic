class_name Ticks
## Gameplay timers count whole ticks, so results never depend on frame rate.

const RATE: int = 60
const DELTA: float = 1.0 / RATE


static func from_seconds(seconds: float) -> int:
	return maxi(0, roundi(seconds * RATE))
