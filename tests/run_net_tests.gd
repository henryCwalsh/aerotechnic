extends GameTest
## Multiplayer checks. The host starts further copies of the game and connects
## them over this computer's own network. See game_test.gd for how to run.

const GUN: int = InputCommand.Action.TAKE_GUN
const SWORD: int = InputCommand.Action.TAKE_SWORD
const BOW: int = InputCommand.Action.TAKE_BOW
const LAUNCHER: int = InputCommand.Action.TAKE_LAUNCHER
const JUNKRAT: int = InputCommand.Action.CLASS_JUNKRAT
const FALCON: int = InputCommand.Action.CLASS_FALCON
## Not the one of the game, which may be running next to the tests.
const FIND_PORT: int = 47791
const AVATAR: int = InputCommand.Action.CLASS_AVATAR
const ORIGINAL: int = InputCommand.Action.CLASS_ORIGINAL
const SATCHEL: int = InputCommand.Action.SATCHEL
const FIRE: int = InputCommand.Action.FIRE
const BLOCK: int = InputCommand.Action.BLOCK
const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE
## Copies of MatchRules' numbers. That script needs "Net", which does not exist
## yet when a test script is read.
enum Mode { FREE_FOR_ALL, TEAM_FIGHT, HILL, FLAGS, CORE, BEDLAM, BOMB, ZONES, TAGS, CROWN, ARSENAL, OUTBREAK, GUN_GAME, BREACH }
enum Stage { WAITING, LOOSE, CARRIED, SCORED }
enum FlagState { HOME, CARRIED, DROPPED }
const CONTESTED: int = -1

## Open floor in the arena, found by _find_lane().
var _lane: Vector3

var _net: Node
## Loaded late: "Net" does not exist yet when this script is read.
var _bench: Node
var _children: Array[int] = []
var _logs: Array[String] = []


func _groups() -> Dictionary[String, Callable]:
	return {"netjoin": _join, "netmove": _move, "netguns": _guns, "netaim": _aiming, "netsword": _sword, "netshotgun": _shotgun, "netloadout": _loadout, "netpen": _pen, "netfalcon": _falcon,
		"netbad": _bad, "netdrop": _drop, "netmany": _many, "netfar": _far, "netdoor": _door, "netmatch": _match, "netavatar": _avatar, "netsurf": _surf, "netcore": _core, "netpass": _passing, "netfly": _flying, "netbomb": _bomb, "netbreach": _breach, "netreplay": _replay, "netunlock": _unlock, "netoptions": _options, "netload": _loading, "netbedlam": _bedlam, "netmodes": _modes, "netgungame": _gun_game, "netnoscope": _no_scope, "netweather": _weather, "netminimap": _minimap}


func _run() -> void:
	_net = root.get_node(^"Net")
	_bench = (load("res://tests/net_bench.gd") as GDScript).new()
	_bench.name = "Bench"
	root.add_child(_bench)
	Engine.max_fps = 60  # Several copies run at once.
	var words := OS.get_cmdline_user_args()
	if words.size() > 0 and words[0] == "client":
		await _be_client(int(words[1]), words[2], words.size() > 3)
		return
	create_timer(100.0).timeout.connect(func() -> void:
		print("FAIL  took too long")
		_stop_children()
		quit(1))
	await super()


func _be_client(port: int, player_name: String, by_finding: bool) -> void:
	_net.player_name = player_name
	create_timer(110.0).timeout.connect(quit)
	if by_finding:
		NetFinder.port = FIND_PORT
		_net.finder.look()
		for i: int in 300:
			await process_frame
			if not _net.finder.games.is_empty():
				break
		var address: String = _net.finder.games.keys()[0]
		_net.join(address, _net.finder.games[address].port)
	else:
		await create_timer(0.3).timeout
		_net.join("127.0.0.1", port)
	var joined := false
	while true:
		await process_frame
		joined = joined or _net.is_online()
		if joined and not _net.is_online() and not _net.rejoining:
			break
	quit()


# --- Host helpers ---


func _start(port: int, names: Array[String], finding: bool = false) -> void:
	_net.player_name = "Host"
	_net.announce = finding
	NetFinder.port = FIND_PORT
	_net.match_.rules.tuning.replay_time = 0.0  # See _replay().
	_net.match_.rules.core.tuning.idle_time = 1000.0  # See _flying().
	_net.host(port)
	for player_name: String in names:
		var log_path := OS.get_cache_dir().path_join("aerotechnic_test_%d_%s.log" % [_net.port, player_name])
		_logs.append(log_path)
		var words := ["--headless", "--log-file", log_path, "--path", ProjectSettings.globalize_path("res://"), "-s",
				"tests/run_net_tests.gd", "--", "client", str(_net.port), player_name]
		if finding:
			words.append("find")
		_children.append(OS.create_process(OS.get_executable_path(), words))
	for i: int in 1200:
		await physics_frame
		if _net.match_.players.size() == names.size() + 1:
			break
	_check("everyone joined", _net.match_.players.size() == names.size() + 1,
			"%d of %d players" % [_net.match_.players.size(), names.size() + 1])
	await _wait(1.0)


func _finish() -> void:
	_net.leave()
	await _wait(1.5)
	var left := _children.filter(func(id: int) -> bool: return OS.is_process_running(id))
	_check("the others noticed the host leaving", left.is_empty(), "%d still running" % left.size())
	_stop_children()
	var problems: Array[String] = []
	for path: String in _logs:
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if line.contains("ERROR") and not line.contains("still in use at exit"):
				problems.append(line)
		DirAccess.remove_absolute(path)
	_logs.clear()
	_check("no errors in the other games", problems.is_empty(), problems.slice(0, 4))


func _stop_children() -> void:
	for id: int in _children:
		if OS.is_process_running(id):
			OS.kill(id)
	_children.clear()


func _wait(seconds: float) -> void:
	for i: int in Ticks.from_seconds(seconds):
		await physics_frame


func _client(index: int = 0) -> int:
	var ids: Array = _net.match_.players.keys().filter(func(id: int) -> bool: return id != 1)
	return ids[index]


func _ask(id: int) -> Dictionary:
	_bench.question.rpc_id(id)
	while true:
		var reply: Array = await _bench.answered
		if reply[0] == id:
			return reply[1]
	return {}


func _who(id: int) -> Player:
	return _net.match_.players[id]


func _put(id: int, at: Vector3) -> void:
	_who(id).motor.teleport(at)
	_who(id).previous_position = at


## Full health, no orders, chosen weapons, at set places. Then counts restart.
func _set_up(places: Dictionary, kits: Dictionary) -> void:
	for id: int in places:
		_bench.order.rpc_id(id, {"tap": kits[id]})
		_who(id).health.reset(_who(id).health.maximum)
		_who(id).stamina.reset()
		_put(id, places[id])
	await _wait(1.0)
	for id: int in places:
		_bench.order.rpc_id(id, {})
	await _wait(0.3)
	_bench.clear_counts.rpc()
	await _wait(0.1)


## An open strip of the arena, long enough for the fights.
func _find_lane() -> void:
	var space := _who(1).get_world_3d().direct_space_state
	for z: int in range(-28, 29, 2):
		for x: int in range(-22, 5, 2):
			var from := Vector3(x, 1, z)
			var free := true
			for side: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
				for height: float in [0.3, 1.0, 2.5]:
					var a := Vector3(x - 1, height, z + side)
					if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3(20, 0, 0), 1)).is_empty():
						free = false
			if free:
				_lane = Vector3(from.x, 0.02, from.z)
				return
	_check("found an open strip", false, "none")


# --- Tests ---

func _join() -> void:
	await _start(47820, ["Host", "Ann"], true)
	var names: Array = (await _ask(_client())).names
	_check("same name gets a number", names.size() == 3 and names.has("Host 2") and names.has("Ann"), names)
	var spots: Array = _net.match_.players.values().map(func(player: Player) -> Vector3: return player.global_position)
	_check("spawned apart", spots[0].distance_to(spots[1]) > 15.0 and spots[1].distance_to(spots[2]) > 15.0, spots)
	var id := _client()
	var bad: Array = (_net.match_.points.spawns as Array).filter(func(spot: Vector3) -> bool:
		return not _who(1).motor.has_room(spot + Vector3.UP * 0.05, 1.8))
	_check("every spawn point is free", bad.is_empty(), bad)
	var before: Array = _net.match_.players.keys()
	OS.kill(_children[0])
	await _wait(4.0)
	var hidden := before.filter(func(one: int) -> bool: return one != 1 and not _who(one).health.is_alive())
	_check("a silent player is off the field in seconds", hidden.size() == 1 and _who(hidden[0]).collision_layer == 0, hidden)
	for i: int in 1300:
		await physics_frame
		if _net.match_.players.size() == 2:
			break
	await _wait(0.5)
	var rest := await _ask(_client(0))
	_check("a player who drops out disappears for everyone",
			_net.roster.size() == 2 and rest.places.size() == 2 and rest.roster.size() == 2,
			"%d here, %d there (%d)" % [_net.roster.size(), rest.places.size(), id])
	await _finish()


func _move() -> void:
	await _start(47830, ["Ann"])
	var id := _client()
	_find_lane()
	await _set_up({1: _lane + Vector3(18, 0, 0), id: _lane}, {1: SWORD, id: SWORD})
	_bench.order.rpc_id(id, {"yaw": -PI / 2, "move": FORWARD})
	await _wait(1.0)
	var there := await _ask(id)
	var gone := _who(id).global_position.x - _lane.x
	_check("the host sees a client run", gone > 5.0, "%.1f m" % gone)
	_check("running needs no corrections", there.corrections <= 1, there.corrections)
	_bench.order.rpc_id(id, {})
	_bench.order({"yaw": PI / 2, "move": FORWARD})
	await _wait(0.6)
	_bench.order({})
	await _wait(0.7)
	there = await _ask(id)
	var off: float = (there.places[1] as Vector3).distance_to(_who(1).global_position)
	_check("the client sees the host where it is", off < 0.05, "%.3f m off" % off)

	# Bunny hops: random presses with a rifle and a katana hop often enough.
	for kit: int in [GUN, SWORD]:
		await _set_up({1: _lane + Vector3(18, 0, 0), id: _lane}, {1: GUN, id: kit})
		var hops := [0]
		var count := func() -> void: hops[0] += 1
		_who(id).abilities.bunny_hopped.connect(count)
		_bench.order.rpc_id(id, {"yaw": -PI / 2, "move": FORWARD, "strafe": 20, "press_every": 11, "press": InputCommand.Action.JUMP})
		await _wait(4.0)
		_bench.order.rpc_id(id, {})
		await _wait(0.6)
		there = await _ask(id)
		_who(id).abilities.bunny_hopped.disconnect(count)
		_check("a client bunny hops without corrections", hops[0] >= 2 and there.corrections <= 1,
				"%d hops, %d corrections" % [hops[0], there.corrections])

	# Every move and weapon at random. Prediction must agree with the host.
	await _set_up({1: _lane + Vector3(18, 0, 0), id: _lane}, {1: GUN, id: SWORD})
	_bench.order.rpc_id(id, {"random": 4})
	await _wait(12.0)
	_bench.order.rpc_id(id, {})
	await _wait(1.0)
	there = await _ask(id)
	off = (there.places[id] as Vector3).distance_to(_who(id).motor.data.position)
	_check("random play ends in the same place", off < 0.01, "%.4f m off" % off)
	_check("random play rarely needs corrections", there.corrections < 12, "%d in 12 s" % there.corrections)
	await _finish()


func _guns() -> void:
	await _start(47840, ["Ann"])
	var id := _client()
	_find_lane()
	var near := _lane
	var far := _lane + Vector3(16, 0, 0)

	await _set_up({1: far, id: near}, {1: GUN, id: GUN})
	_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE, "steady": true})
	await _wait(0.3)  # Five bullets would kill.
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(0.4)
	var there := await _ask(id)
	var shots: int = _bench.seen.get("%d:fired" % id, 0)
	_check("client rifle hurts the host", _who(1).health.current < 5.0, "%d shots, health %.1f" % [shots, _who(1).health.current])
	_check("the client hears about each hit", there.hits >= shots - 1 and there.hits > 0, "%d of %d" % [there.hits, shots])
	_check("the client sees the host's health", is_equal_approx(there.shown[1].health, _who(1).health.current), there.shown[1].health)
	_check("own shots are shown once", there.seen.get("%d:fired" % id, 0) == shots, there.seen)

	await _set_up({1: near, id: far}, {1: GUN, id: GUN})
	_bench.order({"aim": id, "hold": FIRE, "steady": true})
	await _wait(0.3)
	_bench.order({"aim": id})
	await _wait(0.4)
	there = await _ask(id)
	_check("host rifle hurts the client", there.shown[id].health < 5.0 and there.hurt > 0,
			"health %.1f, hurt %d times" % [there.shown[id].health, there.hurt])
	_check("the client sees the host shoot", there.seen.get("1:fired", 0) == _bench.seen.get("1:fired", -1), there.seen.get("1:fired", 0))

	# A kill, the score and coming back.
	await _set_up({1: far, id: near}, {1: GUN, id: GUN})
	_who(1).health.current = 0.75
	var deaths: int = _net.roster[1].deaths
	_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE, "steady": true})
	await _wait(0.6)
	_bench.order.rpc_id(id, {})
	there = await _ask(id)
	_check("a kill counts", _net.roster[id].kills >= 1 and _net.roster[1].deaths == deaths + 1 and there.kills == 1,
			"%s, seen by client %d" % [_net.roster, there.kills])
	_check("the victim is back at once, somewhere else", _who(1).health.current == 5.0
			and _who(1).global_position.distance_to(far) > 5.0, "%s %.0f" % [_who(1).global_position, _who(1).health.current])
	_check("the client sees that too", there.shown[1].health == 5.0 and there.roster[id].kills == _net.roster[id].kills, there.roster)

	# The client dies and must return on its own screen as well.
	await _set_up({1: near, id: far}, {1: GUN, id: GUN})
	_who(id).health.apply_damage(10.0)
	await _wait(0.2)
	there = await _ask(id)
	_check("a dead client is back at once", there.shown[id].health == 5.0
			and (there.places[id] as Vector3).distance_to(far) > 5.0, there.places[id])
	_bench.order.rpc_id(id, {"yaw": 0.0, "move": FORWARD})
	await _wait(0.5)
	there = await _ask(id)
	_check("and can move after coming back", there.shown[id].health == 5.0
			and (there.places[id] as Vector3).distance_to(_who(id).global_position) < 1.5, there.places[id])

	# Bow and launcher. The bow fires on release.
	await _set_up({1: far - Vector3(4, 0, 0), id: near}, {1: GUN, id: BOW})
	for i: int in 3:
		_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE, "raise": 0.02})
		await _wait(1.3)
		_bench.order.rpc_id(id, {"aim": 1, "raise": 0.02})
		await _wait(0.5)
	there = await _ask(id)
	_check("client arrows hit", there.hits >= 2, "%d hits, %d kills" % [there.hits, there.kills])
	await _set_up({1: near + Vector3(9, 0, 0), id: near}, {1: GUN, id: LAUNCHER})
	_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE, "raise": 0.06})
	await _wait(2.5)
	_bench.order.rpc_id(id, {})
	await _wait(1.0)
	there = await _ask(id)
	_check("client grenades hit", there.hits > 0, "health %.1f, %d hits" % [_who(1).health.current, there.hits])
	_check("explosions show for both", there.seen.get("%d:projectile_hit" % id, 0) > 0 and _bench.seen.get("%d:projectile_hit" % id, 0) > 0, there.seen)

	# Blink and hover.
	await _set_up({1: far, id: near}, {1: GUN, id: GUN})
	_bench.order.rpc_id(id, {"yaw": -PI / 2, "move": FORWARD, "tap": DASH})
	await _wait(0.4)
	there = await _ask(id)
	_check("client blinks", _bench.seen.get("%d:blinked" % id, 0) == 1 and there.corrections <= 1,
			"%s, %d corrections" % [_bench.seen, there.corrections])
	await _finish()


