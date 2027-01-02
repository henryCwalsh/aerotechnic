class_name SwordTuning
extends Resource
## Sword and block values. Edit sword.tres in the inspector, not this file.

## All damage is in ticks of health, of which everyone has 5.
@export_group("Light attack")
## Three swings kill.
@export var damage: float = 2.0
## Time from the start of one swing to the start of the next.
@export var swing_time: float = 0.5
## Delay before the blade can hit.
@export var windup_time: float = 0.1
## How long the blade can hit. Each target is hit once per swing.
@export var active_time: float = 0.1
## Size of the hit area in front of your eyes, in meters. Bigger is more forgiving.
@export var reach: float = 2.8
@export var hit_width: float = 1.8
@export var hit_height: float = 1.6

@export_group("Dash cut")
## Dashing through someone cuts them, once per dash. Blocks do not stop it.
@export var dash_damage: float = 1.5
## Width of the path that cuts. 0.8 is just your own body.
@export var dash_cut_width: float = 0.8

@export_group("Stab")
## E with an enemy this close in front of you stabs. Further away it is the grapple.
@export var stab_start_reach: float = 2.6
@export var stab_damage: float = 2.5
## From behind it kills. More than anyone's health, whatever is left of it.
@export var backstab_damage: float = 100.0
## How wide "behind" is, centered on their back. 120 is
## the back third.
@export_range(0.0, 360.0) var backstab_arc_degrees: float = 120.0
@export var stab_time: float = 0.8
@export var stab_windup_time: float = 0.17
@export var stab_active_time: float = 0.1
## The hit area is long and narrow, and goes through everyone in it.
@export var stab_reach: float = 3.0
@export var stab_width: float = 0.9
@export var stab_height: float = 1.4
## You step in at this speed until the enemy is stab_step_until away.
@export var stab_step_speed: float = 8.0
@export var stab_step_until: float = 1.5
## Pressed during a slash, it waits this long for it.
@export var stab_buffer_time: float = 0.25

@export_group("Block")
## Total angle covered in front of you. 120 leaves your sides and back open.
@export_range(0.0, 360.0) var block_arc_degrees: float = 120.0
@export var stamina_per_second: float = 10.0
## Every bullet, arrow or grenade stopped. At 10 a second for holding the block,
## 10 takes a whole second off how long it lasts. Was 5.
@export var stamina_per_bullet: float = 10.0
## Blocked bullets fly back at the shooter, off by up to this many degrees, so
## shooting at a block is most dangerous up close.
@export var bullet_return_spread: float = 2.0
## Blocked arrows and grenades fly back the way they came at this share of their
## speed. At 1 they retrace their path exactly.
@export var deflect_speed_multiplier: float = 1.0
## Slow ones, like a rolling grenade, are sent back at least this fast.
@export var deflect_minimum_speed: float = 10.0
## Stamina needed to raise the block, so a broken block takes time to return.
@export var stamina_to_raise: float = 20.0
@export_range(0.0, 1.0) var block_speed_multiplier: float = 0.6
