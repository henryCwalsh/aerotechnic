class_name CameraTuning
extends Resource
## How hard the camera takes what happens. Only for show: it rolls the view,
## moves it a little and opens it, but never turns where you aim. The Camera
## shake slider in the settings scales all of it.
##
## Shake goes from 0 to 1 and is squared, so small knocks stay small.

@export_group("How it moves")
## At a shake of 1.
@export var most_roll_degrees: float = 2.5
@export var most_move: float = 0.02
## Shake lost each second.
@export var drain: float = 1.4
## Changes of direction each second.
@export var pace: float = 17.0
## Seconds until a push or an opened view is half way back.
@export var half_life: float = 0.06
## No push moves the eye further than this, in metres.
@export var most_push: float = 0.04
## Share that is left down the sights, and through a scope.
@export_range(0.0, 1.0) var aiming: float = 0.5
@export_range(0.0, 1.0) var scoped: float = 0.15

@export_group("Walking")
## In metres. The Head bob switch turns these off.
@export var step_bob: float = 0.006
@export var breathing: float = 0.002

@export_group("Shake")
@export var rifle: float = 0.10
@export var rifle_most: float = 0.22
@export var shotgun: float = 0.42
## The Flint-Knock, on top of the shotgun's own. So are its two below.
@export var flint: float = 0.4
@export var sniper: float = 0.45
@export var deagle: float = 0.34
@export var golden: float = 0.36
@export var railgun: float = 0.55
@export var uzis: float = 0.06
@export var uzis_most: float = 0.15
@export var launcher: float = 0.3
@export var blast: float = 0.8
## Metres from which a blast is not felt any more.
@export var blast_reach: float = 16.0
@export var pound: float = 0.65
@export var landing: float = 0.35
## For each of the five ticks of health.
@export var hurt_tick: float = 0.28
@export var hurt_most: float = 0.6
@export var sword_hit: float = 0.25
@export var block: float = 0.3
@export var block_broken: float = 0.55
@export var grapple: float = 0.22

@export_group("Push, in metres")
@export var shotgun_push: float = 0.012
@export var flint_push: float = 0.014
@export var sniper_push: float = 0.012
@export var pistol_push: float = 0.006
@export var railgun_push: float = 0.018
@export var launcher_push: float = 0.006
@export var blast_push: float = 0.025
@export var pound_push: float = 0.02
@export var block_push: float = 0.006
@export var grapple_push: float = 0.01

@export_group("Opening, in degrees")
@export var shotgun_view: float = 2.0
@export var flint_view: float = 6.0
@export var sniper_view: float = 1.5
@export var railgun_view: float = 2.5
@export var blast_view: float = 6.0
@export var pound_view: float = 3.0