## Aiming, and headshots both ways.
func _aiming() -> void:
	const AIM: int = InputCommand.Action.BLOCK
	await _start(47920, ["Ann"])
	var id := _client()
	_find_lane()
	var near := _lane
	var far := _lane + Vector3(10, 0, 0)
	await _set_up({1: far, id: near}, {1: GUN, id: GUN})
	_bench.order({"yaw": PI / 2})
	_bench.order.rpc_id(id, {"yaw": -PI / 2, "hold": AIM})
	await _wait(0.8)
	var there := await _ask(id)
	_check("the host sees a client aim", _who(id).weapons.data.aim == 1.0, _who(id).weapons.data.aim)
	_check("the client sees the host not aiming", there.shown[1].aim == 0.0, there.shown[1].aim)
	_check("without corrections", there.corrections <= 1, there.corrections)

	var head := func(who: int) -> Vector3:
		return _who(who).motor.data.position + Vector3(0, 1.62, 0)
	for who: int in [1, id]:
		_who(who).health.current = 50.0  # Three shots to the head kill, and the dead come back healthy.
	_bench.order.rpc_id(id, {"at": head.call(1), "hold": AIM | FIRE, "steady": true})
	await _wait(0.4)
	_bench.order.rpc_id(id, {"yaw": -PI / 2})
	await _wait(0.4)
	there = await _ask(id)
	_check("a client hits the host's head, for 40 each", there.heads >= 2 and is_equal_approx(_who(1).health.current, 50.0 - 2.0 * there.heads),
			"%d heads, health %.1f" % [there.heads, _who(1).health.current])
	_bench.order({"at": head.call(id), "hold": AIM | FIRE, "steady": true})
	await _wait(0.4)
	_bench.order({})
	await _wait(0.4)
	there = await _ask(id)
	_check("the host hits a client's head", there.shown[id].health <= 46.0, there.shown[id].health)
	await _finish()


func _sword() -> void:
	await _start(47850, ["Ann"])
	var id := _client()
	_find_lane()
	await _set_up({1: _lane + Vector3(1.8, 0, 0), id: _lane}, {1: SWORD, id: SWORD})
	_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE})
	await _wait(0.4)
	_bench.order.rpc_id(id, {})
	await _wait(0.6)
	var there := await _ask(id)
	_check("client sword hits once per swing", there.hits == _bench.seen.get("%d:melee_hit" % id, 0) and there.hits > 0
			and there.hits <= there.seen.get("%d:swung" % id, 0), "%d hits, health %.1f" % [there.hits, _who(1).health.current])

	# A client stabs the host: 50 from the front, dead from behind.
	for facing: float in [PI * 0.5, -PI * 0.5]:
		await _set_up({1: _lane + Vector3(2.0, 0, 0), id: _lane}, {1: SWORD, id: SWORD})
		_bench.order({"yaw": facing})
		_bench.order.rpc_id(id, {"aim": 1})
		await _wait(0.4)
		var before: int = _net.roster[id].kills
		_bench.order.rpc_id(id, {"aim": 1, "hold": InputCommand.Action.GRAPPLE})
		await _wait(0.7)
		there = await _ask(id)
		var behind := facing < 0.0
		_check("a client's stab from %s" % ("behind kills" if behind else "the front does 2.5 ticks"), there.seen.get("%d:stabbed" % id, 0) == 1
				and _net.roster[id].kills - before == int(behind) and (behind or _who(1).health.current == 2.5),
				"%d kills, health %.1f, %d corrections" % [_net.roster[id].kills - before, _who(1).health.current, there.corrections])
		_bench.order.rpc_id(id, {})

	# A client with a rifle pulls the dagger on the host: 15 of 100.
	await _set_up({1: _lane + Vector3(1.6, 0, 0), id: _lane}, {1: GUN, id: GUN})
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(0.4)
	_bench.order.rpc_id(id, {"aim": 1, "hold": InputCommand.Action.STAB})
	await _wait(0.9)
	there = await _ask(id)
	_check("a client's dagger does 15 to the host", is_equal_approx(_who(1).health.current, 4.25) and there.hits == 1
			and there.seen.get("%d:dagger_drawn" % id, 0) == 1 and there.corrections <= 1,
			"health %.2f, %d hits, %d corrections" % [_who(1).health.current, there.hits, there.corrections])
	_bench.order.rpc_id(id, {})

	# A client dashes through the host.
	await _set_up({1: _lane + Vector3(2.2, 0, 0), id: _lane}, {1: SWORD, id: SWORD})
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(0.3)
	_bench.order.rpc_id(id, {"aim": 1, "tap": DASH})
	await _wait(0.8)
	there = await _ask(id)
	_check("a client dashes through the host and cuts once", _who(1).health.current == 3.5 and there.hits == 1
			and there.seen.get("%d:dash_cut" % id, 0) == 1 and _who(id).global_position.x > _who(1).global_position.x + 0.7 and there.corrections <= 1,
			"health %.1f, %d hits, %d corrections, %.2f m past" % [_who(1).health.current, there.hits, there.corrections,
			_who(id).global_position.x - _who(1).global_position.x])
	# And the host through the client, who must not be shoved.
	await _set_up({1: _lane, id: _lane + Vector3(2.2, 0, 0)}, {1: SWORD, id: SWORD})
	_bench.order({"yaw": -PI * 0.5, "tap": DASH})
	await _wait(0.8)
	there = await _ask(id)
	_check("the host dashes through a client", _who(id).health.current == 3.5 and there.corrections <= 1
			and _who(1).global_position.x > _who(id).global_position.x + 0.7, "health %.1f, %d corrections" % [_who(id).health.current, there.corrections])
	_bench.order({})
	_bench.order.rpc_id(id, {})

	# The heal also works on the host, once, and both see the same health.
	await _set_up({1: _lane + Vector3(12, 0, 0), id: _lane}, {1: SWORD, id: SWORD})
	_bench.order.rpc_id(id, {"aim": 1, "hold": InputCommand.Action.HEAL})
	_who(id).health.current = 1.5
	await _wait(0.4)
	var smoking := _who(id).abilities.data.smoke_ticks
	await _wait(1.3)
	there = await _ask(id)
	_check("a client's heal works on the host too", smoking > 0 and _who(id).health.current == 4.0 and there.shown[id].health == 4.0
			and there.seen.get("%d:healed" % id, 0) == 1 and there.corrections <= 1, "%d ticks, health %.1f and %.1f, %d corrections" % [
			smoking, _who(id).health.current, there.shown[id].health, there.corrections])

	# Blocking works both ways round.
	await _set_up({1: _lane + Vector3(12, 0, 0), id: _lane}, {1: SWORD, id: GUN})
	_bench.order({"aim": id, "hold": BLOCK})
	await _wait(0.3)
	_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE, "steady": true})
	await _wait(0.4)
	there = await _ask(id)
	_check("the host's block stops the client's bullets", _who(1).health.current == 5.0
			and there.seen.get("1:bullet_blocked", 0) > 0 and there.shown[1].blocking,
			"health %.1f, %d blocked" % [_who(1).health.current, there.seen.get("1:bullet_blocked", 0)])
	await _set_up({1: _lane, id: _lane + Vector3(12, 0, 0)}, {1: GUN, id: SWORD})
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK})
	await _wait(0.4)
	_bench.order({"aim": id, "hold": FIRE, "steady": true})
	await _wait(0.4)
	there = await _ask(id)
	_check("the client's block stops the host's bullets", _who(id).health.current == 5.0
			and there.seen.get("%d:bullet_blocked" % id, 0) > 0,
			"health %.1f, client saw %d" % [_who(id).health.current, there.seen.get("%d:bullet_blocked" % id, 0)])

	# Bullets come back too, and count for whoever blocked them.
	for blocker: int in [1, id]:
		var shooter := id if blocker == 1 else 1
		await _set_up({shooter: _lane + Vector3(5, 0, 0), blocker: _lane}, {shooter: GUN, blocker: SWORD})
		_bench.order.rpc_id(blocker, {"aim": shooter, "hold": BLOCK})
		await _wait(0.4)
		var kills: int = _net.roster[blocker].kills
		_who(shooter).health.current = 2.0
		_bench.order.rpc_id(shooter, {"aim": blocker, "hold": FIRE, "steady": true})
		await _wait(0.45)
		_bench.order.rpc_id(shooter, {})
		await _wait(0.3)
		there = await _ask(id)
		var marks: int = there.hits if blocker == id else _bench.hits
		_check("%s sends bullets back and gets the kill" % ["host" if blocker == 1 else "client"],
				_net.roster[blocker].kills == kills + 1 and marks >= 2 and _who(blocker).health.current == 5.0
				and there.seen.get("%d:bullet_returned" % blocker, 0) == _bench.seen.get("%d:bullet_returned" % blocker, -1),
				"%d marks, %s" % [marks, _net.roster])

	# Arrows and grenades come back, whoever blocks.
	for kit: int in [BOW, LAUNCHER]:
		var name := "arrow" if kit == BOW else "grenade"
		var away := 12.0 if kit == BOW else 7.0
		for blocker: int in [1, id]:
			var shooter := id if blocker == 1 else 1
			await _set_up({shooter: _lane + Vector3(away, 0, 0), blocker: _lane}, {shooter: kit, blocker: SWORD})
			_bench.order.rpc_id(blocker, {"aim": shooter, "hold": BLOCK})
			_bench.order.rpc_id(shooter, {"aim": blocker, "hold": FIRE, "raise": 0.02 if kit == BOW else 0.05})
			await _wait(1.0 if kit == BOW else 0.2)
			_bench.order.rpc_id(shooter, {"aim": blocker})
			await _wait(1.6)
			there = await _ask(id)
			var marks: int = there.hits if blocker == id else _bench.seen.get("1:projectile_hit", 0)
			_check("%s blocks an %s and it hits the shooter" % ["host" if blocker == 1 else "client", name],
					_who(blocker).health.current == 5.0 and _who(shooter).health.current < 5.0 and marks > 0,
					"blocker %.0f, shooter %.0f, %d marks" % [_who(blocker).health.current, _who(shooter).health.current, marks])

	# Dash, and a grapple onto an enemy: ids differ between computers.
	await _set_up({1: _lane + Vector3(14, 0, 0), id: _lane}, {1: SWORD, id: SWORD})
	_bench.order.rpc_id(id, {"aim": 1, "hold": GRAPPLE})
	await _wait(0.25)
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(1.0)
	there = await _ask(id)
	var gap := _who(id).global_position.distance_to(_who(1).global_position)
	_check("client grapples to the host", gap < 5.0 and there.seen.get("%d:grapple_hit" % id, 0) == 1, "%.1f m away, %s" % [gap, there.seen])
	_check("grapple needs few corrections", there.corrections <= 3, there.corrections)
	await _set_up({1: _lane + Vector3(14, 0, 3), id: _lane}, {1: SWORD, id: SWORD})
	_bench.order({"yaw": PI / 2, "move": FORWARD, "tap": DASH})
	await _wait(0.4)
	_bench.order({})
	await _wait(0.4)
	there = await _ask(id)
	_check("the client sees the host dash", there.seen.get("1:dashed", 0) == 1, there.seen)
	await _finish()


## The client and the host each watch how the other killed them.
func _replay() -> void:
	await _start(47985, ["Ann"])
	_net.match_.rules.tuning.replay_time = 5.0
	var id := _client()
	_find_lane()
	for victim: int in [id, 1]:
		var killer := 1 if victim == id else id
		var order := func(one: int, what: Dictionary) -> void:
			if one == 1:
				_bench.order(what)
			else:
				_bench.order.rpc_id(one, what)
		await _set_up({killer: _lane, victim: _lane + Vector3(10, 0, 0)}, {1: GUN, id: GUN})
		order.call(killer, {"aim": victim})
		await _wait(2.0)
		_who(victim).health.current = 0.5
		order.call(killer, {"aim": victim, "hold": FIRE})
		await _wait(0.5)
		order.call(killer, {})
		var who := "the client" if victim == id else "the host"
		var now := await _ask(victim) if victim != 1 else _bench.describe() as Dictionary
		_check("%s watches their death" % who, now.replay[0] and not _who(victim).health.is_alive(), now.replay)
		await _wait(1.8)
		now = await _ask(victim) if victim != 1 else _bench.describe() as Dictionary
		_check("%s looks out of the killer's eyes" % who, (now.replay[1] as Vector3).distance_to(_who(killer).global_position + Vector3(0, 1.6, 0)) < 0.5
				and (now.replay[2] as Vector3).dot(Vector3.RIGHT) > 0.95, [now.replay, _who(killer).global_position])
		await _wait(1.6)
		now = await _ask(victim) if victim != 1 else _bench.describe() as Dictionary
		_check("%s sees the last bullet" % who, now.final, now.replay)
		await _wait(1.6)
		now = await _ask(victim) if victim != 1 else _bench.describe() as Dictionary
		_check("then %s is back" % who, not now.replay[0] and not now.final and _who(victim).health.is_alive() and now.shown[victim].health == 5.0, now.replay)
		_check("and %s saw the shot in it" % who, now.acted > 0, now.acted)
	await _finish()


