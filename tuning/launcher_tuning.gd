class_name LauncherTuning
extends Resource
## Grenade launcher values. Edit launcher.tres in the inspector, not this file.
## Speeds are m/s, times are seconds, distances are meters.

@export_group("Damage")
## Ticks of health, of which everyone has 5. Three grenades that touch
## an enemy kill.
@export var direct_damage: float = 2.0
## Blast at the center, for everyone who was not hit directly.
@export var blast_damage: float = 1.5
@export var blast_damage_at_edge: float = 0.5
@export var blast_radius: float = 2.5
## Share of the blast you take from your own grenades.
@export_range(0.0, 1.0) var self_damage_share: float = 0.5

@export_group("Fire and reload")
@export var time_between_shots: float = 0.7
@export var magazine_size: int = 4
@export var reload_time: float = 2.0

@export_group("Grenade")
@export var speed: float = 25.0
@export var gravity: float = 16.0
## Explodes by itself after this long.
@export var fuse_time: float = 1.6
@export var grenade_radius: float = 0.1
## Share of the speed into the surface that comes back out.
@export_range(0.0, 1.0) var bounciness: float = 0.55
## Share of the speed along the surface that is kept.
@export_range(0.0, 1.0) var bounce_grip: float = 0.8
