class_name MatchTuning
extends Resource
## Score limits and the rules of the game modes. The host can change many of them
## for a match, see MatchOptions.

## In seconds. The clock only runs with at least two players.
@export var match_time: float = 600.0
## How long the result is shown before the next match.
@export var result_time: float = 10.0
## Whoever is killed watches it again for this long, and then comes back.
@export var replay_time: float = 5.0

@export_group("Players")
## For everyone in the match, on top of what each player's own build says. 1 is as made.
@export var run_share: float = 1.0
@export var jump_share: float = 1.0
@export var gravity_share: float = 1.0
@export var recharge_share: float = 1.0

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
## Zones: every zone is worth one each second.
@export var zone_points: int = 200
@export var tags: int = 30
@export var crown_seconds: int = 60

@export var bomb_rounds: int = 7

@export_group("Bomb defusal")
## In seconds. Everyone stands still before a round, and may change weapons.
@export var bomb_freeze_time: float = 8.0
## Until the defenders win, if the bomb is not down by then.
@export var bomb_round_time: float = 115.0
## From planting to the blast.
@export var bomb_time: float = 40.0
@export var bomb_plant_time: float = 3.2
@export var bomb_defuse_time: float = 7.0
## The result of a round stays this long.
@export var bomb_after_time: float = 6.0
## The teams change sides after this many rounds.
@export var bomb_swap_after: int = 6
## How close you have to be to pick it up or defuse it.
@export var bomb_reach: float = 1.6
## The blast kills up to the first distance, and hurts up to the second.
@export var bomb_blast: Vector2 = Vector2(10.0, 22.0)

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

@export_group("Zones")
@export var zone_radius: float = 3.6
## Seconds that one player needs to take a zone. Two need half of it.
@export var zone_time: float = 4.0
## Points for the ability shop, for a zone taken or someone infected.
@export var zone_earned: int = 100

@export_group("Dog tags")
@export var tag_reach: float = 1.5
## Seconds until a tag is gone.
@export var tag_time: float = 25.0

@export_group("Crown")
@export var crown_reach: float = 1.6
## Seconds until a dropped crown goes back to the middle.
@export var crown_return_time: float = 15.0

@export_group("Arsenal")
## Kills for the next weapon.
@export var arsenal_kills: int = 2

@export_group("Outbreak")
## Seconds until someone is infected, and how long the survivors have to last.
@export var outbreak_wait: float = 10.0
@export var outbreak_time: float = 180.0