func _avatar() -> void:
	await _start(47900, ["Ann"])
	var id := _client()
	_find_lane()
	_net.roster[id].earned = 10000
	_net._share_roster()
	await _wait(0.3)
	var near := _lane
	var far := _lane + Vector3(16, 0, 0)
	_bench.change_build({&"movement/jump_height": 3.0, &"glide": false})
	_bench.change_build.rpc_id(id, {&"movement/run_speed": 12.0, &"movement/jump_height": 2.0, &"updraft/updraft_height": 12.0,
			&"wall_kick": false, &"updraft": true})
	await _set_up({1: far, id: near}, {1: AVATAR, id: AVATAR})
	var there := await _ask(id)
	var agree := func(answer: Dictionary) -> bool:
		return [1, id].all(func(one: int) -> bool: return answer.shown[one].moves == _bench.fingerprint(_who(one)))
	_check("both see each other's own Avatar", agree.call(there) and there.shown[1].moves != there.shown[id].moves
			and not _who(id).abilities.mobility.wall_kick and _who(id).motor.tuning.jump_height == 2.0, there.shown)
	_check("becoming one is predicted", there.corrections == 0, "%d corrections" % there.corrections)

	_bench.order.rpc_id(id, {"yaw": -PI / 2, "move": FORWARD})
	await _wait(1.0)
	there = await _ask(id)
	_check("so is running at your own speed", there.corrections == 0, "%.1f m/s, %d corrections" % [_who(id).motor.data.velocity.length(), there.corrections])

	for case: Array in [["jump", InputCommand.Action.JUMP, 2.0], ["updraft", InputCommand.Action.UPDRAFT, 12.0]]:
		await _set_up({1: far, id: near}, {1: AVATAR, id: AVATAR})
		var from := _who(id).global_position.y
		_bench.order.rpc_id(id, {"yaw": 0.0, "press": case[1], "press_every": 20})
		await _wait(0.45)
		_bench.order.rpc_id(id, {"yaw": 0.0})
		var peak := await _highest(id) - from
		there = await _ask(id)
		_check("their own %s height, without corrections" % case[0], absf(peak - case[2]) < 0.2 and there.corrections == 0,
				"%.2f m, %d corrections" % [peak, there.corrections])

	# Three guns, each with its own ammo.
	await _set_up({1: far, id: near}, {1: AVATAR, id: GUN})
	for step: Array in [[FIRE, 0.3], [InputCommand.Action.TAKE_SHOTGUN, 0.6], [FIRE, 0.1], [InputCommand.Action.TAKE_SNIPER, 0.6]]:
		_bench.order.rpc_id(id, {"yaw": PI, "press" if step[0] != FIRE else "hold": step[0], "press_every": 1000 if step[0] == FIRE else 7})
		await _wait(step[1])
	_bench.order.rpc_id(id, {})
	await _wait(0.4)
	there = await _ask(id)
	var weapon := _who(id).weapons.data
	_check("the third gun keeps its ammo", weapon.kit == WeaponHolder.Kit.SNIPER and weapon.ammo == 5 and _who(id).weapons.ammo_of(WeaponHolder.Kit.SHOTGUN) == 5
			and _who(id).weapons.ammo_of(WeaponHolder.Kit.GUN) < 24 and there.shown[id].stowed == _who(id).weapons.ammo_of(WeaponHolder.Kit.GUN) and there.corrections == 0,
			"%s: %d, %d, %d, %d corrections" % [_who(id).weapons.kit_name(), weapon.ammo, _who(id).weapons.ammo_of(WeaponHolder.Kit.SHOTGUN), _who(id).weapons.ammo_of(WeaponHolder.Kit.GUN), there.corrections])

	# A slider dragged while running, and the gun in hand taken away.
	_bench.order.rpc_id(id, {"yaw": -PI / 2, "move": FORWARD, "strafe": 20})
	for i: int in 30:
		_bench.change_build.rpc_id(id, {&"movement/run_speed": 6.0 + i * 0.1, &"sniper": i < 15})
		await _wait(0.03)
	_bench.order.rpc_id(id, {})
	await _wait(0.8)
	there = await _ask(id)
	_check("a build can change in the middle of a game", agree.call(there) and _who(id).weapons.data.kit != WeaponHolder.Kit.SNIPER
			and there.shown[id].kit == _who(id).weapons.data.kit and there.corrections <= 3, "%d corrections" % there.corrections)
	_bench.clear_counts.rpc()
	_bench.order.rpc_id(id, {"random": 4, "free": true})
	_bench.change_build({&"movement/gravity": 15.0})
	await _wait(6.0)
	_bench.order.rpc_id(id, {})
	for i: int in 40:  # A last updraft or slide can take a while to end.
		await _wait(0.15)
		if _who(id).motor.data.grounded and _who(id).motor.data.velocity.length() < 0.05:
			break
	await _wait(0.5)
	there = await _ask(id)
	_check("random moves of every kind stay together", agree.call(there) and there.corrections <= 3
			and (there.places[id] as Vector3).distance_to(_who(id).motor.data.position) < 0.05, "%d corrections, same moves: %s, %s and %s at %s, %s" % [there.corrections,
			agree.call(there), there.places[id], _who(id).motor.data.position, _who(id).motor.data.velocity, _who(id).motor.state_name()])

	# The same on uneven Wi-Fi: changes may be corrected, but it must settle.
	_net.match_.fake_delay = Vector2(0.02, 0.05)
	_net.match_.fake_loss = 0.05
	_bench.bad_connection.rpc_id(id, Vector2(0.02, 0.05), 0.05)
	_bench.order.rpc_id(id, {"random": 5, "free": true})
	for i: int in 15:
		_bench.change_build.rpc_id(id, {&"movement/run_speed": 9.0 + i * 0.1, &"grapple": i % 2 == 0})
		await _wait(0.1)
	_bench.order.rpc_id(id, {})
	await _wait(2.5)  # They may have been high up.
	there = await _ask(id)
	await _wait(0.6)
	var later := await _ask(id)
	_check("and settle on a bad connection", agree.call(later) and later.corrections == there.corrections
			and (later.places[id] as Vector3).distance_to(_who(id).motor.data.position) < 0.05,
			"%d, then %d corrections, same moves: %s, %s and %s" % [there.corrections, later.corrections, agree.call(later), later.places[id], _who(id).motor.data.position])
	_net.match_.fake_delay = Vector2.ZERO
	_net.match_.fake_loss = 0.0
	_bench.bad_connection.rpc_id(id, Vector2.ZERO, 0.0)
	await _wait(0.3)

	# Someone who comes later hears about both.
	var log_path := OS.get_cache_dir().path_join("aerotechnic_test_%d_Bob.log" % _net.port)
	_logs.append(log_path)
	_children.append(OS.create_process(OS.get_executable_path(), ["--headless", "--log-file", log_path, "--path",
			ProjectSettings.globalize_path("res://"), "-s", "tests/run_net_tests.gd", "--", "client", str(_net.port), "Bob"]))
	for i: int in 900:
		await physics_frame
		if _net.match_.players.size() == 3:
			break
	await _wait(1.5)
	var bob: int = _net.match_.players.keys().filter(func(one: int) -> bool: return one not in [1, id])[0]
	_check("a late joiner sees both Avatars", agree.call(await _ask(bob)), _net.roster.size())

	# Nonsense is ignored, too much is kept within the sliders, and nobody is slowed down.
	_bench.send_bad_builds.rpc_id(id)
	await _wait(1.0)
	var worst := 0.0
	var spread: float = 0.0
	for line: Array in AvatarBuild.SLIDERS:
		var number: float = _who(id).build.numbers[AvatarBuild.key_of(line)]
		worst = maxf(worst, number - float(line[5]))
		spread = maxf(spread, float(line[4]) - number)
	_check("bad builds do no harm", worst < 0.001 and spread < 0.001 and _net.match_.players.size() == 3
			and _net.match_._clients[id].builds.size() <= 60, "%.3f over, ticks take %d us" % [worst, _net.match_.tick_usec])
	await _finish()


## Skipped while the ground pound does nothing.
## Uneven Wi-Fi: 20 to 50 ms each way and 5% of packets lost.
func _falcon() -> void:
	await _start(47885, ["Ann"])
	var id := _client()
	_find_lane()
	var near := _lane
	var close := _lane + Vector3(4, 0, 0)
	await _set_up({1: close, id: near}, {1: GUN, id: FALCON})
	var there := await _ask(id)
	_check("both computers see the sniper rifle", _who(id).weapons.kit_name() == "Sniper" and there.shown[id].kit == WeaponHolder.Kit.SNIPER
			and there.shown[id].ammo == 5, there.shown)
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK})
	await _wait(0.6)
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK | FIRE})
	await _wait(0.2)
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(0.5)
	there = await _ask(id)
	_check("one shot from a client takes 3 ticks from the host", _who(1).health.current == 2.0 and there.hits == 1, "health %.1f, %d hits" % [_who(1).health.current, there.hits])
	_check("shooting is predicted", there.corrections == 0, "%d corrections" % there.corrections)

	await _set_up({1: near + Vector3(16, 0, 0), id: near}, {1: GUN, id: FALCON})
	var floor_height := _who(id).global_position.y
	_bench.order.rpc_id(id, {"yaw": 0.0, "hold": DASH})
	var peak := 0.0
	for i: int in 50:
		await _wait(0.05)
		peak = maxf(peak, _who(id).global_position.y)
	there = await _ask(id)
	_check("the updraft lifts a client without corrections", absf(peak - floor_height - 8.0) < 0.6 and there.corrections == 0, "%.1f m, %d corrections" % [peak - floor_height, there.corrections])

	await _set_up({1: near + Vector3(16, 0, 0), id: near}, {1: GUN, id: FALCON})
	var hook := _block_in_sight(near + Vector3.UP * 1.6)
	_bench.order.rpc_id(id, {"at": hook, "move": Vector2(0, 1), "hold": GRAPPLE})
	var pulled := 0
	var quickest := 0.0
	for i: int in 50:
		await _wait(0.05)
		pulled += 1 if _who(id).motor.data.state == MovementMotor.StateId.GRAPPLE else 0
		quickest = maxf(quickest, _who(id).motor.data.velocity.length())
	there = await _ask(id)
	_check("a client is pulled without corrections", pulled >= 3 and quickest > 14.0 and there.corrections == 0, "%d looks, %.1f m/s, %d corrections" % [pulled, quickest, there.corrections])


## The nearest floating block that can be hooked from a point.
func _block_in_sight(from: Vector3) -> Vector3:
	var best := Vector3.INF
	for block: Node3D in _who(1).get_tree().root.find_children("Float*", "StaticBody3D", true, false):
		var middle := block.global_position + Vector3.UP * 0.5
		var hit := block.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, middle, 1))
		if not hit.is_empty() and hit.collider == block and middle.distance_to(from) < minf(30.0, best.distance_to(from)):
			best = middle
	_check("found a block to hook", best.is_finite(), best)
	return best


