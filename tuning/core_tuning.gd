class_name CoreTuning
extends Resource
## Core Run: how the core flies, who gets it, and what a goal is worth.

@export_group("Throw")
## Fast and straight at first, then it drops. So passes go where you look, but
## nobody scores from the other side of the map.
@export var throw_speed: float = 40.0
## Seconds it flies straight where you aimed.
@export var straight_time: float = 0.28
@export var gravity: float = 34.0
## Share of its speed the core loses per second after the straight part.
@export var drag: float = 1.6
## After catching the core you cannot throw it away for this long, so a click
## from the fight before does not waste it.
@export var throw_lock_time: float = 0.2
## Until your weapon is back in your hands after the core is gone.
@export var rearm_time: float = 0.35

@export_group("On the ground")
@export var radius: float = 0.28
## Share of speed kept when it bounces.
@export_range(0.0, 1.0) var bounciness: float = 0.45
## The same off walls and ceilings.
@export_range(0.0, 1.0) var wall_bounciness: float = 0.6
## Share of speed along the floor kept by each bounce.
@export_range(0.0, 1.0) var grip: float = 0.75
## Share of its speed a rolling core loses per second.
@export var rolling_drag: float = 2.5

@export_group("Catching")
## From the body to the core.
@export var reach: float = 1.25
## Whoever threw it has to wait this long, whoever lost it a little longer.
@export var thrower_wait: float = 0.35
@export var loser_wait: float = 1.0

@export_group("Passing")
## A throw counts as a pass for this many seconds. How far away teammates still
## catch it is in the settings, like the rest of the passing help.
@export var pass_time: float = 2.5
## No lock-on further away than this.
@export var lock_range: float = 40.0
## Degrees per second a pass turns towards its target at 100% curve.
@export var most_curve: float = 45.0

@export_group("Flying by itself")
## A core nobody holds flies off after lying still, or rolling slower than
## idle_speed, for this many seconds.
@export var idle_time: float = 2.5
@export var idle_speed: float = 3.0
## Also one that never comes to rest, this much later.
@export var restless_time: float = 4.0
## It changes its speed all the time between these. Running is 8.
@export var fly_slowest: float = 11.0
@export var fly_fastest: float = 19.0
## How fast it can change its velocity, in m/s².
@export var fly_turn: float = 42.0

@export_group("Knocked loose")
## This much damage, in ticks of health, within this many seconds makes the
## carrier drop the core. The health bar has 5.
@export var drop_damage: float = 2.0
@export var drop_window: float = 2.0
## How fast it pops up out of the hands.
@export var drop_pop: float = 4.0

@export_group("Goals")
@export var throw_points: int = 1
@export var carry_points: int = 2
## Seconds to celebrate before everyone is back at their spawns.
@export var goal_time: float = 2.5
## Seconds everybody waits at a kickoff while the core comes down.
@export var kickoff_time: float = 3.0
@export var kickoff_height: float = 14.0
## A core nobody touches for this long goes back to the middle, if it does not
## fly by itself.
@export var lost_time: float = 30.0
