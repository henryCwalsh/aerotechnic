class_name MatchTuning
extends Resource
## Score limits and the rules of the game modes. Only the host's copy counts.

## In seconds. The clock only runs with at least two players.
@export var match_time: float = 600.0
## How long the result is shown before the next match.
@export var result_time: float = 10.0
## Whoever is killed watches it again for this long, and then comes back.
@export var replay_time: float = 5.0

@export_group("Score to win")
@export var free_for_all_kills: int = 25
@export var team_kills: int = 40
@export var hill_seconds: int = 60
@export var flag_captures: int = 3
## Core Run: a throw is 1, carrying it in is 2. See CoreTuning.
@export var core_points: int = 7
## Bedlam: the same points, but with several bludgers at once. The snitch wins
## at any score.
@export var bedlam_points: int = 15

@export_group("King of the hill")
@export var hill_radius: float = 4.0
## How far above the hill's floor still counts.
@export var hill_height: float = 3.0
## Seconds until the hill moves on.
@export var hill_time: float = 40.0

@export_group("Capture the flag")
@export var flag_reach: float = 1.6
## Seconds until a dropped flag goes home by itself.
@export var flag_return_time: float = 20.0