func _shotgun() -> void:
	await _start(47880, ["Ann"])
	var id := _client()
	_find_lane()
	var near := _lane
	var close := _lane + Vector3(4, 0, 0)
	await _set_up({1: close, id: near}, {1: GUN, id: JUNKRAT})
	var there := await _ask(id)
	_check("both computers see the new class", _who(id).weapons.holds_shotgun() and there.shown[id].shotgun
			and there.shown[id].ammo == 6 and not there.shown[1].shotgun, there.shown)
	_check("changing class is predicted", there.corrections == 0, "%d corrections" % there.corrections)

	_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE})
	await _wait(0.2)
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(0.5)
	there = await _ask(id)
	_check("client blast hurts the host", _who(1).health.current < 5.0 or _net.roster[id].kills > 0, _who(1).health.current)
	_check("one blast, one hit marker", there.hits == 1 and there.seen.get("%d:volley_fired" % id, 0) == 1, "%d hits, %s" % [there.hits, there.seen])

	await _set_up({1: near, id: close}, {1: JUNKRAT, id: JUNKRAT})
	_bench.order({"aim": id, "hold": FIRE})
	await _wait(0.2)
	_bench.order({"aim": id})
	await _wait(0.5)
	there = await _ask(id)
	_check("the client sees the host's blast", there.seen.get("1:volley_fired", 0) == 1 and there.shown[1].shotgun
			and (there.hurt > 0 or there.seen.has("%d:died" % id)), there.seen)  # A full blast kills.

	# A Flint-Knock, looking down.
	await _set_up({1: near + Vector3(16, 0, 0), id: near}, {1: JUNKRAT, id: JUNKRAT})
	_bench.order.rpc_id(id, {"yaw": 0.0, "pitch": -1.3, "hold": BLOCK})
	await _wait(0.25)
	var risen := _who(id).global_position.y
	_bench.order.rpc_id(id, {"yaw": 0.0, "pitch": -1.3})
	await _wait(1.5)
	there = await _ask(id)
	_check("a Flint-Knock lifts the client without corrections", risen > 0.5 and there.corrections == 0, "%.1f m up, %d corrections" % [risen, there.corrections])

	# The same button does nothing for five seconds, and never aims.
	var shells := _who(id).weapons.data.ammo
	_bench.order.rpc_id(id, {"yaw": 0.0, "hold": BLOCK})
	await _wait(0.5)
	there = await _ask(id)
	_check("then it has to wait, and nothing aims", _who(id).weapons.data.aim == 0.0 and there.shown[id].aim == 0.0 and _who(id).weapons.cooling(WeaponHolder.Kit.SHOTGUN) > 60
			and _who(id).weapons.data.ammo == shells and there.corrections == 0, "%d shells, %d corrections" % [_who(id).weapons.data.ammo, there.corrections])

	# Shell by shell, and a shot that cuts it short.
	_who(id).weapons.data.ammo = 2
	await _wait(0.5)
	_bench.clear_counts.rpc()
	_bench.order.rpc_id(id, {"yaw": 0.0, "tap": InputCommand.Action.RELOAD})
	await _wait(0.95)
	_bench.order.rpc_id(id, {"yaw": 0.0, "hold": FIRE})
	await _wait(0.1)
	_bench.order.rpc_id(id, {"yaw": 0.0})
	await _wait(0.6)
	there = await _ask(id)
	var loaded: int = there.seen.get("%d:reload_finished" % id, 0)
	_check("a shot cuts the client's reload short, and both count the same", loaded >= 1 and loaded < 4 and there.shown[id].ammo == 2 + loaded - 1
			and _who(id).weapons.data.ammo == there.shown[id].ammo and _who(id).weapons.data.reload_ticks == 0 and there.corrections == 0,
			"%d in, %d and %d shells, %d corrections" % [loaded, _who(id).weapons.data.ammo, there.shown[id].ammo, there.corrections])
	_check("the host hears every shell", _bench.seen.get("%d:reload_finished" % id, 0) == loaded, _bench.seen)

	# It throws whoever it hits, and both agree where they land.
	await _set_up({1: close, id: near}, {1: JUNKRAT, id: JUNKRAT})
	var stood := _who(1).global_position
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK})
	await _wait(0.2)
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(1.0)
	there = await _ask(id)
	_check("client Flint-Knock throws the host back, and never kills", _who(1).health.current >= 1.0 and _who(1).health.current < 5.0 and _who(1).global_position.x > stood.x + 1.0
			and there.corrections == 0, "health %.1f, %.1f m, %d corrections" % [_who(1).health.current, _who(1).global_position.x - stood.x, there.corrections])
	await _set_up({1: near, id: close}, {1: JUNKRAT, id: JUNKRAT})
	stood = _who(id).global_position
	_bench.order({"aim": id, "hold": BLOCK})
	await _wait(0.2)
	_bench.order({"aim": id})
	await _wait(1.0)
	there = await _ask(id)
	_check("host Flint-Knock throws the client back, with one correction", _who(id).health.current >= 1.0 and _who(id).health.current < 5.0 and _who(id).global_position.x > stood.x + 1.0
			and there.corrections <= 2, "health %.1f, %.1f m, %d corrections" % [_who(id).health.current, _who(id).global_position.x - stood.x, there.corrections])
	_check("and both agree where", (there.places[id] as Vector3).distance_to(_who(id).motor.data.position) < 0.05, there.places)

	# A satchel under your own feet.
	await _set_up({1: near + Vector3(16, 0, 0), id: near}, {1: JUNKRAT, id: JUNKRAT})
	var peak := await _satchel_jump(id)
	there = await _ask(id)
	_check("client satchel launch without corrections", peak > 1.5 and there.corrections == 0, "%.1f m up, %d corrections" % [peak, there.corrections])
	_check("both see one explosion", there.seen.get("%d:satchel_exploded" % id, 0) == 1
			and _bench.seen.get("%d:satchel_exploded" % id, 0) == 1, there.seen)
	_check("the thrower is not hurt", _who(id).health.current == 5.0, _who(id).health.current)

	# A satchel at the host's feet, then one of the host's at the client's.
	await _set_up({1: close, id: near}, {1: JUNKRAT, id: JUNKRAT})
	peak = await _satchel_at(id, 1)
	there = await _ask(id)
	_check("client satchel throws the host without harm or hit marker", _who(1).health.current == 5.0 and peak > 0.5 and there.hits == 0,
			"health %.1f, %.1f m up, %d hits" % [_who(1).health.current, peak, there.hits])
	await _set_up({1: near, id: close}, {1: JUNKRAT, id: JUNKRAT})
	peak = await _satchel_at(1, id)
	there = await _ask(id)
	_check("host satchel throws the client without harm", there.hurt == 0 and _who(id).health.current == 5.0 and peak > 0.5, "%.1f m up, hurt %d times" % [peak, there.hurt])
	_check("and both agree where they landed", (there.places[id] as Vector3).distance_to(_who(id).motor.data.position) < 0.05, there.places)

	await _set_up({1: close, id: near}, {1: JUNKRAT, id: JUNKRAT})
	_who(1).health.current = 0.25
	var kills: int = _net.roster[id].kills
	await _satchel_at(id, 1)
	_check("a satchel kills nobody, however weak", _net.roster[id].kills == kills and _who(1).health.current == 0.25, _net.roster)

	# A katana block: part of the pellets come back, and the block survives.
	await _set_up({1: close, id: near}, {1: ORIGINAL, id: JUNKRAT})
	await _set_up({1: close, id: near}, {1: SWORD, id: JUNKRAT})
	_bench.order({"aim": id, "hold": BLOCK})
	await _wait(0.4)
	var deaths: int = _net.roster[id].deaths
	_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE})
	await _wait(0.2)
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(0.1)
	var paid := _who(1).stamina.maximum() - _who(1).stamina.current
	_check("a block stops a blast and lasts", _who(1).health.current == 5.0 and _who(1).weapons.data.blocking and paid > 10.0 and paid < 45.0,
			"%.0f stamina, health %.1f" % [paid, _who(1).health.current])
	# All of them together can kill whoever fired.
	_check("pellets come back", _who(id).health.current < 5.0 or _net.roster[id].deaths > deaths,
			"health %.1f, %d deaths" % [_who(id).health.current, _net.roster[id].deaths - deaths])

	# Changing class while a satchel is out.
	await _set_up({1: close, id: near}, {1: GUN, id: JUNKRAT})
	_bench.order.rpc_id(id, {"yaw": PI, "hold": SATCHEL})
	await _wait(0.3)
	_bench.order.rpc_id(id, {"tap": ORIGINAL})
	await _wait(1.0)
	there = await _ask(id)
	_check("changing class takes the satchel away", there.shown[id].satchel == 0 and not there.shown[id].shotgun
			and not _who(id).weapons.holds_shotgun() and there.corrections == 0, there.shown[id])
	await _finish()


## A joined player hits the pen, and picks the butterfly knife.
func _pen() -> void:
	await _start(47899, ["Ann"])
	var id := _client()
	_find_lane()
	await _set_up({1: _lane + Vector3(6, 0, 0), id: _lane}, {1: InputCommand.Action.CLASS_RIFLE, id: InputCommand.Action.CLASS_RIFLE})
	_bench.change_build.rpc_id(id, {&"butterfly": true})
	_bench.order.rpc_id(id, {"tap": InputCommand.Action.TAKE_PEN})
	await _wait(0.8)
	_check("the host sees the butterfly knife", _who(id).weapons.data.kit == WeaponHolder.Kit.PEN and _who(id).build.butterfly, _who(id).weapons.kit_name())
	_who(id).health.current = 1.5
	_bench.order.rpc_id(id, {"tap": FIRE})
	await _wait(0.5)
	_check("the host sees the hit", _who(id).weapons.data.pen_tick > 5, _who(id).weapons.data.pen_tick)
	await _wait(1.6)
	var there := await _ask(id)
	_check("which is only for show", _who(id).health.current == 1.5 and there.shown[id].health == 1.5, [_who(id).health.current, there.shown[id].health])
	_check("and nothing had to be corrected", there.corrections <= 1, there.corrections)

	# Twice the recoil, worked out the same on both computers.
	_bench.change_build.rpc_id(id, {&"recoil": 200.0})
	_bench.order.rpc_id(id, {"tap": InputCommand.Action.TAKE_GUN})
	await _wait(0.8)
	_bench.order.rpc_id(id, {"hold": FIRE})
	await _wait(0.5)
	var climb := rad_to_deg(_who(id).weapons.data.recoil.y)
	_bench.order.rpc_id(id, {})
	await _wait(0.5)
	there = await _ask(id)
	_check("the host uses the joined player's recoil", _who(id).build.recoil[0] == 2.0 and climb > 6.0, "%.1f degrees" % climb)
	_check("without corrections", there.corrections <= 2, there.corrections)

	# The other way around: the joined player watches the host.
	_bench.order({"tap": InputCommand.Action.TAKE_PEN})
	await _wait(0.6)
	_bench.order({"tap": FIRE})
	await _wait(0.6)
	there = await _ask(id)
	_check("the joined player sees the host's hit", there.shown[1].kit == WeaponHolder.Kit.PEN and there.shown[1].pen_tick > 5, there.shown[1])
	await _finish()


## Weapons picked in the loadout menu, the scope's one bullet and damage numbers.
func _loadout() -> void:
	await _start(47894, ["Ann"])
	var id := _client()
	_find_lane()
	var near := _lane
	var close := _lane + Vector3(4, 0, 0)
	await _set_up({1: near + Vector3(16, 0, 0), id: near}, {1: GUN, id: InputCommand.Action.CLASS_RIFLE})
	var there := await _ask(id)
	_check("starts with the rifle", _who(id).weapons.allowed_kits() == [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.PEN] and there.corrections == 0, _who(id).weapons.allowed_kits())
	_bench.change_build.rpc_id(id, {&"kits": [WeaponHolder.Kit.SNIPER, WeaponHolder.Kit.SWORD]})
	await _wait(0.8)
	there = await _ask(id)
	_check("both computers use the picked weapons", _who(id).weapons.allowed_kits() == [WeaponHolder.Kit.SNIPER, WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN]
			and there.shown[id].kit == WeaponHolder.Kit.SNIPER and _who(id).weapons.data.kit == WeaponHolder.Kit.SNIPER
			and there.shown[id].ammo == 5 and there.corrections <= 1, "%s, %d corrections" % [there.shown[id], there.corrections])
	_bench.change_build.rpc_id(id, {&"kits": [WeaponHolder.Kit.SWORD, WeaponHolder.Kit.SWORD]})
	await _wait(0.6)
	_check("weapons that are not on offer are refused", _who(id).weapons.allowed_kits() == [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.PEN], _who(id).weapons.allowed_kits())
	_bench.change_build.rpc_id(id, {&"kits": [WeaponHolder.Kit.SNIPER, WeaponHolder.Kit.SWORD]})
	await _wait(0.6)

	# Through the scope at the host.
	await _set_up({1: close, id: near}, {1: GUN, id: InputCommand.Action.CLASS_RIFLE})
	var dealt: Array = []
	_who(id).weapons.damage_dealt.connect(func(amount: float, headshot: bool, _place: Vector3, _victim: int) -> void: dealt.append([amount, headshot]))
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK, "steady": true})
	await _wait(0.5)
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK | FIRE, "steady": true})
	await _wait(0.2)
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK, "steady": true})
	await _wait(0.4)
	there = await _ask(id)
	_check("a scoped shot takes 3 ticks from the host", absf(_who(1).health.current - 2.0) < 0.01 and dealt == [[3.0, false]], "%.1f left, %s" % [_who(1).health.current, dealt])
	_check("the shooter hears the number, and only they", there.seen.get("%d:damage_dealt" % id, 0) == 1 and there.numbers == [[3.0, false]], [there.seen, there.numbers])
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK, "steady": true, "height": 1.62})
	await _wait(0.6)
	_who(1).health.current = 5.0
	_who(id).health.current = 1.5
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK | FIRE, "steady": true, "height": 1.62})
	await _wait(0.2)
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(0.5)
	there = await _ask(id)
	_check("the kill fills them up to 4 ticks, on both computers", _who(id).health.current == 4.0 and there.shown[id].health == 4.0
			and _who(1).health.current == 5.0, [_who(id).health.current, there.shown[id].health])
	_check("one to the head kills", _net.roster[id].kills == 1 and there.numbers[-1] == [5.0, true], [_net.roster[id].kills, there.numbers])
	_check("all of it predicted", there.corrections <= 1, "%d corrections" % there.corrections)

	# The same shot again, now for the win.
	await _set_up({1: close, id: near}, {1: GUN, id: InputCommand.Action.CLASS_RIFLE})
	_net.roster[id].kills = 24
	_net.roster[id].score = 24
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK, "steady": true, "height": 1.62})
	await _wait(1.0)
	_bench.order.rpc_id(id, {"aim": 1, "hold": BLOCK | FIRE, "steady": true, "height": 1.62})
	await _wait(0.6)
	there = await _ask(id)
	_check("the winning bullet plays on the killer's computer only", _net.match_.rules.over and there.final and not _bench.describe().final,
			[_net.match_.rules.over, there.final])
	await _wait(4.5)
	there = await _ask(id)
	_check("and ends by itself", not there.final, "")
	await _finish()


## Throws at the ground, sets it off and returns the highest point reached.
func _satchel_jump(id: int) -> float:
	_bench.order.rpc_id(id, {"yaw": 0.0, "pitch": -1.5, "hold": SATCHEL})
	await _wait(0.8)
	_bench.order.rpc_id(id, {"yaw": 0.0, "pitch": -1.5})
	await _wait(0.2)
	_bench.order.rpc_id(id, {"yaw": 0.0, "pitch": -1.5, "hold": SATCHEL})
	return await _highest(id)


func _satchel_at(id: int, target: int) -> float:
	_bench.order.rpc_id(id, {"aim": target, "height": 0.2, "hold": SATCHEL})
	await _wait(0.8)
	_bench.order.rpc_id(id, {"aim": target})
	await _wait(0.2)
	_bench.order.rpc_id(id, {"aim": target, "hold": SATCHEL})
	return await _highest(target)


func _highest(id: int) -> float:
	var peak := 0.0
	for i: int in 150:
		await physics_frame
		peak = maxf(peak, _who(id).global_position.y)
	return peak


func _bad() -> void:
	await _start(47860, ["Ann"])
	var id := _client()
	_find_lane()
	_net.match_.fake_delay = Vector2(0.02, 0.05)
	_net.match_.fake_loss = 0.05
	_bench.bad_connection.rpc_id(id, Vector2(0.02, 0.05), 0.05)
	await _wait(1.5)
	await _set_up({1: _lane + Vector3(14, 0, 0), id: _lane}, {1: GUN, id: GUN})
	# The host runs side to side. The client aims at what it sees, with no lead.
	_who(1).health.current = 50.0  # Dying would move them.
	_bench.order({"yaw": PI / 2, "strafe": 40})
	await _wait(0.5)
	_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE, "steady": true})
	await _wait(0.7)
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(0.5)
	var there := await _ask(id)
	var shots: int = _bench.seen.get("%d:fired" % id, 0)
	_check("aiming at what you see hits a runner", there.hits >= roundi(shots * 0.7) and shots > 3,
			"%d of %d shots, %.1f ticks behind" % [there.hits, shots, there.view_delay])
	_check("others move smoothly", there.worst_step < 0.6, "largest step %.2f m" % there.worst_step)
	await _set_up({1: _lane + Vector3(18, 0, 0), id: _lane}, {1: GUN, id: SWORD})
	_bench.order.rpc_id(id, {"random": 9})
	await _wait(10.0)
	_bench.order.rpc_id(id, {})
	await _wait(1.5)
	there = await _ask(id)
	var off: float = (there.places[id] as Vector3).distance_to(_who(id).motor.data.position)
	_check("a bad connection still ends in the same place", off < 0.01, "%.4f m off, %d corrections" % [off, there.corrections])
	await _finish()


