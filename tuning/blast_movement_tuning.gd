class_name BlastMovementTuning
extends Resource
## Satchels, the hop after a satchel launch or wall kick, and wall kick. Edit blast_movement.tres in the inspector.
## Speeds are m/s, times are seconds, distances are meters.

enum SpeedFeel { SOFT, CHAIN, BURST }

@export_group("Satchel throw")
@export var throw_speed: float = 25.0
## The satchel's own gravity. Lower throws flatter and further.
@export var satchel_gravity: float = 20.3
## Was 2, and later unlimited while testing.
@export var satchel_charges: int = 3
## Seconds to get one charge back. Charges refill one at a time. 0 is unlimited.
## Short while testing. Was 7.0, and later 0.
@export var satchel_recharge: float = 2.0
## Pressing sooner than this after the throw sets it off once this has passed.
@export var satchel_arm_time: float = 0.1

@export_group("Satchel blast")
@export var blast_radius: float = 5.0
## Damage to others, in ticks of health, is full this close, then falls off towards
## the edge. At 0 the blast only pushes, without hit marker or blood. Was 2.5 and 1.
@export var blast_full_damage_radius: float = 1.5
@export var blast_damage: float = 0.0
@export var blast_damage_at_edge: float = 0.0
## Everyone caught is thrown the same way: this fast up and this fast away,
## wherever in the blast they were. It never hurts the thrower.
@export var launch_up: float = 11.6
@export var launch_away: float = 6.3
## Share of upward speed you already had that is added to the launch.
@export_range(0.0, 1.0) var launch_rise_carry: float = 0.5

@export_group("Hop")
## Landings that can hop after launching yourself or kicking off a wall. Jump
## must be held as you land. A new launch or kick starts it over. Was 3.
@export var hop_count: int = 1
## Each hop multiplies your speed, as far as the speed feel below allows.
@export var hop_speed_multiplier: float = 1.2

@export_group("Speed")
## How repeated boosts from hops and wall kicks add up.
## Soft: boosts shrink as you near the cap, so it eases in and never slams.
## Chain: each boost is worth half the one before, until you land properly.
## Burst: full boosts and a higher cap, but extra speed fades in the air.
@export var speed_feel: SpeedFeel = SpeedFeel.SOFT
## Up to here every boost counts in full.
@export var comfortable_speed: float = 14.0
## Launches, hops, kicks and Flint-Knocks never take you past this, but never
## slow you down either.
@export var blast_speed_cap: float = 20.0
@export var burst_speed_cap: float = 25.0
## Speed lost per second in the air above comfortable_speed. Burst only.
@export var burst_fade: float = 6.0

@export_group("Wall kick")
## Kicks until you touch the ground again.
@export var kick_count: int = 2
## You must be moving at least this fast. Running is 8, so a plain jump into a
## wall does nothing, but a slide jump, dash, hop or satchel launch kicks.
@export var kick_min_travel_speed: float = 9.0
## And this much of that speed must be going into the wall.
@export var kick_min_impact: float = 2.5
## Your whole speed is multiplied by this, as far as the speed feel allows.
@export var kick_speed_multiplier: float = 1.1
## Speed away from the wall is at least this much. That is what makes it a kick and not a bounce.
@export var kick_min_speed: float = 10.0
## Upward speed after a kick, unless you were already rising faster.
@export var kick_up: float = 6.5
@export var kick_cooldown: float = 0.15


func speed_cap() -> float:
	return burst_speed_cap if speed_feel == SpeedFeel.BURST else blast_speed_cap


## Speed after a boost. chain is how many boosts came before it since landing.
func boosted(speed: float, multiplier: float, chain: int) -> float:
	var gain := speed * (multiplier - 1.0)
	if speed_feel == SpeedFeel.SOFT:
		gain *= 1.0 - clampf(inverse_lerp(comfortable_speed, blast_speed_cap, speed), 0.0, 1.0)
	elif speed_feel == SpeedFeel.CHAIN:
		gain *= pow(0.5, chain)
	return maxf(speed, minf(speed + gain, speed_cap()))
