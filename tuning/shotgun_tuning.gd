class_name ShotgunTuning
extends RifleTuning
## Shotgun values. Edit shotgun.tres in the inspector, not this file.
## Damage values are per pellet, in ticks of health. The pellets that hit someone
## are added up and rounded to half ticks together. The spread group is not used: the pattern below
## is the same size however you move. Reload time is for each shell, and the
## shotgun does not aim down a sight.

@export_group("Pellets")
## One in the middle, a third in an inner ring and the rest around the edge.
@export var pellets: int = 14
## Half-angle of the whole pattern in degrees.
@export var pellet_spread: float = 5.5
## How far pellets stray from their place in the pattern. 0 is the same every time.
@export_range(0.0, 1.0) var pellet_scatter: float = 0.35

## Stamina a sword block pays per pellet, as a share of a rifle bullet. At 0.2
## a full blast costs about three bullets.
@export_range(0.0, 1.0) var pellet_block_cost: float = 0.2

## The block button: one shell, a tighter blast that reaches further and pushes
## both the shooter and the enemies it hits. Close up its pellets hurt as much as
## the usual ones, and far away as little.
@export_group("Flint-Knock")
## Seconds until the next one. Neither reloading nor changing weapons helps.
@export var flint_cooldown: float = 5.0
## Half-angle of the whole pattern in degrees.
@export var flint_spread: float = 2.5
## Full damage up to here, then it falls off.
@export var flint_falloff_start: float = 18.0
@export var flint_falloff_end: float = 45.0
## Nobody loses more ticks of health than this to one, hits to the head included.
## 4 is 80 of 100.
@export var flint_most_damage: float = 4.0
## Upward kick of the aim, in degrees.
@export var flint_recoil_up: float = 14.0
## A click this long before it is ready still fires it.
@export var flint_buffer_time: float = 0.1

@export_group("Flint-Knock push on yourself")
## Speed added away from where you aim, in m/s.
@export var push_speed: float = 7.0
## Upward speed when used on the ground, so your feet do not stop you.
@export var push_ground_lift: float = 3.5
## Upward speed when aimed straight down, less at an angle. 14.6 clears a 4.5 m
## wall from the ground. Works once until you touch the ground again; more
## of them in the same jump only add push_speed.
@export var push_down_lift: float = 14.6

@export_group("Flint-Knock push on enemies")
## Speed added away from the shooter up to knock_near metres, in m/s. From there
## it drops to knock_speed_far at flint_falloff_end.
@export var knock_speed: float = 10.0
@export var knock_near: float = 4.0
@export var knock_speed_far: float = 2.0
## Upward speed they leave the ground with, so their feet do not stop them.
@export var knock_lift: float = 3.5


## Everything one blast can do up close, for the loadout screen.
var full_blast: float:
	get: return HealthComponent.in_steps(damage * pellets)


func _init() -> void:
	damage = 5.0 / 14.0  # 5 ticks if all 14 hit, which kills.
	falloff_start = 12.0
	falloff_end = 32.0
	damage_at_falloff_end = 1.0 / 14.0  # 1 tick if all 14 hit.
	max_range = 60.0
	headshot_multiplier = 1.25  # Up close 12 pellets to the head are enough.
	shots_per_second = 1.25
	magazine_size = 6
	reload_time = 0.35  # For each shell. They go in one at a time.
	recoil_up = 10.0
	recoil_side = 1.6
	recoil_max_up = 18.0
	recoil_recovery_delay = 0.12
	recoil_recovery_speed = 16.0
	recoil_recovery_rate = 0.0  # Settles at an even speed.
	fire_buffer_time = 0.0
	can_aim = false
