class_name SniperShotgunTuning
extends ShotgunTuning
## Sniper shotgun values. Edit sniper_shotgun.tres in the inspector, not this
## file. Without the scope it is the same as the shotgun.

@export_group("Scope")
## Ticks of health a shot through the scope takes, at any distance.
@export var slug_damage: float = 2.5
@export var slug_head_damage: float = 5.0
@export var slug_range: float = 300.0
## Vertical field of view through the scope. 34 is about 2.5 times closer.
@export_range(10.0, 70.0) var scope_field_of_view: float = 34.0
## 1 moves things under the crosshair as fast as without the zoom.
@export_range(0.1, 2.0) var scope_sensitivity: float = 1.0
