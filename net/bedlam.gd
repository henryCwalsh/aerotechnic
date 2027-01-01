class_name Bedlam
extends RefCounted
## The mode Bedlam: several bludgers fly around at once and score in the rings,
## and one catch of the snitch wins the whole match. The host decides.

signal news(text: String)
signal scored(by: int, team: int, points: int, own_goal: bool, helper: int)
## The match is over.
signal snitch_caught(by: int)

var tuning: BedlamTuning = preload("res://tuning/bedlam.tres")
var bludgers: Array[Bludger] = []
var snitch: Snitch = Snitch.new()
## The bludgers and the snitch.
var balls: Array[CoreRun] = []

var _air: FlightMap


func _init() -> void:
	snitch.bedlam = tuning
	snitch.caught.connect(func(by: int) -> void: snitch_caught.emit(by))


## As many as the host wants in this match, and as big.
func _make_balls() -> void:
	bludgers.clear()
	balls.clear()
	for i: int in tuning.bludgers:
		var bludger := Bludger.new()
		bludger.bedlam = tuning
		bludger.tuning = bludger.tuning.duplicate()
		bludger.tuning.reach = tuning.bludger_reach
		bludger.offset = Vector3.UP * tuning.start_height
		if tuning.bludgers > 1:
			bludger.offset += Vector3.RIGHT.rotated(Vector3.UP, TAU * i / tuning.bludgers) * tuning.start_ring
		bludger.scored.connect(_on_scored)
		bludgers.append(bludger)
		balls.append(bludger)
	snitch.tuning = bludgers[0].tuning.duplicate()
	snitch.tuning.radius = tuning.snitch_radius
	snitch.tuning.reach = tuning.snitch_reach
	balls.append(snitch)


func start(points: MatchPoints) -> void:
	_make_balls()
	_air = FlightMap.new(points.core_start)
	snitch.air = _air
	for bludger: Bludger in bludgers:
		bludger.air = _air
	for ball: CoreRun in balls:
		ball.start(points)


func pack() -> Array:
	return balls.map(func(ball: CoreRun) -> Array: return ball.pack())


func follow(a: Array, b: Array, share: float) -> void:
	for i: int in mini(a.size(), balls.size()):
		balls[i].follow(a[i], b[i], share)


func host_tick(players: Dictionary[int, Player]) -> void:
	if not _air.ready:
		_air.build(bludgers[0].points.get_world_3d().direct_space_state)
	for ball: CoreRun in balls:
		ball.host_tick(players)


func _on_scored(by: int, team: int, points: int, own_goal: bool, helper: int) -> void:
	news.emit("%s %s   +%d %s" % [Net.name_of(by), "scored an own goal" if own_goal else "scored", points, MatchRules.TEAM_NAMES[team]])
	scored.emit(by, team, points, own_goal, helper)