## A friend in another town: 60 to 90 ms each way, and some loss.
func _far() -> void:
	await _start(47930, ["Ann"])
	var id := _client()
	_find_lane()
	_net.match_.fake_delay = Vector2(0.06, 0.09)
	_net.match_.fake_loss = 0.02
	_bench.bad_connection.rpc_id(id, Vector2(0.06, 0.09), 0.02)
	await _wait(2.0)
	await _set_up({1: _lane + Vector3(14, 0, 0), id: _lane}, {1: GUN, id: GUN})
	_who(1).health.current = 50.0
	_bench.order({"yaw": PI / 2, "strafe": 40})
	await _wait(0.8)
	_bench.order.rpc_id(id, {"aim": 1, "hold": FIRE, "steady": true})
	await _wait(0.9)
	_bench.order.rpc_id(id, {"aim": 1})
	await _wait(0.8)
	var there := await _ask(id)
	var shots: int = _bench.seen.get("%d:fired" % id, 0)
	_check("far away: aiming at what you see hits a runner", there.hits >= roundi(shots * 0.7) and shots > 3, "%d of %d shots" % [there.hits, shots])
	_check("far away: others move smoothly", there.worst_step < 0.6, "largest step %.2f m" % there.worst_step)
	await _set_up({1: _lane + Vector3(2.2, 0, 0), id: _lane}, {1: SWORD, id: SWORD})
	_bench.order({"yaw": -PI / 2})
	_bench.order.rpc_id(id, {"aim": 1, "hold": GRAPPLE})
	await _wait(1.2)
	there = await _ask(id)
	_check("far away: a backstab kills", there.kills == 1, "%d kills, %d hits" % [there.kills, there.hits])
	await _set_up({1: _lane + Vector3(18, 0, 0), id: _lane}, {1: GUN, id: SWORD})
	_bench.order({})
	_bench.order.rpc_id(id, {"random": 5})
	await _wait(8.0)
	_bench.order.rpc_id(id, {})
	await _wait(1.8)
	there = await _ask(id)
	var off: float = (there.places[id] as Vector3).distance_to(_who(id).motor.data.position)
	_check("far away: ends in the same place", off < 0.01 and _net.roster.size() == 2, "%.4f m off, %d corrections in 8 s" % [off, there.corrections])
	await _finish()


class FakeGateway:
	func is_valid_gateway() -> bool: return true


## Stands in for the router, so tests never touch the real one.
class FakeRouter:
	var answers: bool = true
	var outside: String = "81.2.69.142"
	var taken: Array = []
	var only_forever: bool = false
	var ports: Dictionary = {}
	func discover(_time: int, _ttl: int, _filter: String) -> int:
		OS.delay_msec(200)
		return UPNP.UPNP_RESULT_SUCCESS if answers else UPNP.UPNP_RESULT_NO_DEVICES
	func get_device_count() -> int: return 1
	func get_gateway() -> Object: return FakeGateway.new()
	func query_external_address() -> String: return outside
	func add_port_mapping(out: int, inside: int, _name: String, protocol: String, seconds: int) -> int:
		if out in taken or protocol != "UDP" or (only_forever and seconds > 0):
			return UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING
		ports[out] = inside
		return UPNP.UPNP_RESULT_SUCCESS
	func delete_port_mapping(out: int, _protocol: String) -> int:
		ports.erase(out)
		return UPNP.UPNP_RESULT_SUCCESS


func _door() -> void:
	var door: NetDoor = _net.door
	var router := FakeRouter.new()
	door.make_router = func() -> Object: return router
	_net.announce = false
	_net.host(47940)
	_check("hosting on Wi-Fi opens nothing", door.status == NetDoor.Status.SHUT and router.ports.is_empty(), router.ports)
	var before := Time.get_ticks_msec()
	_net.host_online()
	_check("asking the router does not freeze the game", Time.get_ticks_msec() - before < 100 and door.status == NetDoor.Status.OPENING, Time.get_ticks_msec() - before)
	await _wait(0.8)
	_check("then friends get an address", door.status == NetDoor.Status.OPEN and door.address == "81.2.69.142:%d" % _net.port and router.ports == {_net.port: _net.port}, door.address)
	door._renew_in = 0.0
	await _wait(0.8)
	_check("it is renewed in long games", door.status == NetDoor.Status.OPEN and router.ports.size() == 1 and door._renew_in > 1000.0, router.ports)
	_net.leave()
	await _wait(0.5)
	_check("leaving shuts the port", router.ports.is_empty() and door.status == NetDoor.Status.SHUT and door.address.is_empty(), router.ports)
	router.taken = [47940]
	router.only_forever = true
	_net.host(47940)
	_net.host_online()
	await _wait(0.8)
	_check("a taken port uses the next one", router.ports == {47941: 47940} and door.address.ends_with(":47941"), "%s %s" % [door.address, router.ports])
	_net.leave()
	_net.host(47940)
	_net.host_online()
	await _wait(0.05)
	_net.leave()
	await _wait(0.8)
	_check("leaving while it opens leaves nothing open", router.ports.is_empty() and door.status == NetDoor.Status.SHUT, router.ports)
	for outside: String in ["100.70.1.2", "192.168.1.5", "10.0.0.1", "172.20.0.1", ""]:
		router.outside = outside
		_net.host(47940)
		_net.host_online()
		await _wait(0.5)
		_check("shared address '%s' is explained" % outside, door.status == NetDoor.Status.FAILED and door.problem.contains("provider" if outside else "did not say") and router.ports.is_empty() and _net.is_host(), door.problem)
	router.answers = false
	_net.host_online()
	await _wait(0.6)
	_check("no answer is explained, and the game goes on", door.status == NetDoor.Status.FAILED and door.problem.contains("UPnP") and _net.is_host(), door.problem)
	_net.leave()
	for case: Array in [["81.2.69.142:47801", ["81.2.69.142", 47801]], ["  81.2.69.142 ", ["81.2.69.142", 47800]], ["my.host.net:9", ["my.host.net", 9]],
			["1.2.3.4:abc", []], ["1.2.3.4:99999", []], ["", []], ["not an address", []]]:
		_check("reads '%s'" % case[0], NetDoor.read_address(case[0], 47800) == case[1], NetDoor.read_address(case[0], 47800))
	await _wait(0.5)


## A client rides the long ramp of Slipstream.
func _surf() -> void:
	await _start(47970, ["Ann"])
	_net.start_match(Mode.FREE_FOR_ALL, 4)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 2:
			break
	await _wait(1.0)
	var id := _client()
	for steer: float in [0.0, -0.45, 1.0]:
		_bench.order.rpc_id(id, {"yaw": 0.0})
		_put(id, Vector3(24.2, 13.6, 36))
		await _wait(0.1)
		_bench.order.rpc_id(id, {"yaw": 0.0, "move": Vector2(steer, 0.0)})
		_bench.clear_counts.rpc()
		var surfed := 0
		for i: int in 80:
			await physics_frame
			surfed += 1 if _who(id).motor.data.surf_normal != Vector3.ZERO else 0
		_bench.order.rpc_id(id, {})
		# Long enough to have come to rest, as the two games are a moment apart.
		await _wait(2.5)
		var there := await _ask(id)
		var apart: float = there.places[id].distance_to(_who(id).motor.data.position)
		_check("surfing is predicted, steering %.2f" % steer, there.corrections <= 1 and (surfed > 5 or steer > 0.0)
				and apart < 0.01, "%d ticks on the ramp, %d corrections, %.3f m apart, %.1f m/s" % [
				surfed, there.corrections, apart, _who(id).motor.data.velocity.length()])
	# Into the curved wall at the end of the bend, and up.
	_bench.order.rpc_id(id, {"yaw": -PI * 0.5})
	_put(id, Vector3(27.0, 0.05, 22.0))
	await _wait(0.2)
	_bench.order.rpc_id(id, {"yaw": -PI * 0.5, "move": Vector2(0, 1)})
	_who(id).motor.data.velocity = Vector3(18, 0, 0)
	await _wait(0.1)
	_who(id).motor.data.velocity = Vector3(18, 0, 0)
	await _wait(0.1)
	_bench.clear_counts.rpc()
	var top := 0.0
	for i: int in 80:
		await physics_frame
		top = maxf(top, _who(id).motor.data.position.y)
	_bench.order.rpc_id(id, {})
	await _wait(2.0)
	var after := await _ask(id)
	_check("a curved ramp is predicted", top > 7.0 and after.corrections <= 1 and after.places[id].distance_to(_who(id).motor.data.position) < 0.01,
			"%.1f m up, %d corrections" % [top, after.corrections])
	_net.next_map = 0
	await _finish()


func _play(mode: int, map: int) -> void:
	_net.start_match(mode, map)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 3 and _net.match_.rules.mode == mode:
			break
	await _wait(0.5)


## The modes in net/modes: what the host decides is on every screen.
func _modes() -> void:
	await _start(48071, ["Ann", "Bob"])
	await _play(Mode.ARSENAL, 0)
	var ann := _client(0)
	var bob := _client(1)
	_bench.bad_connection.rpc(Vector2(0.03, 0.05), 0.02)
	_net.roster[ann].score = 2
	_net.share_roster_soon()
	await _wait(1.0)
	var there := await _ask(ann)
	var other := await _ask(bob)
	_check("the next weapon is in hand, for everyone to see", there.shown[ann].kit == WeaponHolder.Kit.SHOTGUN and other.shown[ann].kit == WeaponHolder.Kit.SHOTGUN and there.shown[bob].kit == WeaponHolder.Kit.GUN, [there.shown[ann].kit, other.shown[ann].kit])
	_bench.clear_counts.rpc()
	_bench.order.rpc_id(ann, {"tap": InputCommand.Action.TAKE_GUN})
	await _wait(0.5)
	_bench.order.rpc_id(ann, {})
	there = await _ask(ann)
	_check("nobody changes it, and the client knows that by itself", there.shown[ann].kit == WeaponHolder.Kit.SHOTGUN and there.corrections == 0, [there.shown[ann].kit, there.corrections])
	await _play(Mode.CROWN, 0)
	_put(ann, _net.match_.rules.extra.home())
	await _wait(1.0)
	there = await _ask(bob)
	_check("everyone sees who wears the crown", there.rules[-1][0] == 1 and there.rules[-1][1] == ann, there.rules[-1])
	await _play(Mode.ZONES, 3)
	_put(ann, _net.match_.rules.extra.places()[0])
	await _wait(4.8)
	there = await _ask(bob)
	_check("and who has a zone", there.rules[-1] == _net.match_.rules.extra.pack() and there.rules[-1][0][0] == _net.team_of(ann), there.rules[-1])
	await _play(Mode.OUTBREAK, 0)
	there = await _ask(ann)
	_check("nobody is infected at first", there.team == 1 and there.rules[-1][0] > 5, there.rules[-1])
	_net.match_.rules.extra._ticks = 2
	await _wait(0.8)
	var teams := [_net.team_of(1)]
	for id: int in [ann, bob]:
		there = await _ask(id)
		teams.append(there.team)
		_check("infected means katana", (there.shown[id].kit == WeaponHolder.Kit.SWORD) == (there.team == 2), [there.team, there.shown[id].kit])
	_check("then one is", teams.count(2) == 1 and there.rules[-1][0] == 0, teams)
	_check("packets stay in one piece", _net.match_.largest_packet < 1390, "%d bytes" % _net.match_.largest_packet)
	_net.next_mode = 0
	_net.next_map = 0
	await _finish()


## Bedlam: several balls in the air at once, and the snitch ends it.
func _bedlam() -> void:
	await _start(48070, ["Ann", "Bob"])
	_net.start_match(Mode.BEDLAM, 0)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 3:
			break
	var ann := _client(0)
	var bob := _client(1)
	_bench.bad_connection.rpc(Vector2(0.03, 0.05), 0.02)
	var rules: Object = _net.match_.rules
	var balls: Array = rules.bedlam.bludgers
	var snitch: Object = rules.bedlam.snitch
	for i: int in 600:
		await physics_frame
		if balls.all(func(ball: Object) -> bool: return ball._flight.flying and ball._flight.velocity.length() > 5.0):
			break
	for id: int in [1, ann, bob]:
		_put(id, _net.match_.points.home_spawns(_net.team_of(id))[0])
	await _wait(1.0)
	var there := await _ask(ann)
	# Shown a little late, so a fast one is a few metres further on already.
	var off: float = range(balls.size()).map(func(i: int) -> float: return there.balls[i][2].distance_to(balls[i].position) if balls[i].stage == Stage.LOOSE else 0.0).max()
	_check("a client sees every ball fly", there.balls.size() == balls.size() + 1 and off < 8.0 and there.balls[-1][0] == Stage.LOOSE, "%.1f m" % off)
	_bench.clear_counts.rpc()
	await _wait(0.2)
	if _who(ann).weapons.has_core():  # One flew into their arms.
		rules.on_gone(ann, Vector3(0, 5, 0))
		_who(ann).weapons.lose_core()
		await _wait(0.5)
	var free: Object = balls.filter(func(ball: Object) -> bool: return ball.stage == Stage.LOOSE)[0]
	var which := balls.find(free)
	free._catch(ann, _who(ann))
	await _wait(0.8)
	there = await _ask(ann)
	var other := await _ask(bob)
	_check("ann has one, and everyone knows which", there.core[3] > 0 and there.balls[which][1] == ann and other.balls[which][1] == ann, [there.balls[which], other.balls[which]])
	_bench.order.rpc_id(ann, {"tap": FIRE, "yaw": 0.4, "pitch": 0.3})
	await _wait(0.5)
	there = await _ask(ann)
	_check("throws it", free.holder != ann and there.core[3] <= 0 and there.seen.get("%d:core_thrown" % ann, 0) == 1, [free.holder, there.core])
	_bench.order.rpc_id(ann, {})
	var ring: Node3D = free.hoop_to_score_in(_net.team_of(bob))
	if _who(bob).weapons.has_core():
		rules.on_gone(bob, Vector3(0, 5, 0))
		_who(bob).weapons.lose_core()
	var ball: Object = balls.filter(func(one: Object) -> bool: return one.stage == Stage.LOOSE)[0]
	ball._catch(bob, _who(bob))
	var out := Vector3(0, 0, signf(ring.global_position.z))
	rules.on_thrown(ring.global_position - out * 6.0, out * 36.0, bob)
	_who(bob).weapons.lose_core()
	await _wait(0.7)
	there = await _ask(ann)
	_check("a goal is seen by all, and nobody is sent home", there.rules[4][_net.team_of(bob)] == 1 and there.roster[bob].score == 1 and there.balls[balls.find(ball)][0] == Stage.SCORED, there.rules[4])
	_check("packets with all of it fit in one piece", _net.match_.largest_packet < 1390, "%d bytes" % _net.match_.largest_packet)
	snitch._dart_wait = 1000
	for i: int in 60:
		if rules.over:
			break
		_put(ann, snitch.position - Vector3.UP)
		await physics_frame
	await _wait(0.6)
	other = await _ask(bob)
	_check("whoever has the snitch wins for their side, on every screen", other.rules[0] and other.rules[3] == _net.team_of(ann) and other.balls[-1][1] == ann, other.rules.slice(0, 5))
	_net.next_mode = 0


