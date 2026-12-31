class_name BowTuning
extends Resource
## Bow values. Edit bow.tres in the inspector, not this file.
## Speeds are m/s, times are seconds.

@export_group("Draw")
## Seconds of holding fire for a full-power arrow.
@export var draw_time: float = 0.75
## Pause after a shot while the next arrow goes on the string.
@export var nock_time: float = 0.35
## Let go before this share of a full draw and nothing is fired.
@export_range(0.0, 1.0) var minimum_draw: float = 0.25
## Movement speed while drawing.
@export_range(0.0, 1.0) var draw_speed_multiplier: float = 0.75

@export_group("Arrow")
## Ticks of health, of which everyone has 5.
@export var damage_weak: float = 1.0
## Two full-power arrows kill.
@export var damage_full: float = 3.0
@export var speed_weak: float = 30.0
@export var speed_full: float = 80.0
@export var gravity: float = 10.0
@export var life_time: float = 4.0
