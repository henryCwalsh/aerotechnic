class_name MinimapTuning
extends Resource
## What the minimap shows, the same for everyone. How it looks is up to each
## player, see GameSettings.

## Seconds an enemy shows after firing a gun, and how long the end of it fades.
@export var fired_time: float = 1.0
@export var fired_fade: float = 0.3
## Meters above or below you from which something has a small up or down sign.
@export var other_floor: float = 2.5
## Meters a second at which the map starts to zoom out, and at which it is all the
## way out, and how many times as much it shows then. Running is 8.
@export var fast_from: float = 10.0
@export var fast_full: float = 22.0
@export var fast_zoom: float = 1.6
## How quickly it zooms. Higher is quicker.
@export var fast_follow: float = 2.5