## Bomb defusal: a client walks as slowly as the host thinks, plants, and waits
## for the next round after dying.
func _bomb() -> void:
	await _start(48020, ["Ann", "Bob"])
	_net.match_.rules.tuning.bomb_after_time = 1.0
	_net.start_match(Mode.BOMB, range(Maps.ALL.size()).filter(func(i: int) -> bool: return Maps.ALL[i].plays.has(&"bomb"))[0])
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 3:
			break
	var ann := _client(0)
	var bob := _client(1)
	_bench.bad_connection.rpc(Vector2(0.03, 0.05), 0.02)
	var bomb: Object = _net.match_.rules.bomb
	# Ann should attack, whichever side she is on.
	for i: int in 300:
		await physics_frame
		if bomb.stage == 0 and bomb.ticks_left > 200 and not bomb.practice:
			break
	bomb.attackers = _net.team_of(ann)
	bomb.ticks_left = 150
	_net.match_._kick_off()
	await _wait(1.0)
	_bench.clear_counts.rpc()
	_bench.order.rpc_id(ann, {"move": Vector2(0, 1)})
	var fast := 0.0  # There may be a wall further on.
	for i: int in 156:
		await physics_frame
		fast = maxf(fast, MovementMotor.flatten(_who(ann).motor.data.velocity).length())
	var there := await _ask(ann)
	_check("a client knows the round", there.rules[10 + 1][0] == bomb.stage and bomb.stage == 1, there.rules)
	_check("and runs at the same slow speed", there.corrections <= 1 and fast > 3.0 and fast < 5.0, [there.corrections, fast])
	_bench.order.rpc_id(ann, {})
	bomb.carrier = ann
	_put(ann, bomb.site_place(0) + Vector3(-3.5, 0.1, -2.5))
	await _wait(0.8)
	_bench.clear_counts.rpc()
	_bench.order.rpc_id(ann, {"hold": InputCommand.Action.USE, "move": Vector2(0, 1)})
	await _wait(1.5)
	there = await _ask(ann)
	_check("stands still while planting, without corrections", bomb.acting == ann and there.corrections <= 1, [bomb.acting, there.corrections])
	await _wait(2.4)
	there = await _ask(bob)
	_check("it is down for everyone", bomb.stage == 2 and there.rules[11][0] == 2 and there.rules[11][5].distance_to(bomb.place) < 0.01, there.rules)
	_check("everyone hears where", there.news.any(func(text: String) -> bool: return text.contains("down at A")), there.news)
	_bench.order.rpc_id(ann, {})
	# Someone dies and stays out.
	var killer: int = [1, bob].filter(func(id: int) -> bool: return _net.team_of(id) != _net.team_of(ann))[0]
	_net.match_._set_acting(killer)
	_who(ann).health.apply_damage(99.0)
	_net.match_._set_acting(0)
	await _wait(1.0)
	there = await _ask(ann)
	_check("the dead stay out on their screen too", there.shown[ann].health <= 0.0 and there.rules[11][0] == 2, there.shown[ann])
	_check("and the bomb ticks on", bomb.stage == 2, bomb.stage)
	bomb.ticks_left = 3
	await _wait(1.8)
	there = await _ask(ann)
	_check("the next round has everyone back", there.shown[ann].health > 0.0 and there.rules[11][1] == 2 and there.rules[4][_net.team_of(ann)] == 1, there.rules)
	_net.next_mode = 0
	_net.next_map = 0
	await _finish()


## Breach over a slow connection: arming and defusing.
## Teammates are where they really are, and enemies only there after they fired.
func _minimap() -> void:
	await _start(48230, ["Ann", "Bob"])
	await _play(Mode.TEAM_FIGHT, 0)
	var ids: Array = _net.match_.players.keys()
	# Someone who has both a teammate and an enemy, seen from another game than the host's.
	var me: int = ids.filter(func(id: int) -> bool: return id != 1 and ids.any(func(other: int) -> bool: return other != id and _net.team_of(other) == _net.team_of(id)))[0]
	var mate: int = ids.filter(func(id: int) -> bool: return id != me and _net.team_of(id) == _net.team_of(me))[0]
	var enemy: int = ids.filter(func(id: int) -> bool: return _net.team_of(id) != _net.team_of(me))[0]
	_find_lane()
	await _set_up({me: _lane, mate: _lane + Vector3(6, 0, 2), enemy: _lane + Vector3(14, 0, -2)},
			{me: InputCommand.Action.TAKE_GUN, mate: InputCommand.Action.TAKE_GUN, enemy: InputCommand.Action.TAKE_GUN})
	_bench.bad_connection.rpc(Vector2(0.03, 0.05), 0.02)
	_bench.order.rpc_id(mate, {"yaw": 1.2})
	await _wait(1.2)
	var signs: Array = (await _ask(me)).minimap
	var mates := signs.filter(func(one: Array) -> bool: return one[0] == 1)
	var at: Vector3 = _who(mate).global_position
	_check("the teammate is in the right place", mates.size() == 1 and mates[0][1].distance_to(at) < 0.1, [mates, at])
	_check("looks the right way, and has a name", mates.size() == 1 and absf(angle_difference(mates[0][2], 1.2)) < 0.05 and mates[0][3] == _net.name_of(mate), mates)
	_check("the enemy is not there", not signs.any(func(one: Array) -> bool: return one[0] == 2), signs)
	_bench.order.rpc_id(mate, {"yaw": 1.2, "hold": FIRE})
	_bench.order.rpc_id(enemy, {"yaw": PI, "hold": FIRE})
	await _wait(0.5)
	signs = (await _ask(me)).minimap
	var enemies := signs.filter(func(one: Array) -> bool: return one[0] == 2)
	_check("the enemy is, once it fires", enemies.size() == 1 and enemies[0][1].distance_to(_who(enemy).global_position) < 0.1, [enemies, _who(enemy).global_position])
	_bench.order.rpc_id(mate, {})
	_bench.order.rpc_id(enemy, {})
	await _wait(1.6)
	signs = (await _ask(me)).minimap
	_check("and gone a second later", signs.filter(func(one: Array) -> bool: return one[0] != 0).size() == 1, signs)
	await _finish()


func _breach() -> void:
	await _start(48210, ["Ann", "Bob"])
	_net.start_match(Mode.BREACH, 0)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 3:
			break
	var ann := _client(0)
	var bob := _client(1)
	_bench.bad_connection.rpc(Vector2(0.03, 0.05), 0.02)
	var rules: Object = _net.match_.rules
	var breach: Object = rules.breach
	var tuning: MatchTuning = rules.tuning
	var team: int = _net.team_of(ann)
	breach.attackers = team
	for i: int in 400:
		await physics_frame
		if breach.stage == 1:
			break
	for id: int in [1, bob]:
		_put(id, _net.match_.points.home_spawns(_net.team_of(id))[0])
	_put(ann, breach.place(1))
	await _wait(1.5)
	var there := await _ask(ann)
	var other := await _ask(bob)
	_check("a client arms it, and both see how far it is", breach.progress[1] > 0 and there.rules[11][5][1] > 0 and other.rules[11][5][1] > 0 and there.rules[11][2] == team, there.rules[11])
	await _wait(tuning.arm_time - 1.5 + 0.4)
	there = await _ask(ann)
	other = await _ask(bob)
	_check("armed for everyone", breach.stage == 2 and breach.armed_by == ann and there.rules[11][0] == 2 and other.rules[11][3] == 1, other.rules[11])
	_check("the same clock", absi(there.rules[1] - rules.seconds_left) <= 1, [there.rules[1], rules.seconds_left])
	_check("points and news for it", other.roster[ann].arms == 1 and other.news.any(func(text: String) -> bool: return text.contains("armed the charge at B")), other.news)
	# Someone of the other team defuses it.
	var enemy: int = [1, bob].filter(func(id: int) -> bool: return _net.team_of(id) != team)[0]
	_put(ann, _net.match_.points.home_spawns(team)[1])
	_put(enemy, breach.place(1))
	await _wait(tuning.defuse_time + 0.5)
	there = await _ask(ann)
	_check("the other team defuses it", breach.stage == 3 and there.rules[11][7] == 2 and there.rules[11][9] == enemy and there.rules[4][3 - team] == 1, [there.rules[11], there.rules[4]])
	_check("and that counts", there.roster[enemy].defuses == 1, there.roster[enemy])
	await _wait(tuning.breach_pause + 0.5)
	there = await _ask(ann)
	_check("the next round, with the sides changed", there.rules[11][1] == 2 and there.rules[11][2] == 3 - team and there.rules[11][0] == 0, there.rules[11])
	_check("she is home again, and in the same place for both", there.places[ann].distance_to(_who(ann).motor.data.position) < 0.05
			and signf(_who(ann).motor.data.position.z) == signf(_net.match_.points.flag(team).z), there.places)
	await _finish()


func _core() -> void:
	await _start(48010, ["Ann", "Bob"])
	_net.start_match(Mode.CORE, 0)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 3:
			break
	var ann := _client(0)
	var bob := _client(1)
	_bench.bad_connection.rpc(Vector2(0.03, 0.05), 0.02)
	var rules: Object = _net.match_.rules
	var core: Object = rules.core
	var middle: Vector3 = _net.match_.points.core_start
	for i: int in 400:
		await physics_frame
		if core.stage == Stage.LOOSE:
			break
	for id: int in [1, bob]:
		_put(id, _net.match_.points.home_spawns(_net.team_of(id))[0])
	await _wait(0.6)
	var there := await _ask(ann)
	_check("a client sees the core lie there", there.core[0] == Stage.LOOSE and there.core[2].distance_to(core.position) < 0.05, there.core)
	_put(ann, middle)
	await _wait(0.6)
	there = await _ask(ann)
	var other := await _ask(bob)
	_check("takes it, and everyone knows", core.holder == ann and there.core[3] > 0 and other.core[1] == ann and not other.core[4], [there.core, other.core])
	_check("both hear it", there.seen.get("%d:core_taken" % ann, 0) == 1 and other.seen.get("%d:core_taken" % ann, 0) == 1, there.seen)
	_put(ann, _net.match_.points.home_spawns(_net.team_of(ann))[1])
	await _wait(0.6)
	_bench.clear_counts.rpc()
	await _wait(0.2)
	_bench.order.rpc_id(ann, {"tap": FIRE, "yaw": 0.4})
	await _wait(0.25)
	_bench.order.rpc_id(ann, {"yaw": 0.4})
	await _wait(2.6)
	there = await _ask(ann)
	other = await _ask(bob)
	_check("throws it, predicted", core.holder != ann or core.stage != Stage.CARRIED or there.seen.get("%d:core_thrown" % ann, 0) == 1, there.core)
	_check("without corrections", there.corrections <= 1, there.corrections)
	_check("others see the throw", other.seen.get("%d:core_thrown" % ann, 0) == 1, other.seen)
	_check("it lies in the same place for all", there.core[2].distance_to(core.position) < 0.1 and other.core[2].distance_to(core.position) < 0.1, [core.position, there.core[2], other.core[2]])
	# Knocked out of the hands, then a goal by someone else.
	_put(ann, core.position - Vector3.UP * 0.25)
	await _wait(0.8)
	_check("picks it up again", core.holder == ann, core.stage)
	_net.match_._set_acting(1 if _net.team_of(1) != _net.team_of(ann) else bob)
	_who(ann).health.apply_damage(2.0)
	_net.match_._set_acting(0)
	_put(ann, _net.match_.points.home_spawns(_net.team_of(ann))[2])
	await _wait(0.6)
	there = await _ask(ann)
	_check("a hit takes it away on their screen too", there.core[3] <= 0 and there.seen.get("%d:core_lost" % ann, 0) == 1 and there.core[0] == Stage.LOOSE, there.core)
	_put(bob, core.position - Vector3.UP * 0.25)
	await _wait(0.5)
	_check("bob has it", core.holder == bob, core.holder)
	var ring: Node3D = core.hoop_to_score_in(_net.team_of(bob))
	core.on_thrown(ring.global_position - Vector3(0, 0, signf(ring.global_position.z) * 6.0), Vector3(0, 0, signf(ring.global_position.z) * 36.0), bob)
	_who(bob).weapons.lose_core()
	await _wait(0.7)
	there = await _ask(ann)
	_check("a goal is seen by all", core.stage == Stage.SCORED and there.core[0] == Stage.SCORED and there.rules[4][_net.team_of(bob)] == 1 and there.roster[bob].score == 1, there.rules)
	_bench.order.rpc_id(ann, {"move": Vector2(0, 1)})
	await _wait(3.0)
	there = await _ask(ann)
	var home: Array = _net.match_.points.home_spawns(_net.team_of(ann))
	_check("then they wait at home, even with a key held", core.stage == Stage.WAITING and home.any(func(spot: Vector3) -> bool: return spot.distance_to(there.places[ann]) < 0.3), there.places[ann])
	_bench.clear_counts.rpc()
	await _wait(4.0)
	_bench.order.rpc_id(ann, {})
	await _wait(1.0)
	there = await _ask(ann)
	_check("and run off together, predicted", there.places[ann].distance_to(_who(ann).motor.data.position) < 0.01 and there.corrections <= 2, "%d corrections" % there.corrections)
	_net.next_mode = 0
	_net.next_map = 0
	await _finish()


## Changing sides, a pass to a friend and the grapple, over a slow connection.
## The core flies by itself, and a client sees the same place and the same way.
func _flying() -> void:
	await _start(48040, ["Ann"])
	_net.start_match(Mode.CORE, 0)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 2:
			break
	var ann := _client(0)
	_bench.bad_connection.rpc(Vector2(0.03, 0.05), 0.02)
	var core: Object = _net.match_.rules.core
	core.tuning.idle_time = 0.5
	for i: int in 900:
		await physics_frame
		if core.is_flying():
			break
	await _wait(2.0)
	var been: PackedVector3Array = []
	for i: int in 90:
		await physics_frame
		been.append(core.position)
	var there := await _ask(ann)
	for i: int in 30:
		been.append(core.position)
		await physics_frame
	var closest := INF
	for i: int in been.size() - 1:
		closest = minf(closest, Geometry3D.get_closest_point_to_segment(there.core[2], been[i], been[i + 1]).distance_to(there.core[2]))
	_check("a client sees it fly the same way", core.is_flying() and closest < 0.5, [closest, there.core[2], core.position])
	_check("and knows the route", there.rules[10][0].size() > 0 and there.rules[10][1].size() > 0, there.rules[10])
	_put(ann, core.position + core._ball.velocity * 0.05 - Vector3.UP)
	await _wait(0.5)
	there = await _ask(ann)
	_check("a client can catch it", core.holder == ann and there.core[1] == ann and there.rules[10][0].is_empty(), [core.holder, there.core])
	_stop_children()


