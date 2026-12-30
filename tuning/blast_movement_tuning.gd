class_name BlastMovementTuning
extends Resource
## Satchels, bunny hop and wall kick. Edit blast_movement.tres in the inspector.
## Speeds are m/s, times are seconds, distances are meters.

@export_group("Satchel throw")
@export var throw_speed: float = 25.0
## The satchel's own gravity. Lower throws flatter and further.
@export var satchel_gravity: float = 20.3
@export var satchel_charges: int = 2
## Seconds to get one charge back. Charges refill one at a time. 0 is unlimited.
@export var satchel_recharge: float = 7.0
## Pressing sooner than this after the throw sets it off once this has passed.
@export var satchel_arm_time: float = 0.1

@export_group("Satchel blast")
@export var blast_radius: float = 5.0
## Damage is full this close, then falls off towards the edge.
@export var blast_full_damage_radius: float = 1.5
@export var blast_damage: float = 55.0
@export var blast_damage_at_edge: float = 25.0
## Everyone caught is thrown the same way: this fast up and this fast away,
## wherever in the blast they were. It never hurts the thrower.
@export var launch_up: float = 13.0
@export var launch_away: float = 8.0
## Share of upward speed you already had that is added to the launch.
@export_range(0.0, 1.0) var launch_rise_carry: float = 0.5

@export_group("Bunny hop")
## Landings that can hop after launching yourself. Jump must be held as you
## land; landing without it ends the chain, and a new launch starts it over.
@export var hop_count: int = 3
## Each hop multiplies your speed.
@export var hop_speed_multiplier: float = 1.2
## Launches and hops never push you past this, but never slow you down either.
@export var blast_speed_cap: float = 35.0

@export_group("Wall kick")
## You must be moving at least this fast. Running is 8, so a plain jump into a
## wall does nothing, but a slide jump, dash, hop or satchel launch kicks.
@export var kick_min_travel_speed: float = 9.0
## And this much of that speed must be going into the wall.
@export var kick_min_impact: float = 2.5
## Speed away from the wall is your impact speed times this...
@export var kick_return: float = 1.15
## ...but at least this much. That is what makes it a kick and not a bounce.
@export var kick_min_speed: float = 10.0
## Upward speed after a kick, unless you were already rising faster.
@export var kick_up: float = 6.5
@export var kick_cooldown: float = 0.15