func _passing() -> void:
	await _start(48030, ["Ann", "Bob"])
	_net.start_match(Mode.CORE, 0)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 3:
			break
	var ann := _client(0)
	var bob := _client(1)
	var core: Object = _net.match_.rules.core
	GameSettings.slide(GameSettings.CATCH_REACH, 4.0)
	_net.roster[ann].earned = 10000
	_net._share_roster()
	await _wait(0.2)
	_bench.change_build.rpc_id(ann, {})
	_bench.order.rpc_id(ann, {"tap": AVATAR})
	for i: int in 400:
		await physics_frame
		if core.stage == Stage.LOOSE:
			break
	# All three on one side, asked for by the clients themselves.
	for id: int in [ann, bob]:
		if _net.team_of(id) != _net.team_of(1):
			_bench.switch_team.rpc_id(id)
	await _wait(0.6)
	var there := await _ask(ann)
	_check("clients change sides, all on one", [ann, bob].all(func(id: int) -> bool: return _net.team_of(id) == _net.team_of(1)) and there.team == _net.team_of(1), there.team)
	_check("the host's settings reach them", there.rules[9] == core.pack_help() and there.rules[9][0] == 4.0, there.rules[9])
	_bench.bad_connection.rpc(Vector2(0.03, 0.05), 0.02)
	# A big floor in the sky, the same for everyone.
	_bench.add_floor.rpc(Vector3(0, 59, 0), Vector3(120, 1, 120))
	var field := Vector3(0, 60.03, 0)
	_put(1, field + Vector3(40, 0, 40))
	_put(bob, field + Vector3(3.5, 0, -14))
	_put(ann, field)
	core._let_loose(field + Vector3.UP, Vector3.ZERO, 0.0, 0.0)
	await _wait(1.0)
	_check("ann has it", core.holder == ann, core.holder)
	_bench.order.rpc_id(ann, {"yaw": -0.08, "pitch": 0.08})
	await _wait(0.4)
	_bench.clear_counts.rpc()
	await _wait(0.2)
	_bench.order.rpc_id(ann, {"tap": FIRE, "yaw": -0.08, "pitch": 0.08})
	await _wait(0.15)
	_bench.order.rpc_id(ann, {"yaw": -0.08, "pitch": 0.08})
	await _wait(1.2)
	there = await _ask(ann)
	_check("a pass well beside bob is caught", core.holder == bob and there.core[1] == bob, [core.holder, core.position])
	_check("the thrower needs no corrections", there.corrections <= 1, there.corrections)
	# Bob loses it, and ann's grapple brings it.
	core.on_gone(bob, field)
	_who(bob).weapons.lose_core()
	_put(bob, field + Vector3(-40, 0, 40))
	core._let_loose(field + Vector3(0, 0.3, -14), Vector3.ZERO, 0.0, 0.0)
	await _wait(1.0)
	_bench.clear_counts.rpc()
	await _wait(0.2)
	var aim := {"at": core.position}
	_bench.order.rpc_id(ann, aim)
	await _wait(0.2)
	_bench.order.rpc_id(ann, aim.merged({"tap": GRAPPLE}))
	await _wait(0.1)
	_bench.order.rpc_id(ann, aim)
	await _wait(1.2)
	there = await _ask(ann)
	_check("the grapple brings the core to a client", core.holder == ann and there.core[3] > 0, [core.holder, core.position])
	_check("who saw it at once", there.seen.get("%d:core_hooked" % ann, 0) == 1 and there.corrections <= 2, [there.seen, there.corrections])
	_check("and stayed where they were", _who(ann).motor.data.position.distance_to(field) < 0.5, _who(ann).motor.data.position)
	GameSettings._config = null
	_net.next_mode = 0
	_net.next_map = 0
	await _finish()


## Holds the host up until the others have the map.
class SlowScreen:
	extends LoadingScreen

	var match_: Node
	var waited_for: int = 0

	func _load(path: String, mine: int) -> PackedScene:
		for i: int in 900:
			waited_for = match_._early.size()
			if waited_for == 2:
				break
			await get_tree().process_frame
		return await super(path, mine)


## The others can have the next map before the host does.
func _loading() -> void:
	await _start(47990, ["Ann", "Bob"])
	var usual: Node = _net.loading
	var slow := SlowScreen.new()
	slow.match_ = _net.match_
	_net.add_child(slow)
	slow.at_once = false
	_net.loading = slow
	var map: int = range(1, Maps.ALL.size()).filter(func(i: int) -> bool: return Maps.ALL[i].plays.has(&"free"))[0]
	_net.start_match(Mode.FREE_FOR_ALL, map)
	await slow.finished
	_check("the others wait for a host that is still loading", slow.waited_for == 2, slow.waited_for)
	await _wait(1.0)
	_check("and are all let in after that", _net.match_.running and _net.match_.players.size() == 3, _net.match_.players.size())
	var there := await _ask(_client(0))
	_check("who play there too", there.map == Maps.path_of(map) and there.places.size() == 3, there.map)
	_net.loading = usual
	slow.queue_free()
	await _finish()


## Another mode and map in the middle of a game, played by everyone.
func _match() -> void:
	await _start(47950, ["Ann", "Bob"])
	_net.start_match(Mode.FLAGS, 1)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 3:
			break
	_check("everyone follows to the next map", _net.match_.players.size() == 3 and current_scene.scene_file_path == Maps.path_of(1), _net.match_.players.size())
	await _wait(1.5)
	var ann := _client(0)
	var bob := _client(1)
	var there := await _ask(ann)
	_check("they see the same match", there.map == Maps.path_of(1) and there.rules[1] == _net.match_.rules.seconds_left and there.places.size() == 3
			and there.places[ann].distance_to(_who(ann).motor.data.position) < 0.01, there.rules)
	var rules: Object = _net.match_.rules
	var team: int = _net.team_of(ann)
	var sides := [_net.team_of(1), team, _net.team_of(bob)]
	_check("in teams", there.team == team and sides.count(1) in [1, 2] and sides.count(2) in [1, 2], sides)
	var enemy: int = [1, bob].filter(func(id: int) -> bool: return _net.team_of(id) != team)[0]
	var points: MatchPoints = _net.match_.points
	for id: int in [1, bob]:
		_put(id, Vector3(20 if id == 1 else -20, 0.05, 8))
	_put(ann, points.flag(3 - team))
	await _wait(0.6)
	there = await _ask(ann)
	_check("a client takes the flag and sees it", there.rules[8][3 - team][0] == FlagState.CARRIED and there.rules[8][3 - team][1] == ann, there.rules[8])
	_put(ann, points.flag(team))
	await _wait(0.6)
	there = await _ask(ann)
	_check("and scores", rules.team_scores[team] == 1 and there.rules[4][team] == 1 and there.roster[ann].score == 1, there.rules[4])
	_check("news reaches them", there.news.any(func(text: String) -> bool: return text.contains("captured")), there.news)
	# Shoots a friend, then an enemy.
	var friend: int = [1, bob].filter(func(id: int) -> bool: return _net.team_of(id) == team).front() if sides.count(team) == 2 else 0
	if friend == 0:
		_net._switch(1 if sides.count(3 - team) == 2 else bob)
		friend = [1, bob].filter(func(id: int) -> bool: return _net.team_of(id) == team)[0]
		enemy = 1 + bob - friend
	for case: Array in [[friend, false], [enemy, true]]:
		var other: int = 1 + bob - case[0]
		await _set_up({ann: Vector3(21, 0.05, 40), case[0]: Vector3(21, 0.05, 28), other: Vector3(-20, 0.05, 8)}, {ann: GUN, case[0]: GUN, other: GUN})
		_bench.order.rpc_id(ann, {"aim": case[0], "hold": FIRE, "steady": true})
		await _wait(0.6)
		_bench.order.rpc_id(ann, {})
		await _wait(0.4)
		there = await _ask(ann)
		_check("bullets %s" % ("hurt an enemy" if case[1] else "spare a friend"), (there.hits > 0) == case[1] and (_who(case[0]).health.current < 5.0 or _net.roster[case[0]].deaths > 0) == case[1],
				"%d hits, %s" % [there.hits, _who(case[0]).health.current])
	# Dying is seen where it happens.
	_check("others see a death", int(there.seen.get("%d:died" % enemy, 0)) == _net.roster[enemy].deaths, there.seen)
	_bench.change_build.rpc_id(ann, {&"glide": false, &"movement/jump_height": 2.0})
	_bench.order.rpc_id(ann, {"tap": AVATAR})
	await _wait(0.5)
	rules._end()
	rules._ticks_left = 30
	await _wait(0.2)
	there = await _ask(bob)
	_check("they see the result", there.rules[0] and there.rules[2] == rules.winner, there.rules)
	for i: int in 900:
		await physics_frame
		if _net.map == 4 and _net.match_.running and _net.match_.players.size() == 3:
			break
	await _wait(1.0)
	there = await _ask(bob)
	_check("then the next map starts by itself", there.map == Maps.path_of(4) and not there.rules[0] and there.places.size() == 3 and there.roster[ann].score == 0, there.map)
	# Builds still arrive after the change of map.
	_bench.change_build.rpc_id(ann, {&"glide": false, &"movement/jump_height": 2.5})
	_bench.order.rpc_id(ann, {"tap": AVATAR})
	await _wait(0.8)
	there = await _ask(bob)
	_check("everyone hears of a new Avatar on the next map", there.shown[ann].moves == _bench.fingerprint(_who(ann)) and _who(ann).is_avatar()
			and not _who(ann).build.switches[&"glide"], _who(ann).build.switches)
	_bench.order.rpc_id(bob, {"random": 3})
	await _wait(4.0)
	_bench.order.rpc_id(bob, {})
	await _wait(1.0)
	there = await _ask(bob)
	var off: float = there.places[bob].distance_to(_who(bob).motor.data.position)
	_check("and can be played", off < 0.01, "%.4f m off, %d corrections" % [off, there.corrections])
	_net.next_mode = 0
	_net.next_map = 0
	await _finish()


## Everyone has the weather that the host picked, also who comes later.
func _weather() -> void:
	var map: int = range(Maps.ALL.size()).filter(func(i: int) -> bool: return not Maps.weathers_of(i).is_empty()).front()
	_net.next_mode = Mode.CORE
	_net.next_map = map
	_net.next_weather = 1
	await _start(48060, ["Ann"])
	var ann := _client()
	var there := await _ask(ann)
	_check("who joins gets the rain", there.map == Maps.path_of(map) and there.weather == 1 and there.mood.ends_with("_rain.tres"), there.mood)
	_bench.send_nonsense.rpc_id(ann)
	await _wait(0.5)
	_check("a guest cannot change it", _net.map == map and _net.weather == 1 and _net.game_mode == Mode.CORE and _net.is_host(), [_net.map, _net.weather])
	for weather: int in [0, 1]:
		var number: int = _net.round_number
		_net.start_match(Mode.CORE, map, weather)
		for i: int in 900:
			await physics_frame
			if _net.round_number != number and _net.match_.running and _net.match_.players.size() == 2:
				break
		await _wait(1.0)
		there = await _ask(ann)
		_check("the next match in the %s" % Maps.weathers_of(map)[weather], there.weather == weather and there.mood.ends_with("_rain.tres") == (weather == 1), there.mood)
	_net.start_match(Mode.CORE, 5, 1)
	for i: int in 900:
		await physics_frame
		if _net.map == 5 and _net.match_.running and _net.match_.players.size() == 2:
			break
	await _wait(1.0)
	there = await _ask(ann)
	_check("no rain on a map without", there.map == Maps.path_of(5) and there.weather == 0 and _net.weather == 0, there.weather)
	_net.next_mode = 0
	_net.next_map = 0
	_net.next_weather = 0
	await _finish()


## A client climbs through the weapons, and both computers agree on them.
func _gun_game() -> void:
	await _start(47960, ["Ann", "Bob"])
	_net.start_match(Mode.GUN_GAME, 0)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 3:
			break
	await _wait(1.0)
	_find_lane()
	var ann: int = _net.roster.find_key(_net.roster.values().filter(func(one: Dictionary) -> bool: return one.name == "Ann")[0])
	var bob: int = _net.match_.players.keys().filter(func(id: int) -> bool: return id not in [1, ann])[0]
	var order: Array = _net.match_.rules.tuning.gun_game
	var there := await _ask(ann)
	_check("everyone starts with the first weapon", there.shown.values().all(func(one: Dictionary) -> bool: return one.kit == order[0]), there.shown)
	_check("no block sends anything back, here or there", there.shown.values().all(func(one: Dictionary) -> bool: return not one.returns)
			and not _who(ann).weapons.returns_blocked, "")
	_bench.change_build.rpc_id(ann, {&"kits": [WeaponHolder.Kit.RAILGUN, WeaponHolder.Kit.BOLA]})
	await _wait(0.5)
	var from := _lane
	var to := _lane + Vector3(6, 0, 0)
	for step: int in 4:
		await _set_up({1: to, ann: from, bob: _lane + Vector3(18, 0, 0)}, {1: 0, ann: InputCommand.Action.TAKE_RAILGUN | InputCommand.Action.TAKE_BOLA, bob: 0})
		_who(1).health.current = 0.5
		for i: int in 8:
			_bench.order.rpc_id(ann, {"aim": 1, "hold": FIRE, "steady": true})
			await _wait(0.2)
			_bench.order.rpc_id(ann, {"aim": 1, "steady": true})
			await _wait(0.1)
			if _net.roster[ann].score > step:
				break
		await _wait(0.6)
		there = await _ask(ann)
		var right: Array = [order[step + 1], WeaponHolder.Kit.PEN]
		_check("kill %d brings the next weapon on both computers" % (step + 1), _net.roster[ann].score == step + 1 and there.roster[ann].score == step + 1
				and there.shown[ann].kit == right[0] and _who(ann).weapons.data.kit == right[0] and there.shown[ann].kits == right and _who(ann).weapons.allowed_kits() == right,
				"%s, %s" % [there.shown[ann], _net.roster[ann]])
		# One is how she hears of it. On a busy computer the host may say it twice.
		var first: int = there.corrections
		_bench.clear_counts.rpc()
		_bench.order.rpc_id(ann, {"aim": 1, "steady": true, "strafe": 15})
		await _wait(0.8)
		there = await _ask(ann)
		_check("full, and with no lasting corrections", first <= 5 and there.corrections <= 1 and there.shown[ann].ammo == _who(ann).weapons.data.ammo, "%d corrections, then %d" % [first, there.corrections])
	there = await _ask(bob)
	_check("others see it too", there.shown[ann].kits == [order[4], WeaponHolder.Kit.PEN] and there.roster[ann].score == 4, there.shown[ann])

	_bench.clear_counts.rpc()
	_bench.order.rpc_id(ann, {"random": 4})
	await _wait(5.0)
	_bench.order.rpc_id(ann, {})
	await _wait(1.0)
	there = await _ask(ann)
	_check("random play ends in the same place", there.places[ann].distance_to(_who(ann).motor.data.position) < 0.01 and there.corrections < 8, "%d corrections" % there.corrections)

	# Lost, and back in by herself.
	(_net.multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(ann)
	for i: int in 900:
		await physics_frame
		if not _net.match_.players.has(ann) and _net.match_.players.size() == 3:
			break
	ann = _net.roster.find_key(_net.roster.values().filter(func(one: Dictionary) -> bool: return one.name == "Ann")[0])
	await _wait(1.0)
	there = await _ask(ann)
	_check("a lost player comes back to the same step", _net.roster[ann].score == 4 and there.shown[ann].kit == order[4] and _who(ann).weapons.data.kit == order[4], there.shown[ann])

	# Her dagger. The key for the katana does nothing any more.
	_net.roster[1].score = 2
	await _set_up({1: _lane + Vector3(1.5, 0, 0), ann: _lane, bob: _lane + Vector3(18, 0, 0)}, {1: 0, ann: SWORD, bob: 0})
	there = await _ask(ann)
	_check("no katana for her, here or there", there.shown[ann].kit == order[4] and _who(ann).weapons.data.kit == order[4]
			and there.shown.values().all(func(one: Dictionary) -> bool: return not one.kits.has(WeaponHolder.Kit.SWORD)), there.shown)
	_who(1).health.current = 0.5
	_bench.order.rpc_id(ann, {"aim": 1, "hold": InputCommand.Action.STAB})
	await _wait(0.5)
	_bench.order.rpc_id(ann, {})
	await _wait(0.6)
	there = await _ask(ann)
	_check("her melee kill is a step up for her and one down for the host", _net.roster[ann].score == 5 and there.roster[ann].score == 5 and there.roster[1].score == 1
			and there.shown[ann].kit == order[5] and _who(ann).weapons.data.kit == order[5] and there.shown[1].kit == order[1] and _who(1).weapons.data.kit == order[1]
			and there.news.has("Ann knocked Host back a weapon"), [there.roster, there.shown[ann], there.shown[1], there.news])
	# How often she hears of it depends on how busy this computer is, so only what stays counts.
	var heard: int = there.corrections
	_bench.clear_counts.rpc()
	await _wait(0.8)
	there = await _ask(ann)
	_check("with no lasting corrections", there.corrections <= 1, "%d corrections, then %d" % [heard, there.corrections])

	# The host stabs her down a step, then she wins with the blade.
	_net.roster[ann].score = 9
	await _wait(0.5)
	there = await _ask(ann)
	_check("the katana and the pen on the last step", there.shown[ann].kits == [WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN] and _who(ann).weapons.allowed_kits() == [WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN], there.shown[ann])
	for victim: int in [ann, 1]:
		var killer := 1 + ann - victim
		await _set_up({victim: _lane + Vector3(1.5, 0, 0), killer: _lane, bob: _lane + Vector3(18, 0, 0)}, {1: 0, ann: 0, bob: 0})
		_who(victim).health.current = 0.5
		_bench.order.rpc_id(ann, {"aim": 1, "hold": FIRE if victim == 1 else 0})
		_bench.order({"aim": ann, "hold": InputCommand.Action.STAB if victim == ann else 0})
		await _wait(0.5)
		_bench.order.rpc_id(ann, {})
		_bench.order({})
		await _wait(0.6)
		there = await _ask(ann)
		if victim == ann:
			_check("a melee kill knocks her back a weapon on both computers", _net.roster[ann].score == 8 and there.shown[ann].kit == order[8] and _who(ann).weapons.data.kit == order[8]
					and there.news.has("Host knocked Ann back a weapon") and there.corrections <= 5, [there.shown[ann], there.news, there.corrections])
			_net.roster[ann].score = 9
			await _wait(0.3)
	_check("her slash wins, and she sees it", _net.match_.rules.over and there.rules[0] and there.rules[2] == "Ann" and there.roster[ann].score == 10, there.rules)
	_net.next_mode = 0
	_net.next_map = 0
	await _finish()


## The no-scope icon reaches the shooter, the victim and a third player, whoever fires.
func _no_scope() -> void:
	await _start(47975, ["Ann", "Bob"])
	_find_lane()
	var ids := {}
	for id: int in _net.roster:
		ids[_net.roster[id].name] = id
	# Shooter, victim, the third one, whether through the scope, and to the head.
	for case: Array in [["Ann", "Bob", "Host", false, false], ["Ann", "Bob", "Host", true, false], ["Ann", "Host", "Bob", false, true],
			["Host", "Ann", "Bob", false, false], ["Host", "Ann", "Bob", true, true]]:
		var shooter: int = ids[case[0]]
		var victim: int = ids[case[1]]
		await _set_up({shooter: _lane, victim: _lane + Vector3(2.5, 0, 0), ids[case[2]]: _lane + Vector3(18, 0, 0)},
				{shooter: FALCON, victim: GUN, ids[case[2]]: GUN})
		var orders := {"aim": victim, "hold": BLOCK if case[3] else 0, "steady": true, "height": 1.62 if case[4] else 1.0}
		_bench.order.rpc_id(shooter, orders)
		await _wait(0.5)
		_who(victim).health.current = 0.5
		orders.hold |= FIRE
		_bench.order.rpc_id(shooter, orders)
		await _wait(0.1)
		# The other way round right after the shot, which must not matter.
		_bench.order.rpc_id(shooter, {"aim": victim, "hold": 0 if case[3] else BLOCK})
		await _wait(0.4)
		var wanted := [case[0], case[1], "sniper", case[4], not case[3]]
		for id: int in _net.roster:
			var feed: Array = _bench.describe().feed if id == 1 else (await _ask(id)).feed
			_check("%s: %s, %s" % [_net.roster[id].name, "scoped" if case[3] else "no scope", "head" if case[4] else "body"],
					not feed.is_empty() and feed[-1] == wanted, feed)
		await _wait(1.0)
	await _finish()


## Eight players fighting at random.
## Losing the connection, and computers that freeze.
func _drop() -> void:
	await _start(47890, ["Ann", "Bob"])
	var ann: int = _net.roster.find_key(_net.roster.values().filter(func(one: Dictionary) -> bool: return one.name == "Ann")[0])
	_net.roster[ann].kills = 7
	_bench.order.rpc_id(ann, {"tap": JUNKRAT})
	await _wait(0.5)
	# To Ann this looks just like Wi-Fi that went away.
	(_net.multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(ann)
	for i: int in 600:
		await physics_frame
		if not _net.match_.players.has(ann) and _net.match_.players.size() == 3:
			break
	var back: Array = _net.roster.values().filter(func(one: Dictionary) -> bool: return one.name == "Ann")
	_check("a lost player comes back by themselves", _net.match_.players.size() == 3 and back.size() == 1, _net.roster)
	_check("with their score", back.size() == 1 and back[0].kills == 7, back)
	ann = _net.roster.find_key(back[0]) if back else 0
	await _wait(1.0)
	var there := await _ask(ann)
	_bench.order.rpc_id(ann, {"yaw": 0.5, "move": FORWARD})
	await _wait(0.6)
	_bench.order.rpc_id(ann, {})
	await _wait(0.6)
	var after := await _ask(ann)
	_check("and can play on", (there.places[ann] as Vector3).distance_to(after.places[ann]) > 1.0
			and (after.places[ann] as Vector3).distance_to(_who(ann).motor.data.position) < 0.05, after.places)

	# Wi-Fi that is out for four seconds: gone from the field, then back.
	_bench.bad_connection.rpc_id(ann, Vector2.ZERO, 1.0)
	await _wait(4.0)
	_check("off the field while the Wi-Fi is out", not _who(ann).health.is_alive() and _net.match_.players.size() == 3, _who(ann).health.current)
	_bench.bad_connection.rpc_id(ann, Vector2.ZERO, 0.0)
	await _wait(1.5)
	after = await _ask(ann)
	_check("and back afterwards", _who(ann).health.current == 5.0 and after.shown[ann].health == 5.0, _who(ann).health.current)

	# Out for so long that the host gives up on them.
	_bench.bad_connection.rpc_id(ann, Vector2.ZERO, 1.0)
	var waited := 0
	while _net.roster.has(ann) and waited < 1400:
		await physics_frame
		waited += 1
	_check("a player who stays silent is dropped after 20 seconds", waited > 1100 and waited < 1260, waited)
	for i: int in 600:
		await physics_frame
		if _net.match_.players.size() == 3:
			break
	back = _net.roster.values().filter(func(one: Dictionary) -> bool: return one.name == "Ann")
	_check("and gets back in with their score", back.size() == 1 and back[0].kills == 7, back)
	ann = _net.roster.find_key(back[0]) if back else 0
	_bench.bad_connection.rpc_id(ann, Vector2.ZERO, 0.0)
	await _wait(1.5)

	# The host freezes. Nobody may be left with a delay.
	for i: int in 3:
		OS.delay_msec(700)
		await _wait(1.5)
	var waiting: Array = _net.match_._clients.values().map(func(one: RefCounted) -> int: return one.queue.size())
	_check("no lasting delay after the host froze", waiting.max() <= 10, waiting)
	OS.delay_msec(6500)
	await _wait(1.5)
	_check("nobody is dropped when the host freezes for long", _net.match_.players.size() == 3, _net.roster.size())
	await _finish()


func _many() -> void:
	await _start(47870, ["Ann", "Bob", "Cat", "Dan", "Eve", "Fay", "Gus"])
	var ids: Array = _net.match_.players.keys()
	for i: int in range(1, ids.size(), 2):
		_bench.change_build.rpc_id(ids[i], {})
		_bench.order.rpc_id(ids[i], {"tap": AVATAR})
	await _wait(0.3)
	for i: int in ids.size():
		_bench.order.rpc_id(ids[i], {"random": 20 + i, "free": i % 2 == 1, "aim": ids[(i + 1) % ids.size()]})
	var slowest := 0
	var total := 0
	for i: int in 900:
		await physics_frame
		var took: int = _net.match_.tick_usec
		slowest = maxi(slowest, took)
		total += took
	for id: int in ids:
		_bench.order.rpc_id(id, {})
	await _wait(3.0)
	# Whoever still falls from a high launch is a tick further on one screen than on another.
	for i: int in 600:
		if ids.all(func(id: int) -> bool: return _who(id).motor.data.velocity.length() < 0.01):
			break
		await physics_frame
	await _wait(0.5)
	var worst := 0.0
	for id: int in ids.slice(1):
		var there := await _ask(id)
		for other: int in ids:
			worst = maxf(worst, (there.places[other] as Vector3).distance_to(_who(other).motor.data.position))
	_check("all eight agree after a fight", worst < 0.05, "%.3f m at most" % worst)
	var kills := 0
	for id: int in ids:
		kills += _net.roster[id].deaths
	_check("the host keeps up", total / 900 < 4000, "ticks take %.1f ms, slowest %.1f, %d deaths" % [
			total / 900000.0, slowest / 1000.0, kills])
	_check("packets fit in one piece", _net.match_.largest_packet < 1390, "%d bytes" % _net.match_.largest_packet)
	await _finish()


## The host unlocks everything for the next match, and then not for the one after.
func _unlock() -> void:
	await _start(47990, ["Ann"])
	for unlocked: bool in [true, false]:
		_net.next_unlocked = unlocked
		_net.start_match(Mode.FREE_FOR_ALL, 0)
		for i: int in 900:
			await physics_frame
			if _net.match_.running and _net.match_.players.size() == 2:
				break
		await _wait(1.0)
		var id := _client()
		_bench.change_build.rpc_id(id, {&"dash": true, &"wall_run": true, &"wall_climb": true})
		await _set_up({1: _lane + Vector3(16, 0, 0), id: _lane}, {1: AVATAR, id: AVATAR})
		await _wait(0.5)
		var there := await _ask(id)
		var build := _who(id).build
		var got := [build.picked().size(), build.switches[&"wall_run"] and build.switches[&"wall_kick"]]
		_check("a client has %s" % ("everything" if unlocked else "one ability and one wall move"), got == ([4, true] if unlocked else [1, false])
				and there.shown[id].moves == _bench.fingerprint(_who(id)), got)


## What the host changes counts on the other computers too, for those who are
## there and for those who come later, and only in that match.
func _options() -> void:
	_net.next_options = {&"free": {&"run_speed": 150.0, &"health": 8.0, &"free_points": 9.0}, &"core": {&"throw_speed": 150.0}} as Dictionary[StringName, Dictionary]
	_net.next_mode = Mode.FREE_FOR_ALL
	await _start(47995, ["Ann"])
	var id := _client()
	var there := await _ask(id)
	_check("whoever joins has the same numbers", there.changed.slice(1) == [8.0, 9, 40.0], there.changed)
	_find_lane()
	await _set_up({1: _lane + Vector3(18, 0, 3), id: _lane}, {1: AVATAR, id: AVATAR})
	_bench.order.rpc_id(id, {"yaw": -PI / 2, "move": FORWARD})
	await _wait(1.0)
	there = await _ask(id)
	_bench.order.rpc_id(id, {})
	_check("and runs as fast here as there", absf(_who(id).motor.data.velocity.length() - 12.0) < 0.3 and there.changed[0] == 12.0 and there.corrections <= 1, [_who(id).motor.data.velocity.length(), there.corrections])
	_net.start_match(Mode.CORE, 0)
	for i: int in 900:
		await physics_frame
		if _net.match_.running and _net.match_.players.size() == 2:
			break
	await _wait(1.0)
	there = await _ask(id)
	_check("the next match has others", there.changed.slice(1) == [5.0, 7, 60.0], there.changed)
	_net.next_options.clear()
	await _finish()
