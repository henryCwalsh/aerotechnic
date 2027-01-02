extends GameTest
## The maps and the rules of the game modes. The other players are puppets
## without a computer of their own. See game_test.gd for how to run.

## Copies of MatchRules' numbers. That script needs "Net", which does not exist
## yet when a test script is read.
enum Mode { FREE_FOR_ALL, TEAM_FIGHT, HILL, FLAGS, CORE, BEDLAM, BOMB, ZONES, TAGS, CROWN, ARSENAL, OUTBREAK, GUN_GAME, BREACH }
## The same for BombRun.
enum Round { FREEZE, LIVE, PLANTED, OVER }
enum Bomb { WAITING, CARRIED, DROPPED, PLANTED, EXPLODED, DEFUSED }
## The same for CoreRun.
enum Stage { WAITING, LOOSE, CARRIED, SCORED }
enum FlagState { HOME, CARRIED, DROPPED }
## The same for Breach.
enum BreachRound { WAITING, ATTACK, ARMED, DONE }
enum How { HELD, BLOWN, DEFUSED }
const CONTESTED: int = -1
## Maps with a cellar.
const LOWEST: Dictionary[String, float] = {"Azulejo": -1.5, "Inkwash": -0.4}

## Keeps the samples off the edges of blocks, where rays slip through.
const OFF_EDGES: Vector2 = Vector2(0.23, 0.17)

var _net: Node
var _rules: Object


func _groups() -> Dictionary[String, Callable]:
	var all: Dictionary[String, Callable] = {"bomb": _bomb, "bombends": _bomb_ends, "bombalone": _bomb_alone, "slow": _slow, "free": _free, "teams": _teams, "hill": _hill, "flags": _flags, "core": _core, "coregoals": _core_goals, "coreball": _core_ball, "sides": _sides, "corepass": _core_pass, "corehook": _core_hook, "corefly": _core_fly, "bedlam": _bedlam, "snitch": _snitch, "breach": _breach, "breachscreen": _breach_screen, "zones": _zones, "tags": _tags, "crown": _crown, "arsenal": _arsenal, "outbreak": _outbreak, "next": _next, "choice": _choice, "options": _options, "optionsfly": _options_fly, "surf": _surf, "fling": _fling, "points": _points, "shop": _shop, "replay": _replay, "replaytime": _replay_time,
		"assists": _assists, "tally": _tally, "goaltally": _goal_tally, "board": _board, "cameraboard": _camera_board, "alone": _alone,
		"weather": _weather, "gunclimb": _gun_climb, "gunblade": _gun_blade, "gunknock": _gun_knock, "gunkits": _gun_kits, "gunpen": _gun_pen}
	for i: int in Maps.ALL.size():
		all["wild%d" % i] = _wild.bind(i)
		all["gunwild%d" % i] = _gun_wild.bind(i)
	return all


func _run() -> void:
	_net = root.get_node(^"Net")
	await super()


# --- Helpers ---

func _host(mode: int, map: int, others: int) -> void:
	_net.announce = false
	_net.match_.rules.tuning.replay_time = 0.0  # See _replay().
	_net.match_.rules.core.tuning.idle_time = 1000.0  # See _core_fly().
	_net.next_mode = mode
	_net.next_map = map
	_net.host(48000 + randi() % 900)
	await _loaded()
	_rules = _net.match_.rules
	for id: int in range(2, others + 2):
		_net.roster[id] = _net._new_entry("P%d" % id)
		_net.match_._add_player(id)
		_net.match_._place_at_spawn(id)
	await _wait(3)


func _loaded() -> void:
	for i: int in 200:
		await physics_frame
		if _net.match_.running:
			break


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _who(id: int) -> Player:
	return _net.match_.players[id]


func _put(id: int, at: Vector3) -> void:
	_who(id).motor.teleport(at + Vector3.UP * 0.03)


## As if the first had shot the second.
func _hit(attacker: int, victim: int, damage: float = 1000.0) -> float:
	_net.match_._set_acting(attacker)
	var dealt := _who(victim).health.apply_damage(damage)
	_net.match_._set_acting(0)
	return dealt


func _stop() -> void:
	_net.leave()
	await _wait(5)


# --- Bomb defusal ---

func _bomb_map() -> int:
	return range(Maps.ALL.size()).filter(func(i: int) -> bool: return Maps.ALL[i].plays.has(&"bomb"))[0]


func _side(team: int) -> Array:
	var ids: Array = _net.match_.players.keys().filter(func(id: int) -> bool: return _net.team_of(id) == team)
	ids.sort()
	return ids


## Until the round has begun and someone has the bomb.
func _round_live() -> void:
	for i: int in 1200:
		if _rules.bomb.stage == Round.LIVE:
			break
		await physics_frame
	await _wait(2)


## Holds keys for players without a computer, for this long.
func _hold(ids: Array, buttons: int, ticks: int) -> void:
	for i: int in ticks:
		for id: int in ids:
			var command := InputCommand.new()
			command.tick = _who(id).current_tick
			command.buttons = buttons
			_net.match_._set_acting(id)
			_who(id).simulate_tick(command)
			_net.match_._set_acting(0)
		await physics_frame


## The carrier gets to a site and plants there.
func _plant(where: int = 0) -> void:
	var bomb: Object = _rules.bomb
	if bomb.carrier == 1:  # The puppets are easier to lead.
		bomb.carrier = _side(_net.team_of(1))[1]
	_put(bomb.carrier, bomb.site_place(where))
	await _hold([bomb.carrier], 0, 20)
	await _hold([bomb.carrier], InputCommand.Action.USE, 200)


func _bomb() -> void:
	await _host(Mode.BOMB, _bomb_map(), 3)
	var bomb: Object = _rules.bomb
	var points: MatchPoints = _net.match_.points
	_check("only on its own map", Maps.ALL[_net.map].plays.has(&"bomb") and points.bomb_sites.size() == 2, Maps.ALL[_net.map].name)
	await _wait(3)
	_check("a round begins with everyone at home", bomb.stage == Round.FREEZE and not bomb.practice and bomb.round_number == 1, [bomb.stage, bomb.practice, bomb.round_number])
	_net.match_._kick_off()
	var spots := {}
	for id: int in _net.match_.players:
		var at := _who(id).motor.data.position
		var home := points.home_spawns(1 if _net.team_of(id) == bomb.attackers else 2)
		spots[at.snapped(Vector3.ONE * 0.5)] = home.any(func(spot: Vector3) -> bool: return spot.distance_to(at) < 0.5)
	_check("each in their own place on their own side", spots.size() == 4 and not spots.values().has(false), spots)
	var from := _who(2).motor.data.position
	await _hold([2], InputCommand.Action.JUMP, 30)
	_check("nobody moves before the start", _who(2).motor.data.position.distance_to(from) < 0.1, _who(2).motor.data.position)
	_check("weapons can be changed now", _who(1).may_change_build, "")
	await _round_live()
	_check("then it goes on", bomb.stage == Round.LIVE and bomb.bomb == Bomb.CARRIED and _net.team_of(bomb.carrier) == bomb.attackers, [bomb.stage, bomb.bomb])
	_check("with the clock", _rules.seconds_left in [114, 115], _rules.seconds_left)
	_check("and no new weapons", not _who(1).may_change_build, "")

	var attackers := _side(bomb.attackers)
	var defenders := _side(3 - bomb.attackers)
	var puppet: int = attackers.filter(func(id: int) -> bool: return id != 1)[0]
	var friend: int = attackers.filter(func(id: int) -> bool: return id != puppet)[0]
	bomb.carrier = puppet
	await _hold([puppet], InputCommand.Action.USE, 200)
	_check("no planting outside a site", bomb.bomb == Bomb.CARRIED and bomb.acting == 0, bomb.bomb)
	_put(puppet, bomb.site_place(0))
	_check("the sites are far from the start", bomb.site_at(_net.match_.points.home_spawns(1)[0]) < 0 and bomb.site_at(bomb.site_place(0)) == 0, "")
	await _hold([puppet], 0, 20)
	# Dropped on purpose, and taken by the other.
	await _hold([puppet], InputCommand.Action.HEAL, 3)
	_check("the carrier can drop it", bomb.bomb == Bomb.DROPPED and bomb.place.distance_to(_who(puppet).motor.data.position) < 0.5, bomb.bomb)
	var lies: Vector3 = bomb.place
	_put(puppet, lies + Vector3(4, 0, 0))
	_put(defenders[0], lies)
	await _wait(100)
	_check("defenders can't take it", bomb.bomb == Bomb.DROPPED, bomb.carrier)
	_put(defenders[0], points.home_spawns(2)[0])
	_put(friend, lies)
	await _wait(3)
	_check("the other attacker can", bomb.bomb == Bomb.CARRIED and bomb.carrier == friend, bomb.carrier)
	# Whoever dies is out, and leaves it behind.
	_hit(defenders[0], friend)
	await _wait(40)
	_check("the dead are out and drop it", bomb.bomb == Bomb.DROPPED and not _who(friend).health.is_alive(), [bomb.bomb, _who(friend).health.current])
	await _wait(200)
	_check("until the next round", not _who(friend).health.is_alive() and bomb.stage == Round.LIVE, bomb.stage)
	_put(puppet, bomb.place)
	await _wait(3)

	# Planting.
	_put(puppet, bomb.site_place(1) + Vector3(3.5, 0, -2.5))  # Next to the kiln.
	await _hold([puppet], 0, 20)
	await _hold([puppet], InputCommand.Action.USE, 120)
	_check("planting takes a while", bomb.acting == puppet and bomb.stage == Round.LIVE and bomb.act_ticks > 100, bomb.act_ticks)
	await _hold([puppet], 0, 3)
	_check("letting go stops it", bomb.acting == 0 and bomb.act_ticks == 0, bomb.acting)
	await _hold([puppet], InputCommand.Action.USE, 200)
	_check("held for 3.2 seconds it is down at B", bomb.stage == Round.PLANTED and bomb.site == 1 and _rules.seconds_left in [39, 40], [bomb.stage, bomb.site, _rules.seconds_left])
	# The last attacker dies, but the bomb still ticks.
	_hit(defenders[0], puppet)
	await _wait(5)
	_check("with all attackers dead it still ticks", bomb.stage == Round.PLANTED, bomb.stage)
	_put(1, points.home_spawns(1)[0])
	# Defused.
	var fixer: int = defenders[-1]
	_put(fixer, bomb.place + Vector3(0.8, 0, 0))
	await _hold([fixer], 0, 20)
	await _hold([fixer], InputCommand.Action.USE, 430)
	_check("a defender defuses it in 7 seconds", bomb.stage == Round.OVER and bomb.bomb == Bomb.DEFUSED and bomb.winner == 3 - bomb.attackers, [bomb.stage, bomb.bomb, bomb.act_ticks])
	_check("and that is a round", _rules.team_scores[3 - bomb.attackers] == 1 and _rules.team_scores[bomb.attackers] == 0, _rules.team_scores)
	await _wait(6 * 60 + 5)
	_check("then the next round begins with everyone", bomb.round_number == 2 and bomb.stage == Round.FREEZE and _who(puppet).health.is_alive() and _who(friend).health.is_alive(), [bomb.round_number, bomb.stage])
	await _stop()


func _bomb_ends() -> void:
	await _host(Mode.BOMB, _bomb_map(), 3)
	var bomb: Object = _rules.bomb
	_rules.tuning.bomb_freeze_time = 1.0
	_rules.tuning.bomb_after_time = 0.5
	bomb.ticks_left = 60
	await _round_live()
	# The blast.
	await _plant(0)
	_check("it is down at A", bomb.stage == Round.PLANTED and bomb.site == 0, [bomb.stage, bomb.site])
	var defenders := _side(3 - bomb.attackers)
	_put(defenders[0], bomb.place + Vector3(3, 0, 0))
	_put(defenders[1], _net.match_.points.home_spawns(1)[0])
	bomb.ticks_left = 5
	await _wait(8)
	_check("the blast wins for the attackers", bomb.stage == Round.OVER and bomb.bomb == Bomb.EXPLODED and bomb.winner == bomb.attackers, [bomb.stage, bomb.winner])
	_check("and kills who is near, not who is far", not _who(defenders[0]).health.is_alive() and _who(defenders[1]).health.is_alive(), _who(defenders[1]).health.current)
	# Time.
	await _wait(40)
	await _round_live()
	bomb.ticks_left = 3
	await _wait(6)
	_check("the clock wins for the defenders", bomb.stage == Round.OVER and bomb.winner != bomb.attackers and bomb.why == 0, [bomb.stage, bomb.winner])
	# Kills.
	await _wait(40)
	await _round_live()
	var foe: int = _side(3 - bomb.attackers)[0]
	for id: int in _side(bomb.attackers):
		_hit(foe, id)
	await _wait(3)
	_check("killing all attackers wins", bomb.stage == Round.OVER and bomb.winner != bomb.attackers and bomb.why == 1, [bomb.stage, bomb.winner])
	await _wait(40)
	await _round_live()
	foe = _side(bomb.attackers)[0]
	for id: int in _side(3 - bomb.attackers):
		_hit(foe, id)
	await _wait(3)
	_check("killing all defenders wins", bomb.winner == bomb.attackers and _rules.team_scores == [0, 2, 2], [bomb.winner, _rules.team_scores])
	# The sides change after six rounds, and seven wins end it.
	_check("the first team attacks first", bomb.attackers == 1, bomb.attackers)
	bomb.round_number = 6
	await _wait(40)
	_check("then the sides change", bomb.round_number == 7 and bomb.attackers == 2, [bomb.round_number, bomb.attackers])
	var at := _who(_side(2)[0]).motor.data.position
	_check("with their places", _net.match_.points.home_spawns(1).any(func(spot: Vector3) -> bool: return spot.distance_to(at) < 0.5), at)
	_rules.team_scores[2] = 6
	await _round_live()
	for id: int in _side(1):
		_hit(_side(2)[0], id)
	await _wait(3)
	_check("seven rounds win the match", _rules.over and _rules.winner_team == 2, [_rules.over, _rules.team_scores])
	await _stop()


func _bomb_alone() -> void:
	await _host(Mode.BOMB, _bomb_map(), 0)
	var bomb: Object = _rules.bomb
	await _wait(60 * 13)
	_check("alone it is practice, with the bomb", bomb.practice and bomb.stage == Round.LIVE and bomb.carrier == 1, [bomb.stage, bomb.carrier])
	_hit(1, 1)
	_put(1, Vector3(0, -40, 0))
	await _wait(5)
	_check("and nobody is out", _who(1).health.is_alive(), _who(1).health.current)
	_net.roster[2] = _net._new_entry("P2")
	_net.match_._add_player(2)
	_net.match_._bring_in(2)
	await _wait(3)
	_check("with someone on the other side it counts", not bomb.practice and bomb.stage == Round.FREEZE and _rules.team_scores == [0, 0, 0] and _who(2).health.is_alive(), [bomb.practice, bomb.stage])
	await _round_live()
	_net.roster[3] = _net._new_entry("P3")
	_net.match_._add_player(3)
	_net.match_._bring_in(3)
	await _wait(3)
	_check("whoever comes late waits for a round", not _who(3).health.is_alive(), "")
	await _stop()


## Everyone is slower and shoots badly while moving.
func _slow() -> void:
	await _host(Mode.BOMB, _bomb_map(), 1)
	_check("no abilities at all", _who(2).slow_pace and not _who(2).abilities.can_grapple() and not _who(2).abilities.has_sword_moves(), _who(2).slow_pace)
	await _round_live()
	_put(2, _net.match_.points.home_spawns(1)[0])
	var speeds := {}
	for kit: int in [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SNIPER]:
		if not WeaponHolder.Kit.values().has(kit):
			continue
		_who(2).weapons.data.kit = kit
		await _run_about(0)
		speeds[kit] = MovementMotor.flatten(_who(2).motor.data.velocity).length()
	_check("the rifle runs at 4.4 m/s, the sniper rifle is slower", absf(speeds[WeaponHolder.Kit.GUN] - 4.4) < 0.1 and speeds[WeaponHolder.Kit.SNIPER] < 4.1, speeds)
	_who(2).weapons.data.kit = WeaponHolder.Kit.GUN
	await _run_about(InputCommand.Action.WALK)
	_check("walking is about half of that", absf(MovementMotor.flatten(_who(2).motor.data.velocity).length() - 2.3) < 0.1, MovementMotor.flatten(_who(2).motor.data.velocity).length())
	# A dash, a slide and a jump chain change nothing.
	await _run_about(InputCommand.Action.CROUCH)
	_check("no slides", MovementMotor.flatten(_who(2).motor.data.velocity).length() < 1.9, MovementMotor.flatten(_who(2).motor.data.velocity).length())
	await _hold([2], 0, 30)
	var ground: float = _who(2).motor.data.position.y
	var top := ground
	for i: int in 60:
		await _hold([2], InputCommand.Action.JUMP if i == 0 else 0, 1)
		top = maxf(top, _who(2).motor.data.position.y)
	_check("a jump gets onto a crate, not a roof", top - ground > 0.9 and top - ground < 1.2, top - ground)
	await _stop()


## Runs in small circles, so that no wall is in the way.
func _run_about(buttons: int) -> void:
	_put(2, _net.match_.points.home_spawns(1)[0])
	for i: int in 50:
		var command := InputCommand.new()
		command.tick = _who(2).current_tick
		command.move = Vector2(0, 1)
		command.buttons = buttons
		_who(2).simulate_tick(command)
		await physics_frame


# --- Modes ---

func _free() -> void:
	await _host(Mode.FREE_FOR_ALL, 0, 2)
	_check("no teams", _net.team_of(1) == 0 and _hit(1, 2, 0.5) == 0.5, _net.team_of(1))
	for i: int in 24:
		_hit(2, 3)
		await _wait(2)
	_check("a kill is a point", _net.roster[2].score == 24 and _net.roster[3].deaths == 24 and not _rules.over, _net.roster[2])
	_put(1, Vector3(0, -40, 0))
	await _wait(3)
	_check("a fall is no point for anyone", _net.roster[1].deaths == 1 and _net.roster[1].score == 0 and _net.roster[2].score == 24, _net.roster[1])
	_hit(2, 1)
	await _wait(3)
	_check("a win without a bullet has no final kill camera", not _camera().is_playing(), "")
	_check("25 kills win", _rules.over and _rules.winner == "P2", _rules.winner)
	_check("nobody is hurt after the match", _hit(1, 2) == 0.0, _who(2).health.current)
	await _stop()
	await _final_kill()
	_check("peace ends with the match", not HealthComponent.peace and HealthComponent.acting == null, HealthComponent.peace)


# --- Abilities for points ---

func _shop() -> void:
	await _host(Mode.FLAGS, 1, 1)
	var build := AvatarBuild.starting()
	_check("you start with nothing bought", AbilityShop.owned(build).is_empty() and not build.switches[&"wall_run"] and not build.switches[&"wall_kick"], build.switches)
	for one: StringName in AbilityShop.ABILITIES:
		build.switches[one] = true
	build.switches[&"wall_run"] = true
	build.switches[&"wall_kick"] = true
	var wire := build.to_wire()
	var got: Array[int] = []
	for earned: int in [0, 199, 200, 400, 5000]:
		_net.roster[2].earned = earned
		got.append(AbilityShop.owned(AvatarBuild.from_wire(_net.match_._clean_build(2, wire))).size())
	_check("the host allows what the points pay for, and three at most", got == [1, 1, 2, 3, 3], got)
	var clean := AvatarBuild.from_wire(_net.match_._clean_build(2, wire))
	_check("and one wall move", clean.switches[&"wall_run"] and clean.switches[&"wall_climb"] and not clean.switches[&"wall_kick"], clean.switches)
	_net.unlocked = true
	var all := AvatarBuild.from_wire(_net.match_._clean_build(2, wire))
	_check("unless everything is unlocked", AbilityShop.owned(all).size() == 4 and all.switches[&"wall_run"] and all.switches[&"wall_kick"], all.switches)
	_net.unlocked = false
	_net.roster[2].earned = 0
	_hit(1, 2)
	await _wait(3)
	_check("a kill earns 100", _net.roster[1].earned == 100 and _net.roster[2].earned == 0, _net.roster)
	_put(1, Vector3(0, -40, 0))
	await _wait(3)
	_check("a fall earns nobody anything", _net.roster[1].earned == 100 and _net.roster[2].earned == 0, _net.roster)
	var points: MatchPoints = _net.match_.points
	_put(2, Vector3(20, 0, 1))
	_put(1, points.flag(3 - _net.team_of(1)))
	await _wait(3)
	_put(1, points.flag(_net.team_of(1)))
	await _wait(3)
	_check("a flag earns 200", _net.roster[1].earned == 300, _net.roster)
	_net.start_match(Mode.FREE_FOR_ALL, 0)
	await _wait(5)
	_check("a new match starts from nothing", _net.roster[1].earned == 0, _net.roster)
	await _stop()


## Killed by player 2, with a bullet and without. A shotgun has no quick final kill.
func _replay() -> void:
	for weapon: int in [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.SWORD]:
		var bullet := weapon == WeaponHolder.Kit.GUN
		await _host(Mode.FREE_FOR_ALL, 0, 2)
		_rules.tuning.replay_time = 5.0
		var replay: Node = _net.match_.local.get_node(^"../DeathReplay")
		var name := "a " + (WeaponHolder.Kit.find_key(weapon) as String).to_lower()
		_put(1, _who(2).global_position + Vector3(0, 0, -6.0 * signf(_who(2).global_position.z)))
		await _wait(300)
		var own := root.get_camera_3d()
		var died: Vector3 = _who(1).global_position
		_who(2).weapons.data.kit = weapon
		if weapon != WeaponHolder.Kit.SWORD:
			_shoot(2, 1)
		else:
			_hit(2, 1)
		await _wait(3)
		_check("%s: the replay starts" % name, replay.playing and root.get_camera_3d() != own and not _who(1).health.is_alive(), replay.playing)
		_check("%s: through the killer's eyes" % name, root.get_camera_3d().global_position.distance_to(_who(2).global_position + Vector3(0, 1.6, 0)) < 0.4, root.get_camera_3d().global_position)
		_check("%s: where you were" % name, replay._copies[1].global_position.distance_to(died) < 0.2 and replay._copies[1].visible, replay._copies[1].global_position)
		_check("%s: the real ones are hidden" % name, not _who(1).visible and not _who(2).visible and not _who(3).visible, "")
		var ends := 0
		var rode := 0
		for i: int in 400:
			await physics_frame
			rode += int(_camera().is_playing())
			if not replay.playing:
				ends = i + 3
				break
		_check("%s: back after 5 seconds" % name, absi(ends - 300) < 8 and _who(1).health.is_alive(), ends)
		_check("%s: the quick final kill is %s" % [name, "about 2 seconds" if bullet else "left out"], absi(rode - (108 if bullet else 0)) < 15, rode)
		await _wait(2)
		_check("%s: then everything is back" % name, root.get_camera_3d() == own and _who(2).visible and _who(3).visible and not _camera().is_playing()
				and not _who(1).input.is_still and _camera().hud.visible, root.get_camera_3d())
		_put(1, Vector3(0, -40, 0))
		await _wait(4)
		_check("%s: a fall has no replay" % name, not replay.playing and _who(1).health.is_alive(), replay.playing)
		await _stop()


## The host can make the replay shorter or longer.
func _replay_time() -> void:
	for seconds: float in [2.0, 3.0, 8.0]:
		_net.next_options = {&"free": {&"replay_time": seconds}} as Dictionary[StringName, Dictionary]
		await _host(Mode.FREE_FOR_ALL, 0, 1)
		_rules.tuning.replay_time = seconds  # _host() turned it off.
		_put(1, _who(2).global_position + Vector3(0, 0, -6.0 * signf(_who(2).global_position.z)))
		var replay: Node = _net.match_.local.get_node(^"../DeathReplay")
		await _wait(560)
		_shoot(2, 1)
		var ends := 0
		var rode := false
		var seen := false
		for i: int in 700:
			await physics_frame
			rode = rode or _camera().is_playing()
			seen = seen or (replay.playing and replay._now >= replay._died_at)
			if i > 5 and not replay.playing:
				ends = i
				break
		_check("%d seconds: back in time, and you see yourself die" % seconds, absi(ends - roundi(seconds * 60.0)) < 10 and _who(1).health.is_alive() and seen, [ends, seen])
		_check("%d seconds: the bullet %s" % [seconds, "has its camera" if seconds > 2.5 else "has no time for a camera"], rode == (seconds > 2.5), rode)
		await _stop()
	_net.next_options.clear()


func _camera() -> Node:
	return _net.match_.local.get_node(^"../KillCamera")


## The same, with a bullet.
func _shoot(attacker: int, victim: int) -> void:
	var at := _who(victim).global_position
	HealthComponent.bullet = [at + Vector3(0, 1.5, 12), at + Vector3(0, 1.2, 0.4)]
	_hit(attacker, victim)
	HealthComponent.bullet = []


func _final_kill() -> void:
	for killer: int in [2, 1]:
		await _host(Mode.FREE_FOR_ALL, 0, 2)
		_net.roster[killer].kills = 23
		_net.roster[killer].score = 23
		_shoot(killer, 3)
		await _wait(3)
		# See also "camera" in run_loadout_tests.gd.
		_check("kill 24 of player %d has no camera" % killer, not _camera().is_playing() and not _rules.over, _net.roster[killer])
		_shoot(killer, 3)
		var died: Vector3 = _who(3).health.died_at
		await _wait(3)
		_check("the last bullet of player %d wins" % killer, _rules.over, _net.roster[killer])
		if killer != 1:
			_check("only the killer sees the final kill", not _camera().is_playing(), "")
			await _stop()
			continue
		var body: Node3D = _who(3).get_node(^"Body")
		var hud: CanvasLayer = _camera().hud
		_check("the killer rides along", _camera().is_playing() and root.get_camera_3d() == _camera()._camera and not hud.visible, "")
		_check("the victim still stands there", body.visible and body.global_position.distance_to(died) < 0.01, body.global_position - died)
		var tick: int = _net.match_.tick
		await _wait(60)
		_check("the game itself goes on", _net.match_.tick >= tick + 55 and body.global_position.distance_to(died) < 0.01, _net.match_.tick - tick)
		await _wait(235)
		_check("then everything is back", not _camera().is_playing() and hud.visible and root.get_camera_3d() != _camera()._camera
				and not _who(1).input.is_still and body.process_mode == Node.PROCESS_MODE_INHERIT and not body._held, "")
		await _stop()
	for kit: int in [WeaponHolder.Kit.SHOTGUN, WeaponHolder.Kit.SNIPER]:
		await _host(Mode.FREE_FOR_ALL, 0, 2)
		_net.roster[1].kills = 24
		_net.roster[1].score = 24
		_who(1).weapons.data.kit = kit
		_shoot(1, 3)
		await _wait(3)
		_check("a win with weapon %d has %s" % [kit, "the camera" if kit == WeaponHolder.Kit.SNIPER else "no camera"],
				_rules.over and _camera().is_playing() == (kit == WeaponHolder.Kit.SNIPER), _rules.over)
		await _stop()


func _teams() -> void:
	await _host(Mode.TEAM_FIGHT, 3, 3)
	var sides: Array = _net.roster.values().map(func(one: Dictionary) -> int: return one.team)
	_check("even teams", sides.count(1) == 2 and sides.count(2) == 2, sides)
	var friend: int = [2, 3, 4].filter(func(id: int) -> bool: return _net.team_of(id) == _net.team_of(1))[0]
	var enemy: int = [2, 3, 4].filter(func(id: int) -> bool: return _net.team_of(id) != _net.team_of(1))[0]
	_check("friends cannot be hurt", _hit(1, friend) == 0.0 and _who(friend).health.current == 5.0, _who(friend).health.current)
	_check("you can still hurt yourself", _hit(1, 1, 0.5) == 0.5, "")
	# The sword does not even aim at friends.
	var me := _who(1)
	me.weapons.data.kit = WeaponHolder.Kit.SWORD
	_put(1, Vector3(0, 0, 1.0))
	_put(friend, Vector3(0, 0, -0.6))
	_put(enemy, Vector3(14, 0, 16))
	await _wait(3)
	_check("no stab for a friend", me.weapons.sword.stab_target(me.weapons, 0.0, 0.0) == null, "")
	_put(enemy, Vector3(0, 0, -0.6))
	_put(friend, Vector3(14, 0, 16))
	await _wait(3)
	_check("but for an enemy", me.weapons.sword.stab_target(me.weapons, 0.0, 0.0) == _who(enemy), "")
	# An Avatar slams down between a friend and an enemy.
	me.set_class(AvatarBuild.new().mobility())
	_put(1, Vector3(0, 0, 0))
	_put(friend, Vector3(1.2, 0, 0))
	_put(enemy, Vector3(-1.2, 0, 0))
	await _wait(3)
	var hurt := [false]
	me.abilities.pounded.connect(func(_center: Vector3, hit: bool, _killed: bool) -> void: hurt[0] = hit, CONNECT_ONE_SHOT)
	_net.match_._set_acting(1)
	PoundState._blast(me.motor, 1.0)
	_net.match_._set_acting(0)
	_check("a ground pound spares friends", _who(friend).health.current == 5.0 and _who(enemy).health.current < 5.0 and hurt[0],
			[_who(friend).health.current, _who(enemy).health.current])
	me.set_class(Classes.LOADOUTS[0])
	await _wait(40)
	_hit(1, enemy)
	await _wait(3)
	_check("a kill counts for the team", _rules.team_scores[_net.team_of(1)] == 1 and _net.roster[1].score == 1, _rules.team_scores)
	var before: int = _net.team_of(1)
	_net.switch_team()
	_check("switching sides", _net.team_of(1) == 3 - before, _net.team_of(1))
	var lone: int = [1, 2, 3, 4].filter(func(id: int) -> bool: return _net.team_of(id) == before)[0]
	_net._switch(lone)
	_check("even the last one of a team", _net.team_of(lone) == 3 - before and _net._team_size(before) == 0, _net.team_of(lone))
	await _stop()


func _hill() -> void:
	await _host(Mode.HILL, 0, 2)
	var spot: Vector3 = _rules.hill_place()
	var far := Vector3(21, 0, 27)
	for id: int in [1, 2, 3]:
		_put(id, far + Vector3(-id * 1.2, 0, 0))
	await _wait(5)
	_check("nobody on it", _rules.hill_owner == 0, _rules.hill_owner)
	_put(2, spot + Vector3(1, 0, 2))
	await _wait(125)
	_check("alone on the hill scores each second", _rules.hill_owner == 2 and _net.roster[2].score == 2, _net.roster[2].score)
	_put(3, spot + Vector3(-1, 0, 2))
	await _wait(65)
	_check("two on it score nothing", _rules.hill_owner == CONTESTED and _net.roster[2].score == 2 and _net.roster[3].score == 0, _rules.hill_owner)
	_put(3, spot + Vector3(-1, -3.6, 2))
	await _wait(5)
	_check("under the roof is not on it", _rules.hill_owner == 2, _rules.hill_owner)
	_rules._hill_ticks = 2
	await _wait(5)
	_check("the hill moves on", _rules.hill == 1 and _rules.hill_owner == 0 and _rules.hill_place() != spot, _rules.hill)
	var close := []
	for i: int in 30:
		_net.match_._place_at_spawn(2)
		var away := MovementMotor.flatten(_who(2).motor.data.position - _rules.hill_place()).length()
		if away < 12.0:
			close.append(away)
	_check("nobody comes back next to it", close.is_empty(), close)
	_net.roster[2].score = 59
	_put(1, far)
	_put(3, far + Vector3(-2, 0, 0))
	_put(2, _rules.hill_place())
	await _wait(65)
	_check("60 seconds win", _rules.over and _rules.winner == "P2", _rules.winner)
	await _stop()


func _flags() -> void:
	await _host(Mode.FLAGS, 1, 1)
	var points: MatchPoints = _net.match_.points
	var mine: int = _net.team_of(1)
	var theirs := 3 - mine
	var home := points.flag(mine)
	var goal := points.flag(theirs)
	_check("both spawn at home", signf(_who(1).global_position.z) == signf(home.z) and signf(_who(2).global_position.z) == signf(goal.z), _who(1).global_position)
	_put(1, home)
	await _wait(3)
	_check("your own flag stays", _rules.flags[mine][0] == FlagState.HOME, _rules.flags)
	_put(2, Vector3(20, 0, 1))
	_put(1, goal)
	await _wait(3)
	_check("theirs you take", _rules.flags[theirs][0] == FlagState.CARRIED and _rules.flags[theirs][1] == 1, _rules.flags)
	_put(1, Vector3(0, 3.2, 0))
	await _wait(3)
	_hit(2, 1)
	await _wait(3)
	var lies: Vector3 = _rules.flags[theirs][2]
	_check("whoever dies drops it there", _rules.flags[theirs][0] == FlagState.DROPPED and lies.distance_to(Vector3(0, 3.2, 0)) < 0.2, _rules.flags)
	_put(2, lies)
	await _wait(3)
	_check("its team brings it back", _rules.flags[theirs][0] == FlagState.HOME, _rules.flags)
	_put(2, home)
	await _wait(3)
	_put(1, goal)
	await _wait(3)
	_put(1, home)
	await _wait(3)
	_check("no score while your own is away", _rules.team_scores == [0, 0, 0] and _rules.flags[theirs][0] == FlagState.CARRIED, _rules.flags)
	_put(2, Vector3(20, 0, 1))
	await _wait(2)
	_hit(1, 2)
	await _wait(3)
	_put(1, _rules.flags[mine][2])
	await _wait(3)
	_put(1, home)
	await _wait(3)
	_check("a flag brought home scores", _rules.team_scores[mine] == 1 and _net.roster[1].score == 1 and _rules.flags[theirs][0] == FlagState.HOME, _rules.team_scores)
	_put(1, goal)
	await _wait(3)
	_put(1, Vector3(20, 0, 1))
	await _wait(2)
	_hit(2, 1)
	await _wait(1100)
	_check("a dropped flag waits", _rules.flags[theirs][0] == FlagState.DROPPED, _rules.flags[theirs])
	await _wait(120)
	_check("and goes home after 20 seconds", _rules.flags[theirs][0] == FlagState.HOME, _rules.flags[theirs])
	_put(1, goal)
	await _wait(3)
	_put(1, Vector3(0, -40, 0))
	await _wait(3)
	_check("a flag out of reach goes home at once", _rules.flags[theirs][0] == FlagState.HOME, _rules.flags[theirs])
	_put(2, home)
	await _wait(3)
	_net._remove(2)
	await _wait(3)
	_check("someone who leaves drops it", _rules.flags[mine][0] == FlagState.DROPPED, _rules.flags[mine])
	await _stop()


## Two players, on teams of their own. Player 1 attacks first if asked.
func _breach_host(attacks: bool) -> Object:
	await _host(Mode.BREACH, 0, 1)
	var breach: Object = _rules.breach
	breach.attackers = _net.team_of(1) if attacks else 3 - _net.team_of(1)
	return breach


func _breach_go(breach: Object) -> void:
	for i: int in 400:
		if breach.stage == BreachRound.ATTACK:
			return
		await physics_frame


func _breach() -> void:
	var tuning: MatchTuning = _rules_tuning()
	var breach: Object = await _breach_host(true)
	var mine: int = _net.team_of(1)
	var points: MatchPoints = _net.match_.points
	_check("the first round waits for everyone", breach.stage == BreachRound.WAITING and _who(1).motor.data.held_ticks > 0, breach.stage)
	_check("both start at home", signf(_who(1).global_position.z) == signf(points.flag(mine).z) and signf(_who(2).global_position.z) != signf(points.flag(mine).z), _who(1).global_position)
	_check("the points are near the defenders", signf(breach.place(0).z) == signf(points.flag(3 - mine).z), breach.place(0))
	await _breach_go(breach)
	_check("then the attack runs", breach.stage == BreachRound.ATTACK and _rules.seconds_left == ceili(tuning.breach_attack_time), _rules.seconds_left)
	# Arming, and what stops it.
	_put(2, breach.place(0))
	await _wait(60)
	_check("defenders cannot arm it", breach.progress == [0, 0], breach.progress)
	_put(1, breach.place(0) + Vector3(1.0, 0, 0))
	await _wait(60)
	_check("with both there nothing happens", breach.progress[0] == 0 and breach.contested[0], [breach.progress, breach.contested])
	_put(2, points.flag(3 - mine))
	await _wait(120)
	var half: float = breach.share(0)
	_check("alone it goes on", half > 0.4 and half < 0.6 and not breach.contested[0], half)
	_put(1, points.flag(mine))
	await _wait(70)
	_check("and comes undone without anyone", breach.progress == [0, 0], breach.progress)
	_put(1, breach.place(1))
	await _wait(Ticks.from_seconds(tuning.arm_time) + 3)
	_check("four seconds arm it", breach.stage == BreachRound.ARMED and breach.site == 1 and breach.armed_by == 1, [breach.stage, breach.site])
	_check("whoever armed it gets that", _net.roster[1].arms == 1 and _net.roster[1].score == 1 and _net.roster[1].points == tuning.arm_points, _net.roster[1])
	_check("the charge burns down", _rules.seconds_left in [ceili(tuning.fuse_time) - 1, ceili(tuning.fuse_time)], _rules.seconds_left)
	# It goes off.
	_put(1, points.flag(mine))
	await _wait(Ticks.from_seconds(tuning.fuse_time) + 3)
	_check("and blows up", breach.stage == BreachRound.DONE and breach.how == How.BLOWN and _rules.team_scores[mine] == 1 and _rules.team_scores[3 - mine] == 0, _rules.team_scores)
	_check("nobody gets hurt after it", _hit(1, 2) == 0.0, "")
	await _wait(Ticks.from_seconds(tuning.breach_pause) + 3)
	_check("then the sides change over", breach.number == 2 and breach.attackers == 3 - mine and breach.stage == BreachRound.WAITING and breach.site == -1, [breach.number, breach.attackers])
	_check("and everyone is home and waits", signf(_who(1).global_position.z) == signf(points.flag(mine).z) and _who(1).motor.data.held_ticks > 0, _who(1).global_position)
	# Defusing.
	await _breach_go(breach)
	_put(2, breach.place(0))
	await _wait(Ticks.from_seconds(tuning.arm_time) + 3)
	_check("now the others arm it", breach.stage == BreachRound.ARMED and breach.armed_by == 2, breach.armed_by)
	_put(1, breach.place(0) + Vector3(1.0, 0, 0))
	await _wait(60)
	_check("not defused while they stand there", breach.progress[0] == 0 and breach.contested[0], breach.progress)
	_hit(1, 2)
	await _wait(3)
	_check("whoever dies is back at home", _who(2).health.is_alive() and not breach.is_on(0, _who(2).global_position), _who(2).global_position)
	await _wait(Ticks.from_seconds(tuning.defuse_time) + 3)
	_check("six seconds defuse it", breach.stage == BreachRound.DONE and breach.how == How.DEFUSED and _rules.team_scores[mine] == 2 and _net.roster[1].defuses == 1, [breach.stage, _rules.team_scores])
	# The time runs out.
	await _wait(Ticks.from_seconds(tuning.breach_pause) + 3)
	await _breach_go(breach)
	breach._ticks_left = 5
	await _wait(10)
	_check("without a charge the defenders win", breach.how == How.HELD and _rules.team_scores[3 - mine] == 1 and _rules.winner_team == 0, _rules.team_scores)
	await _wait(Ticks.from_seconds(tuning.breach_pause) + 3)
	await _breach_go(breach)
	_put(2, breach.place(1))
	await _wait(30)
	breach._ticks_left = 2
	await _wait(60)
	_check("whoever is at it may finish", breach.stage == BreachRound.ATTACK and _rules.seconds_left == 0, breach.stage)
	_put(2, points.flag(3 - mine))
	await _wait(60)
	_check("but not come back to it", breach.stage == BreachRound.DONE and breach.how == How.HELD and _rules.team_scores[mine] == 3, [breach.stage, _rules.team_scores])
	# The last round.
	await _wait(Ticks.from_seconds(tuning.breach_pause) + 3)
	await _breach_go(breach)
	_rules.team_scores[mine] = tuning.breach_rounds - 1
	_put(1, breach.place(0))
	await _wait(Ticks.from_seconds(tuning.arm_time) + 3)
	breach._ticks_left = 2
	await _wait(4)
	_check("enough rounds win the match", _rules.over and _rules.winner_team == mine and breach.how == How.BLOWN, [_rules.over, _rules.winner_team])
	await _stop()


func _rules_tuning() -> MatchTuning:
	return load("res://tuning/match.tres")


## What is drawn and packed, on both sides and at every stage.
func _breach_screen() -> void:
	for attacks: bool in [true, false]:
		var breach: Object = await _breach_host(attacks)
		var view: Node = _net.match_.points.find_children("*", "", true, false).filter(func(one: Node) -> bool: return one.get_script() and one.get_script().resource_path.ends_with("breach_view.gd")).front()
		await process_frame
		await process_frame
		_check("rings on both points", view._rings.all(func(ring: MeshInstance3D) -> bool: return ring.visible) and view._rings[0].global_position.distance_to(breach.place(0)) < 1.0, "")
		_check("no charge yet", not view._charge.visible, "")
		await _breach_go(breach)
		var worker := 1 if attacks else 2
		_put(worker, breach.place(0))
		await _wait(30)
		await process_frame
		var copy: Object = (breach.get_script() as GDScript).new()
		copy.follow(bytes_to_var(var_to_bytes(breach.pack())))
		_check("the others get all of it", copy.pack() == breach.pack() and copy.progress[0] > 0, copy.pack())
		await _wait(Ticks.from_seconds(_rules_tuning().arm_time))
		await process_frame
		await process_frame
		_check("the charge lies there", view._charge.visible and view._charge.global_position.distance_to(breach.place(0)) < 0.1 and not view._rings[1].visible, view._charge.global_position)
		breach._ticks_left = 2
		await _wait(5)
		await process_frame
		await process_frame
		_check("and is gone after the blast", breach.stage == BreachRound.DONE and not view._charge.visible, breach.stage)
		await _stop()


## Skips the kickoff and leaves the core lying in the middle.
func _core_down() -> void:
	for i: int in 400:
		await physics_frame
		if _rules.core.stage == Stage.LOOSE:
			break


## One command for whoever has no computer of their own.
func _press(id: int, buttons: int, yaw: float = 0.0, pitch: float = 0.0) -> void:
	for pressed: int in [0, buttons]:
		var command := InputCommand.new()
		command.tick = _who(id).current_tick
		command.yaw = yaw
		command.pitch = pitch
		command.buttons = pressed
		_net.match_._set_acting(id)
		_who(id).simulate_tick(command)
		_net.match_._set_acting(0)


func _core() -> void:
	await _host(Mode.CORE, 0, 3)
	var core: Object = _rules.core
	var middle: Vector3 = _net.match_.points.core_start
	_check("only on a map with rings", Maps.ALL[_net.map].plays.has(&"core") and core.hoops.size() == 2, Maps.ALL[_net.map].name)
	var mine: int = _net.team_of(1)
	var friend: int = [2, 3, 4].filter(func(id: int) -> bool: return _net.team_of(id) == mine)[0]
	var enemy: int = [2, 3, 4].filter(func(id: int) -> bool: return _net.team_of(id) != mine)[0]
	var far: Vector3 = _net.match_.points.home_spawns(mine)[0]
	_check("the core comes down first", core.stage == Stage.WAITING and core.position.y > middle.y + 5.0, core.position)
	var from := _who(2).motor.data.position
	for i: int in 20:
		_press(2, InputCommand.Action.JUMP)
	_check("nobody moves before that", _who(2).motor.data.position.distance_to(from) < 0.1 and _who(2).motor.data.held_ticks > 0, _who(2).motor.data.held_ticks)
	await _core_down()
	_check("then it lies in the middle", core.position.distance_to(middle) < 0.4, core.position)
	_put(enemy, middle + Vector3(1.0, 0, 0))
	await _wait(3)
	_check("whoever gets there has it", core.stage == Stage.CARRIED and core.holder == enemy and _who(enemy).weapons.has_core(), core.holder)
	_put(1, middle + Vector3(4.0, 0, 0))
	var health: float = _who(1).health.current
	_who(enemy).weapons.data.kit = WeaponHolder.Kit.SWORD
	for i: int in 30:
		_press(enemy, InputCommand.Action.BLOCK, -PI * 0.5)
	_check("no weapon while carrying", not _who(enemy).weapons.data.blocking and _hit(enemy, 1, 10.0) == 0.0 and _who(1).health.current == health, _who(1).health.current)
	_who(enemy).abilities.simulate(InputCommand.new())
	_check("but the moves stay", _who(enemy).abilities.has_sword_moves() and _who(enemy).abilities.can_grapple(), "")

	# Knocked loose.
	_hit(1, enemy, 1.5)
	await _wait(130)
	_hit(1, enemy, 1.5)
	await _wait(3)
	_check("3 ticks of damage over a long time is not enough", core.holder == enemy, core.holder)
	_hit(1, enemy, 0.5)
	await _wait(2)
	_check("2 ticks in 2 seconds are", core.stage == Stage.LOOSE and not _who(enemy).weapons.has_core() and _who(enemy).health.is_alive(), _who(enemy).health.current)
	_put(1, far)
	await _wait(40)
	_check("it falls to the ground", core.stage == Stage.LOOSE and core.position.y < _who(enemy).motor.data.position.y + 0.7, core.position)
	await _wait(60)
	_check("whoever lost it can take it again after a second", core.holder == enemy, core.holder)
	_hit(1, enemy)
	await _wait(2)
	_check("the dead drop it", core.stage == Stage.LOOSE and _who(enemy).health.is_alive() and not _who(enemy).weapons.has_core(), core.stage)

	# Passing.
	_put(enemy, _net.match_.points.home_spawns(3 - mine)[0])
	_put(friend, middle)
	await _wait(60)
	_put(friend, core.position - Vector3.UP * 0.28)
	await _wait(3)
	_check("a teammate picks it up", core.holder == friend, core.holder)
	_put(friend, middle)
	_put(1, middle + Vector3(0, 0, 9))
	await _wait(16)
	for i: int in 8:
		_press(friend, 0, PI)  # Nobody runs their ticks for them.
	_press(friend, InputCommand.Action.FIRE, PI)
	_check("thrown", core.stage == Stage.LOOSE and _who(friend).weapons.data.carry_ticks < 0, core.stage)
	await _wait(25)
	_check("and caught 9 m away", core.holder == 1, [core.holder, core.position])
	await _wait(30)
	for i: int in 12:
		_press(friend, 0, PI)
	_check("the weapon comes back", _who(friend).weapons.data.carry_ticks == 0, _who(friend).weapons.data.carry_ticks)
	core.on_gone(1, _who(1).motor.data.position)
	_who(1).weapons.lose_core()
	_put(1, far)
	core._ball.throw(Vector3(0, -10, 0), Vector3.ZERO)
	await _wait(2)
	_check("a core out of reach comes back to the middle", core.stage == Stage.WAITING and not core.is_kickoff, core.stage)
	await _core_down()
	_check("without a new kickoff", _who(1).motor.data.held_ticks == 0 and core.position.distance_to(middle) < 0.4, core.position)
	_net._remove(enemy)
	await _stop()
	_check("the rules end with the match", HealthComponent.peace == false, "")


func _core_goals() -> void:
	await _host(Mode.CORE, 0, 3)
	var core: Object = _rules.core
	var middle: Vector3 = _net.match_.points.core_start
	var mine: int = _net.team_of(1)
	var theirs := 3 - mine
	var enemy: int = [2, 3, 4].filter(func(id: int) -> bool: return _net.team_of(id) == theirs)[0]
	var ring: CoreHoop = core.hoops[theirs]
	var own: CoreHoop = core.hoops[mine]
	var inwards: Vector3 = MovementMotor.flatten(-ring.global_position).normalized()
	await _core_down()
	# Thrown in from the floor in front of the ring.
	_put(2, middle)
	await _wait(3)
	var thrower: int = core.holder
	var team: int = _net.team_of(thrower)
	ring = core.hoops[3 - team]
	inwards = MovementMotor.flatten(-ring.global_position).normalized()
	core.on_thrown(ring.global_position + inwards * 8.0, -inwards * 36.0, thrower)
	_who(thrower).weapons.lose_core()
	await _wait(20)
	_check("a throw through the ring is 1", core.stage == Stage.SCORED and core.goal_points == 1 and _rules.team_scores[team] == 1 and _net.roster[thrower].score == 1, _rules.team_scores)
	_check("nobody is hurt while they celebrate", _hit(1, enemy, 10.0) == 0.0, _who(enemy).health.current)
	await _wait(152)
	var homes: Array = _net.match_.players.keys().map(func(id: int) -> bool:
		return _net.match_.points.home_spawns(_net.team_of(id)).any(func(spot: Vector3) -> bool: return spot.distance_to(_who(id).motor.data.position) < 0.3))
	_check("then everyone is back at a spawn", core.stage == Stage.WAITING and core.is_kickoff and homes.count(true) == 4, homes)
	var apart := INF
	for a: int in _net.match_.players:
		for b: int in _net.match_.players:
			if a < b:
				apart = minf(apart, _who(a).motor.data.position.distance_to(_who(b).motor.data.position))
	_check("each at their own, and waits", apart > 1.5 and _who(2).motor.data.held_ticks > 100, "%.1f m" % apart)

	# Carried through, from the front and too low.
	await _core_down()
	_put(1, middle)
	await _wait(3)
	ring = core.hoops[theirs]
	inwards = MovementMotor.flatten(-ring.global_position).normalized()
	var me := _who(1)
	for way: Array in [[-ring.radius - 2.0, false], [0.0, true]]:
		me.motor.teleport(ring.global_position + inwards * 1.5 + Vector3.UP * (float(way[0]) - 0.9))
		core._carrier_was = core._middle(me)
		me.motor.data.velocity = -inwards * 20.0
		me.motor.data.grounded = false
		await _wait(12)
		_check("carried %s" % ("through the ring is 2" if way[1] else "under the ring is nothing"),
				(core.stage == Stage.SCORED) == way[1] and _net.roster[1].score == (2 + (1 if thrower == 1 else 0) if way[1] else (1 if thrower == 1 else 0)), [core.stage, _rules.team_scores])
	_check("and the core is gone", not me.weapons.has_core() and core.goal_points == 2, core.goal_points)
	await _wait(155)

	# Through your own ring.
	await _core_down()
	_put(1, middle)
	await _wait(3)
	var before: Array = _rules.team_scores.duplicate()
	inwards = MovementMotor.flatten(-own.global_position).normalized()
	me.motor.teleport(own.global_position + inwards * 1.5 + Vector3.DOWN * 0.9)
	core._carrier_was = core._middle(me)
	me.motor.data.velocity = -inwards * 20.0
	await _wait(12)
	_check("carrying it through your own ring is nothing", core.stage == Stage.CARRIED and _rules.team_scores == before, core.stage)
	var score: int = _net.roster[1].score
	core.on_thrown(own.global_position + inwards * 6.0, -inwards * 36.0, 1)
	me.weapons.lose_core()
	await _wait(15)
	_check("throwing it in there is a point for them", _rules.team_scores[theirs] == before[theirs] + 1 and _net.roster[1].score == score, _rules.team_scores)
	_rules.team_scores[mine] = _rules.goal() - 1
	await _wait(155)
	await _core_down()
	_put(1, middle)
	await _wait(3)
	ring = core.hoops[theirs]
	inwards = MovementMotor.flatten(-ring.global_position).normalized()
	core.on_thrown(ring.global_position + inwards * 6.0, -inwards * 36.0, 1)
	me.weapons.lose_core()
	await _wait(15)
	_check("7 points win", _rules.over and _rules.winner_team == mine, _rules.team_scores)
	_rules._ticks_left = 2
	await _wait(3)
	await _loaded()
	await _wait(5)
	_check("and the next match needs a ring too", Maps.ALL[_net.map].plays.has(&"core") and _rules.mode == Mode.CORE and _rules.team_scores == [0, 0, 0], _net.map)
	_net.next_mode = 0
	_net.next_map = 0
	await _stop()


## Two friends on one side, and the next match leaves them there.
func _sides() -> void:
	await _host(Mode.CORE, 0, 1)
	_check("two players start apart", _net.team_of(1) != _net.team_of(2), "")
	await _core_down()
	_put(1, _net.match_.points.core_start)
	await _wait(3)
	_check("with the core in hand", _rules.core.holder == 1, _rules.core.holder)
	var heard: Array[String] = []
	_net.news.connect(func(text: String) -> void: heard.append(text))
	_net.switch_team()
	await _wait(2)
	var side: int = _net.team_of(2)
	_check("one changes to the other's side", _net.team_of(1) == side and heard.any(func(text: String) -> bool: return text.contains("team now")), heard)
	_check("and starts at the new home, without the core", not _who(1).weapons.has_core() and _rules.core.stage == Stage.LOOSE
			and _net.match_.points.home_spawns(side).any(func(spot: Vector3) -> bool: return spot.distance_to(_who(1).motor.data.position) < 0.3), _who(1).motor.data.position)
	_net.start_match(Mode.CORE, _net.map)
	await _loaded()
	await _wait(3)
	_check("the next match keeps the sides", _net.team_of(1) == side and _net.team_of(2) == side, [_net.team_of(1), _net.team_of(2)])
	await _stop()
	await _host(Mode.CORE, 0, 3)
	for id: int in [2, 3, 4]:
		_net.roster[id].team = 1
	_net.roster[1].team = 1
	_net._even_out_teams()
	_check("teams nobody chose are still evened out", _net._team_size(1) == 2, _net._team_size(1))
	await _stop()


## Player 1 and a friend, both far from anyone else, on a big floor in the sky.
func _pass_field() -> Vector3:
	await _host(Mode.CORE, 0, 2)
	for id: int in [1, 2, 3]:
		_net.roster[id].team = 1 if id < 3 else 2
	var floor_block := _box(Vector3(0, 59, 0), Vector3(120, 1, 120))
	current_scene.add_child(floor_block)
	await _core_down()
	_put(3, Vector3(-40, 60, -40))
	return Vector3(0, 60, 0)


## Player 1 throws from the middle of the field to a friend who stands this far
## ahead and to the side. Returns who has it in the end, the closest it came,
## and how far it was from them when they got it.
func _pass(field: Vector3, place: Vector3, pitch: float = 0.1) -> Array:
	var core: Object = _rules.core
	_put(1, field)
	_put(2, field + place)
	await _wait(3)
	core._send_down(0.0, false)
	core._let_loose(field + Vector3.UP, Vector3.ZERO, 0.0, 0.0)
	core._catch(1, _who(1))
	core.on_thrown(field + Vector3.UP * 1.6, Basis.from_euler(Vector3(pitch, 0, 0)) * Vector3.FORWARD * 36.0, 1)
	_who(1).weapons.lose_core()
	var closest := INF
	var last := INF
	for i: int in 90:
		await physics_frame
		if core.stage == Stage.CARRIED:
			break
		last = MovementMotor.flatten(core.position - _who(2).global_position).length()
		closest = minf(closest, last)
	return [core.holder, closest, last]


func _core_pass() -> void:
	var field := await _pass_field()
	var core: Object = _rules.core
	GameSettings.turn(GameSettings.AUTO_CATCH, false)
	GameSettings.turn(GameSettings.PASS_LOCK, false)
	var plain := await _pass(field, Vector3(2.4, 0, -14))
	_check("without help a pass 2.4 m off is missed", plain[0] == 0 and plain[1] > 2.0, plain)
	GameSettings.turn(GameSettings.AUTO_CATCH, true)
	var caught := await _pass(field, Vector3(2.4, 0, -14))
	_check("auto-catch gets it", caught[0] == 2, caught)
	_check("where it comes closest", caught[2] < 2.7, caught)
	GameSettings.slide(GameSettings.CATCH_REACH, 2.0)
	caught = await _pass(field, Vector3(2.4, 0, -14))
	_check("not with a shorter distance on the slider", caught[0] == 0, caught)
	GameSettings.slide(GameSettings.CATCH_REACH, 6.0)
	caught = await _pass(field, Vector3(5.0, 0, -14))
	_check("further away with a longer one", caught[0] == 2, caught)
	_net.roster[2].team = 2
	caught = await _pass(field, Vector3(2.4, 0, -14))
	_check("an enemy gets no help", caught[0] == 0, caught)
	_net.roster[2].team = 1
	GameSettings.turn(GameSettings.AUTO_CATCH, false)

	# The lock-on.
	GameSettings.turn(GameSettings.PASS_LOCK, true)
	_put(1, field)
	_put(2, field + Vector3(2, 0, -14))
	await _wait(3)
	var eye := field + Vector3.UP * 1.6
	_check("locks on near a teammate", core.find_receiver(1, eye, Vector3.FORWARD) == 2, "")
	_check("not when looking elsewhere", core.find_receiver(1, eye, Vector3.FORWARD.rotated(Vector3.UP, 0.3)) == 0, "")
	_check("also when aiming over them", core.find_receiver(1, eye, Vector3(0.14, 0.3, -1)) == 2, "")
	_net.roster[2].team = 2
	_check("never on an enemy", core.find_receiver(1, eye, Vector3.FORWARD) == 0, "")
	_net.roster[2].team = 1
	var wall := _box(field + Vector3(0, 0, -7), Vector3(8, 4, 1))
	current_scene.add_child(wall)
	await _wait(3)
	_check("nor through a wall", core.find_receiver(1, eye, Vector3.FORWARD) == 0, "")
	wall.free()
	await _wait(2)
	GameSettings.slide(GameSettings.PASS_CURVE, 0.0)
	var straight := await _pass(field, Vector3(2.4, 0, -14))
	_check("no curve at 0%", absf(straight[1] - plain[1]) < 0.1, straight)
	GameSettings.slide(GameSettings.PASS_CURVE, 40.0)
	var bent := await _pass(field, Vector3(2.4, 0, -14))
	_check("a slight curve at 40%", bent[1] < plain[1] - 0.4 and bent[1] > 0.5, bent)
	GameSettings.slide(GameSettings.PASS_CURVE, 100.0)
	bent = await _pass(field, Vector3(2.4, 0, -14))
	_check("more at 100%", bent[0] == 2, bent)
	GameSettings._config = null
	await _stop()


func _core_hook() -> void:
	var field := await _pass_field()
	var core: Object = _rules.core
	var me := _who(2)  # Nobody else runs their ticks.
	me.set_class(AvatarBuild.new().mobility())
	for on: bool in [true, false]:
		GameSettings.turn(GameSettings.GRAPPLE_SNITCH, on)
		_put(1, field + Vector3(30, 0, 0))
		_put(2, field)
		await _wait(2)
		core._let_loose(field + Vector3(0, 0.3, -12), Vector3.ZERO, 0.0, 0.0)
		await _wait(3)
		var way: Vector3 = core.position - me.motor.eye_position()
		var pitch := asin(way.normalized().y)
		me.abilities.data.grapple_cooldown_ticks = 0
		_press(2, InputCommand.Action.GRAPPLE, 0.0, pitch)
		var hauled := false
		for i: int in 60:
			await physics_frame
			_press(2, 0, 0.0, pitch)
			hauled = hauled or core._hooked_by == 2
			if core.stage == Stage.CARRIED:
				break
		var moved := me.motor.data.position.distance_to(field)
		if on:
			_check("the grapple brings the core", hauled and core.holder == 2 and me.weapons.has_core(), [hauled, core.holder])
			_check("and the player stays", moved < 0.5, "%.2f m" % moved)
			core.on_gone(2, field)
			me.weapons.lose_core()
			me.abilities.reset()
		else:
			_check("turned off, it pulls the player as before", not hauled and moved > 3.0, "%.2f m" % moved)
	GameSettings._config = null
	await _stop()


## Waits until the bludgers and the snitch fly.
func _bedlam_up() -> void:
	for i: int in 600:
		await physics_frame
		if _rules.bedlam.balls.all(func(ball: Object) -> bool: return ball._flight.flying and ball._flight.velocity.length() > 5.0):
			return


func _everyone_away() -> void:
	for id: int in _net.match_.players:
		_who(id).collision_layer = 0  # As if they were not there.


func _bedlam() -> void:
	await _host(Mode.BEDLAM, 0, 3)
	var bedlam: Object = _rules.bedlam
	var balls: Array = bedlam.bludgers
	_check("bedlam needs rings too", Maps.plays(_net.map, &"bedlam"), _net.map)
	_check("everyone waits at home first", _who(2).motor.data.held_ticks > 0 and balls.all(func(ball: Object) -> bool: return ball.stage == Stage.WAITING), balls.size())
	_everyone_away()
	await _bedlam_up()
	var apart := 0.0
	for i: int in 300:
		await physics_frame
	for ball: Object in balls:
		for other: Object in balls:
			apart = maxf(apart, ball.position.distance_to(other.position))
	_check("several bludgers fly, each its own way", balls.size() > 2 and balls.all(func(ball: Object) -> bool: return ball._flight.flying) and apart > 8.0, "%.1f m" % apart)
	var mine: int = _net.team_of(1)
	var ring: CoreHoop = balls[0].hoops[3 - mine]
	var inwards := Vector3(0, 0, -signf(ring.global_position.z))
	# Flying through a ring by itself.
	balls[0]._flight.start(ring.global_position + inwards * 2.0, -inwards * 19.0)
	balls[0]._flight.route = PackedVector3Array([ring.global_position - inwards * 8.0])
	var passed := false
	for i: int in 30:
		var was: Vector3 = balls[0].position
		await physics_frame
		passed = passed or ring.is_passed(was, balls[0].position)
	_check("one that flies through a ring by itself is no goal", passed and _rules.team_scores == [0, 0, 0] and balls[0].stage == Stage.LOOSE, [passed, _rules.team_scores])
	# Two at once in one pair of hands.
	_who(1).collision_layer = 2
	balls[0]._catch(1, _who(1))
	_check("caught out of the air", _who(1).weapons.has_core() and balls[0].holder == 1 and not balls[0]._flight.flying, balls[0].stage)
	_check("nobody takes a second one", balls[1]._nearest(_net.match_.players, _who(1).global_position + Vector3.UP, _who(1).global_position + Vector3.UP) == 0, "")
	var earned: int = _net.roster[1].earned
	_rules.on_thrown(ring.global_position + inwards * 6.0, -inwards * 36.0, 1)
	_who(1).weapons.lose_core()
	_who(1).collision_layer = 0
	_check("thrown, only that one", balls[0].stage == Stage.LOOSE and not balls[0]._flight.flying, balls[0].stage)
	await _wait(20)
	_check("through the ring is 1", _rules.team_scores[mine] == 1 and _net.roster[1].score == 1 and _net.roster[1].earned > earned, _rules.team_scores)
	_check("and the others play on", not _rules.is_peaceful() and balls[1].stage == Stage.LOOSE and _who(1).motor.data.held_ticks == 0, [balls[1].stage, _who(1).motor.data.held_ticks])
	var back := false
	for i: int in 600:
		await physics_frame
		back = back or balls[0].stage == Stage.WAITING
		if back and balls[0]._flight.flying:
			break
	_check("it comes back in the middle and flies again", back and balls[0]._flight.flying, balls[0].stage)
	# A throw at nothing.
	balls[1]._catch(1, _who(1))
	_rules.on_thrown(bedlam.bludgers[1].points.core_start + Vector3.UP * 2.0, Vector3(0, 8, 0), 1)
	_who(1).weapons.lose_core()
	await _wait(roundi(60 * bedlam.tuning.bludger_rest) - 10)
	_check("a throw is a throw at first", not balls[1]._flight.flying, "")
	await _wait(20)
	_check("then it takes off", balls[1]._flight.flying and balls[1]._touched_by == 0, "")
	# The grapple takes the one you look at, whatever the setting for Core Run says.
	GameSettings.turn(GameSettings.GRAPPLE_SNITCH, false)
	var me := _who(2)
	var field := Vector3(0, 60, 0)
	current_scene.add_child(_box(Vector3(0, 59, 0), Vector3(120, 1, 120)))
	me.collision_layer = 2
	_check("everyone has the grapple", range(1, 5).all(func(id: int) -> bool: return _who(id).abilities.mobility.grapple), "")
	me.set_class(AvatarBuild.new().mobility())
	_put(2, field)
	await _wait(2)
	balls[2]._let_loose(field + Vector3(0, 0.3, -12), Vector3.ZERO, 0.0, 0.0)
	balls[3]._let_loose(field + Vector3(-5, 0.3, -9), Vector3.ZERO, 0.0, 0.0)
	await _wait(3)
	var way: Vector3 = balls[2].position - me.motor.eye_position()
	var pitch := asin(way.normalized().y)
	me.abilities.data.grapple_cooldown_ticks = 0
	_look(2, 0.0, pitch)
	_press(2, InputCommand.Action.GRAPPLE, 0.0, pitch)
	for i: int in 60:
		await physics_frame
		_look(2, 0.0, pitch)
		_press(2, 0, 0.0, pitch)
		if me.weapons.has_core():
			break
	_check("the grapple brings the one you look at", balls[2].holder == 2 and balls[3].holder == 0, balls.map(func(ball: Object) -> int: return ball.holder))
	await _ball_grapple(balls, field)
	await _bludger_hits(balls, field)
	_rules.team_scores[mine] = _rules.goal() - 1
	balls[4]._catch(1, _who(1))
	_rules.on_thrown(ring.global_position + inwards * 6.0, -inwards * 36.0, 1)
	_who(1).weapons.lose_core()
	await _wait(20)
	_check("enough points win", _rules.over and _rules.winner_team == mine, _rules.team_scores)
	GameSettings._config = null
	_net.game_mode = 0
	_check("other modes have weapons and a shop with the grapple", not WeaponHolder.nobody_armed and HealthComponent.only_cause == &"" and AbilityHolder.ball_range == 0.0 and AbilityShop.is_for_sale(&"grapple", 0), "")
	_net.game_mode = Mode.BEDLAM
	await _stop()


func _drop_ball(id: int, balls: Array) -> void:
	_who(id).weapons.lose_core()
	for ball: Object in balls:
		if ball.holder == id:
			ball._let_loose(Vector3(0, 40, 0), Vector3.ZERO, 0.0, 0.0)


## What the brackets show is what a press does.
func _ball_grapple(balls: Array, field: Vector3) -> void:
	var me := _who(2)
	_drop_ball(2, balls)
	# Metres ahead, degrees to the side, and whether it should work.
	for one: Array in [[8.0, 0.0, true], [12.0, 7.0, true], [12.0, 14.0, false], [17.0, 0.0, false]]:
		_put(2, field)
		me.abilities.data = AbilityData.new()
		await _wait(2)
		var place: Vector3 = me.motor.eye_position() + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(one[1])) * one[0]
		balls[2]._let_loose(place, Vector3.ZERO, 0.0, 0.0)
		await _wait(2)
		_look(2, 0.0, 0.0)
		_net.match_._set_acting(2)  # Finds the ball this way.
		_net.match_._set_acting(0)
		_check("brackets at %d m and %d degrees: %s" % one, me.abilities.find_grapple_target(0.0, 0.0).has("core") == one[2], me.abilities.find_grapple_target(0.0, 0.0))
		_press(2, InputCommand.Action.GRAPPLE, 0.0, 0.0)
		for i: int in 50:
			await physics_frame
			_press(2, 0, 0.0, 0.0)
		_check("and the ball comes: %s" % one[2], (balls[2].holder == 2) == one[2], balls[2].holder)
		_drop_ball(2, balls)
	var wall := _box(field + Vector3(0, 1.5, -4), Vector3(6, 4, 0.5))
	current_scene.add_child(wall)
	_put(2, field)
	await _wait(3)
	me.abilities.core_at = me.motor.eye_position() + Vector3.FORWARD * 8.0
	_check("not through a wall", not me.abilities.is_ball_in_aim(Vector3.FORWARD), "")
	wall.free()
	await _wait(2)


## Only a bludger hurts, and only the other side.
func _bludger_hits(balls: Array, field: Vector3) -> void:
	var friend: int = [1, 3, 4].filter(func(id: int) -> bool: return _net.team_of(id) == _net.team_of(2))[0]
	var foes: Array = [1, 3, 4].filter(func(id: int) -> bool: return _net.team_of(id) != _net.team_of(2))
	var me := _who(2)
	var foe := _who(foes[0])
	_drop_ball(2, balls)
	_put(2, field)
	_check("nobody has a weapon", range(1, 5).all(func(id: int) -> bool: return _who(id).weapons.is_unarmed() and not _who(id).weapons.holds_gun()), "")
	var ammo: int = me.weapons.data.ammo
	_hold([2], InputCommand.Action.FIRE, 30)
	await _wait(32)
	_check("so nothing is fired", me.weapons.data.ammo == ammo and me.weapons.data.fire_cooldown_ticks == 0, me.weapons.data.ammo)
	foe.collision_layer = 2
	_put(foes[0], field + Vector3(0, 0, -8))
	foe.health.reset(5.0)
	_net.match_._set_acting(2)
	HealthComponent.cause = &"satchel"
	foe.health.apply_damage(3.0)
	HealthComponent.cause = &""
	_net.match_._set_acting(0)
	_check("a satchel only pushes", foe.health.current == foe.health.maximum, foe.health.current)
	var ball: Object = balls[2]
	# A slow one is caught, a fast one from your own side too.
	await _throw_at(ball, field, foes[0], 9.0)
	_check("a slow one doesn't hurt, it can be caught", foe.health.is_alive() and ball.holder == foes[0], [foe.health.current, ball.holder])
	_drop_ball(foes[0], balls)
	foe.collision_layer = 0
	_who(friend).collision_layer = 2
	_put(friend, field + Vector3(0, 0, -8))
	_who(friend).health.reset(5.0)
	await _throw_at(ball, field, friend, 40.0)
	_check("your own side catches it", _who(friend).health.current == _who(friend).health.maximum and ball.holder == friend, [_who(friend).health.current, ball.holder])
	_drop_ball(friend, balls)
	_who(friend).collision_layer = 0
	foe.collision_layer = 2
	foe.health.reset(5.0)
	var kills: int = _net.roster[2].kills
	var died := [0]
	var count := func() -> void: died[0] += 1
	foe.health.died.connect(count)
	await _throw_at(ball, field, foes[0], 40.0)
	foe.health.died.disconnect(count)
	_check("a fast one knocks the other side out", died[0] == 1 and ball.holder != foes[0] and foe.health.killed_with == &"bludger", [died[0], ball.holder, foe.health.killed_with])
	_check("and it is a kill for the thrower", _net.roster[2].kills == kills + 1, _net.roster[2])
	foe.collision_layer = 0
	_drop_ball(2, balls)


func _throw_at(ball: Object, field: Vector3, id: int, speed: float) -> void:
	_drop_ball(2, [ball])
	_who(2).collision_layer = 0
	_put(2, field)
	_put(id, field + Vector3(0, 0, -8))
	ball._catch(2, _who(2))
	_rules.on_thrown(field + Vector3(0, 1.2, -5.0 if speed < 20.0 else -1.0), Vector3(0, 1, -speed), 2)
	_who(2).weapons.lose_core()
	for i: int in 30:
		await physics_frame
		if ball.holder:
			break


func _look(id: int, yaw: float, pitch: float) -> void:
	_who(id).input.yaw = yaw
	_who(id).input.pitch = pitch


func _snitch() -> void:
	await _host(Mode.BEDLAM, 0, 3)
	var snitch: Object = _rules.bedlam.snitch
	_everyone_away()
	await _bedlam_up()
	var fastest := 0.0
	var far := 0.0
	var inside := 0
	for i: int in 900:
		var was: Vector3 = snitch.position
		await physics_frame
		fastest = maxf(fastest, was.distance_to(snitch.position) * 60.0)
		far = maxf(far, snitch.position.distance_to(snitch.points.core_start))
		inside += int(not snitch._sees(was, snitch.position))
	_check("the snitch is fast and goes all over the map", fastest > 24.0 and far > 15.0, "%.0f m/s, %.0f m" % [fastest, far])
	_check("never through a wall", inside == 0, inside)
	_check("it is smaller than a bludger", snitch.tuning.radius < _rules.bedlam.bludgers[0].tuning.radius * 0.5, snitch.tuning.radius)
	_check("no grapple takes it", not snitch.place_to_grapple().is_finite(), "")
	# It sees someone coming.
	snitch._dart_wait = 0
	_who(2).collision_layer = 2
	_who(2).motor.teleport(snitch.position + Vector3(0, -1, 0) + (Vector3.UP if snitch.position.y < snitch.points.core_start.y + 2.0 else Vector3.ZERO) + Vector3(4, 0, 0))
	snitch._fly({2: _who(2)} as Dictionary[int, Player])
	var saw: bool = snitch._sees(snitch._middle(_who(2)), snitch.position)
	_check("it darts away from people", snitch._dart_ticks > 0 or not saw, [snitch._dart_ticks, saw])
	_who(2).collision_layer = 0
	# The losing side catches it.
	var loser: int = _net.team_of(2)
	_rules.team_scores[3 - loser] = 9
	_who(2).collision_layer = 2
	snitch._dart_wait = 1000
	_put(2, snitch.position - Vector3.UP)
	for i: int in 30:
		if _rules.over:
			break
		_put(2, snitch.position - Vector3.UP)
		await physics_frame
	_check("one catch wins the match, whatever the score", _rules.over and _rules.winner_team == loser and snitch.holder == 2, [_rules.team_scores, _rules.winner])
	_rules._ticks_left = 2
	for i: int in 200:
		await physics_frame
		if not _rules.over and _net.match_.running:
			break
	_check("the next match has a new snitch", _rules.mode == Mode.BEDLAM and snitch.holder == 0 and snitch.stage == Stage.WAITING, snitch.stage)
	await _stop()


## Left alone it flies around by itself. In the other groups it stays down.
func _core_fly() -> void:
	await _host(Mode.CORE, 0, 3)
	var core: Object = _rules.core
	core.tuning.idle_time = 2.5
	for id: int in 4:
		_who(id + 1).collision_layer = 0  # Nobody catches it.
	var middle: Vector3 = _net.match_.points.core_start
	await _core_down()
	await _wait(120)
	_check("for two seconds it lies in the middle", core.position.distance_to(middle) < 0.4 and not core.is_flying(), core.position)
	await _wait(120)
	_check("then it flies off", core.is_flying() and core.position.distance_to(middle) > 5.0 and core.stage == Stage.LOOSE, core.position)
	_check("everyone can know where to", core.route.size() > 0 and core.next_route.size() > 0 and _rules.pack()[10] == [core.route, core.next_route], _rules.pack()[10])
	var ring: CoreHoop = core.hoops[1]
	core._flight.start(ring.global_position - Vector3(0, 0, 2), Vector3(0, 0, 19))
	core._flight.route = PackedVector3Array([ring.global_position + Vector3(0, 0, 8)])
	var passed := false
	for i: int in 30:
		var was: Vector3 = core.position
		await physics_frame
		passed = passed or ring.is_passed(was, core.position)
	_check("through a ring it is no goal", passed and core.stage == Stage.LOOSE and _rules.team_scores == [0, 0, 0], [core.stage, core.position])
	await _wait(60 * 35)
	_check("it does not go back to the middle while it flies", core.is_flying(), core.stage)
	_who(2).collision_layer = 2
	_put(2, core.position + core._ball.velocity * 0.05 - Vector3.UP)
	await _wait(4)
	_check("whoever touches it has it", core.stage == Stage.CARRIED and core.holder == 2 and not core.is_flying() and core.route.is_empty(), [core.stage, core.holder])
	_who(2).weapons.lose_core()
	core.on_thrown(middle + Vector3.UP * 3.0, Vector3(20, 0, 0), 2)
	_who(2).collision_layer = 0
	await _wait(20)
	_check("a throw goes where it is thrown", not core.is_flying() and core.position.x > middle.x + 4.0, core.position)
	await _wait(60 * 7)
	_check("and then it flies again", core.is_flying(), core.position)
	await _stop()


## How the core flies: where you look, fast, and not far.
func _core_ball() -> void:
	await _flat_world()
	var tuning: CoreTuning = load("res://tuning/core.tres")
	var space := _player.get_world_3d().direct_space_state
	var ball := CoreBall.new()
	ball.throw(Vector3(0, 1.6, 0), Vector3.FORWARD * tuning.throw_speed, tuning.straight_time)
	for i: int in 16:
		ball.tick(space, tuning)
	_check("10 m straight ahead in a quarter of a second", absf(ball.position.y - 1.6) < 0.05 and ball.position.z < -9.0, ball.position)
	var longest := 0.0
	var ring := 0.0
	for degrees: int in range(0, 80, 5):
		var way := Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(degrees))
		ball.throw(Vector3(0, 1.6, 0), way * tuning.throw_speed, tuning.straight_time)
		for i: int in 400:
			ball.tick(space, tuning)
			if ball.position.y > 11.0:
				ring = maxf(ring, -ball.position.z)
			if ball.position.y < tuning.radius + 0.1:
				break
		longest = maxf(longest, -ball.position.z)
	_check("no throw goes far", longest > 18.0 and longest < 30.0, "%.1f m" % longest)
	_check("a ring 11 m up is only in reach from close by", ring > 12.0 and ring < 25.0, "%.1f m" % ring)
	for i: int in 400:
		ball.tick(space, tuning)
	_check("it comes to rest on the floor", ball.velocity.length() < 0.01 and absf(ball.position.y - tuning.radius) < 0.05, ball.position)
	# Out of the hand, by a real press.
	_player.weapons.take_core()
	_step(NONE, InputCommand.Action.FIRE)
	_check("a click from before the catch is not a throw", _player.weapons.has_core(), _player.weapons.data.carry_ticks)
	_steps(20, NONE)
	var out := [Vector3.ZERO]
	_player.weapons.core_thrown.connect(func(_from: Vector3, velocity: Vector3) -> void: out[0] = velocity)
	_step(NONE, InputCommand.Action.FIRE, 0.3)
	_check("fire throws it where you look", out[0].normalized().dot(Basis(Vector3.UP, 0.3) * Vector3.FORWARD) > 0.999 and not _player.weapons.has_core(), out[0])
	var before: int = _player.weapons.data.ammo
	_steps(18, NONE)
	_step(NONE, InputCommand.Action.FIRE)
	_check("no shot until the weapon is back", _player.weapons.data.ammo == before, _player.weapons.data.carry_ticks)
	_steps(6, NONE)
	_step(NONE, InputCommand.Action.FIRE)
	_steps(2, NONE)
	_check("then it shoots again", _player.weapons.data.ammo == before - 1, _player.weapons.data.ammo)


func _of_team(team: int) -> Array:
	return _net.roster.keys().filter(func(id: int) -> bool: return _net.team_of(id) == team)


## Out of the way, each in a corner of their own.
func _scatter() -> void:
	var spots: Array[Vector3] = _net.match_.points.spawns
	for id: int in _net.match_.players:
		_put(id, spots[id])


func _zones() -> void:
	await _host(Mode.ZONES, 3, 3)
	var zones: Variant = _rules.extra
	var spots: Array = zones.places()
	_check("the map has three zones", spots.size() == 3 and Maps.plays(_net.map, &"zones"), spots)
	var red := _of_team(1)
	var blue := _of_team(2)
	for id: int in _net.match_.players:
		_put(id, Vector3(-14 + id * 1.2, 4, -3.5))
	await _wait(5)
	_put(red[0], spots[0])
	await _wait(120)
	_check("half taken after 2 seconds", zones.owners == [0, 0, 0] and zones.takers[0] == 1 and zones.steps[0] in [6, 7], zones.steps)
	_put(blue[0], spots[0] + Vector3(1, 0, 0))
	await _wait(60)
	_check("nobody takes it while both are inside", zones.contested[0] and zones.steps[0] in [6, 7] and zones.owners[0] == 0, zones.steps)
	_put(blue[0], Vector3(-14, 4, -3.5))
	await _wait(130)
	_check("then it is theirs", zones.owners == [1, 0, 0] and _net.roster[red[0]].score == 1 and _net.roster[red[0]].earned == 100, zones.owners)
	_put(red[1], spots[1])
	_put(red[0], spots[1])
	await _wait(125)
	_check("two are twice as fast", zones.owners == [1, 1, 0], zones.owners)
	var before: int = _rules.team_scores[1]
	await _wait(120)
	_check("two zones are two points a second", _rules.team_scores[1] - before == 4 and _rules.team_scores[2] == 0, _rules.team_scores)
	_put(blue[0], spots[0])
	await _wait(245)
	_check("the others can take it over", zones.owners[0] == 2, zones.owners)
	var copy: Variant = load("res://net/modes/zones_rules.gd").new()
	copy.follow(zones.pack())
	_check("the others are told", copy.owners == zones.owners and copy.steps == zones.steps and copy.contested == zones.contested, copy.owners)
	_rules.team_scores[1] = 199
	await _wait(62)
	_check("200 points win", _rules.over and _rules.winner_team == 1 and _rules.winner == "Red", _rules.winner)
	await _stop()


func _tags() -> void:
	await _host(Mode.TAGS, 0, 3)
	var tags: Variant = _rules.extra
	var red := _of_team(1)
	var blue := _of_team(2)
	_scatter()
	# Nobody comes back here.
	var spot: Vector3 = _net.match_.points.flag_1
	_put(blue[0], spot)
	await _wait(3)
	_hit(red[0], blue[0])
	await _wait(3)
	_check("a kill is no point, but there is a tag", tags.tags.size() == 1 and _rules.team_scores == [0, 0, 0] and tags.tags[0][1] == 2, tags.tags)
	_check("where they fell", tags.tags[0][2].distance_to(spot) < 0.3, tags.tags[0][2])
	_scatter()
	_put(red[1], spot)
	await _wait(3)
	_check("whoever picks it up scores", tags.tags.is_empty() and _rules.team_scores == [0, 1, 0] and _net.roster[red[1]].score == 1 and _net.roster[red[0]].score == 0, _rules.team_scores)
	_scatter()
	await _wait(3)
	_put(red[0], spot)
	await _wait(2)
	_hit(blue[0], red[0])
	await _wait(3)
	_scatter()
	_put(red[0], Vector3(0, 0, 0))
	_put(red[1], spot)
	await _wait(3)
	_check("a friend can save it", tags.tags.is_empty() and _rules.team_scores == [0, 1, 0], _rules.team_scores)
	_put(blue[0], Vector3(0, -40, 0))
	await _wait(3)
	_check("a fall leaves no tag", tags.tags.is_empty(), tags.tags)
	_scatter()
	await _wait(3)
	_put(blue[1], spot)
	await _wait(2)
	_hit(red[0], blue[1])
	await _wait(2)
	tags._ticks[tags.tags[0][0]] = 2
	await _wait(4)
	_check("and it is gone after a while", tags.tags.is_empty(), tags.tags)
	_rules.team_scores[2] = 29
	_scatter()
	await _wait(3)
	_put(red[0], spot)
	await _wait(2)
	_hit(blue[0], red[0])
	await _wait(3)
	_put(blue[1], spot)
	await _wait(3)
	_check("30 tags win", _rules.over and _rules.winner_team == 2, _rules.winner)
	await _stop()


func _crown() -> void:
	await _host(Mode.CROWN, 0, 2)
	var crown: Variant = _rules.extra
	_scatter()
	await _wait(5)
	_check("the crown waits in the middle", crown.wearer == 0 and crown.place == crown.home(), crown.place)
	_put(2, crown.home())
	await _wait(125)
	_check("whoever gets there wears it, for a point a second", crown.wearer == 2 and _net.roster[2].score == 2, _net.roster[2].score)
	var far: Vector3 = _net.match_.points.spawns[4]
	_put(2, far)
	await _wait(65)
	_check("anywhere", _net.roster[2].score == 3, _net.roster[2].score)
	_hit(3, 2)
	await _wait(3)
	_check("it drops where they fall", crown.wearer == 0 and crown.place.distance_to(far) < 0.3 and _net.roster[3].score == 0, crown.place)
	_scatter()
	_put(2, Vector3(0, 0, 0))
	_put(3, far)
	await _wait(3)
	_check("for anyone to take", crown.wearer == 3, crown.wearer)
	_put(3, Vector3(0, -40, 0))
	await _wait(3)
	_check("and goes back when it falls too deep", crown.wearer == 0 and crown.place == crown.home(), crown.place)
	_put(3, far)
	_put(2, crown.home())
	await _wait(3)
	_net._remove(2)
	await _wait(3)
	_check("nobody leaves with it", crown.wearer == 0 and crown.place.is_finite(), crown.wearer)
	_net.roster[3].score = 59
	_put(3, crown.place)
	await _wait(65)
	_check("60 seconds win", _rules.over and _rules.winner == "P3", _rules.winner)
	await _stop()


func _arsenal() -> void:
	await _host(Mode.ARSENAL, 0, 2)
	var me := _who(1)
	_check("everyone starts with the rifle", me.weapons.data.only_kit == WeaponHolder.Kit.GUN, me.weapons.data.only_kit)
	me.simulate_tick(_command(InputCommand.Action.TAKE_SWORD))
	me.simulate_tick(_command(0))
	_check("and cannot change it", me.weapons.data.kit == WeaponHolder.Kit.GUN, me.weapons.kit_name())
	var got: Array[int] = []
	for i: int in 8:
		_hit(1, 2)
		await _wait(3)
		me.simulate_tick(_command(0))
		got.append(me.weapons.data.kit)
	var K := WeaponHolder.Kit
	_check("the next one every two kills", got == [K.GUN, K.SHOTGUN, K.SHOTGUN, K.SNIPER, K.SNIPER, K.SWORD, K.SWORD, K.PEN], got)
	_check("with a full magazine", me.weapons.ammo_of(K.SNIPER) == me.weapons.sniper.tuning.magazine_size, me.weapons.ammo_of(K.SNIPER))
	_check("each has their own", _who(2).weapons.data.only_kit == K.GUN, _who(2).weapons.data.only_kit)
	me.respawn_at(Vector3(0, 0.1, 0))
	me.use_build(AvatarBuild.starting())
	me.simulate_tick(_command(0))
	_check("it stays after a death and a new build", me.weapons.data.kit == K.PEN, me.weapons.kit_name())
	_net.count_kill(1, 2, "satchel")
	_check("the last kill is for the pen", not _rules.over and _net.roster[1].score == 8, _net.roster[1].score)
	_net.count_kill(1, 2, "pen")
	_check("and wins", _rules.over and _rules.winner == _net.roster[1].name, _rules.winner)
	await _stop()


func _command(button: int) -> InputCommand:
	var command := InputCommand.new()
	command.buttons = button
	return command


func _outbreak() -> void:
	await _host(Mode.OUTBREAK, 0, 3)
	var outbreak: Variant = _rules.extra
	_check("everyone starts healthy", _of_team(1).size() == 4 and outbreak.seconds_to_first in [9, 10], _net.roster)
	_check("the clock is shorter", _rules.seconds_left in [189, 190], _rules.seconds_left)
	outbreak._ticks = 2
	await _wait(4)
	_check("then one is infected", _of_team(2).size() == 1 and outbreak.seconds_to_first == 0 and _rules.team_scores == [0, 3, 1], _rules.team_scores)
	var first: int = _of_team(2)[0]
	_who(first).simulate_tick(_command(InputCommand.Action.TAKE_GUN))
	_check("and has only the katana", _who(first).weapons.data.only_kit == WeaponHolder.Kit.SWORD and _who(first).weapons.data.kit == WeaponHolder.Kit.SWORD, _who(first).weapons.kit_name())
	_net._switch(first)
	_check("nobody can change sides", _net.team_of(first) == 2, _net.team_of(first))
	var healthy := _of_team(1)
	_hit(healthy[0], first)
	await _wait(3)
	_check("killing the infected cures nobody", _of_team(2) == [first] and _net.roster[healthy[0]].score == 1, _net.roster)
	_hit(first, healthy[0])
	await _wait(3)
	_check("whoever they kill joins them", _of_team(2).size() == 2 and _net.team_of(healthy[0]) == 2 and not _rules.over, _net.roster)
	_net.roster[9] = _net._new_entry("Late")
	await _wait(3)
	_check("and whoever comes late", _net.team_of(9) == 2, _net.roster[9])
	_net.roster.erase(9)
	_hit(first, healthy[1])
	await _wait(3)
	_hit(healthy[0], healthy[2])
	await _wait(3)
	_check("with everyone infected it is over", _rules.over and _rules.winner_team == 2 and _rules.winner == "Infected", _rules.winner)
	_net.start_match(Mode.OUTBREAK, 0)
	await _loaded()
	await _wait(5)
	for id: int in [2, 3]:
		_net.match_._add_player(id)
		_net.match_._place_at_spawn(id)
	_check("everyone is healthy again", _of_team(1).size() == 4, _net.roster)
	_rules.extra._ticks = 2
	await _wait(4)
	_rules._ticks_left = 2
	await _wait(4)
	_check("the survivors win when the time is up", _rules.over and _rules.winner_team == 1 and _rules.winner == "Survivors", _rules.winner)
	_net.start_match(Mode.TEAM_FIGHT, 0)
	await _loaded()
	await _wait(3)
	_check("the next match has even teams", _of_team(1).size() == 2, _net.roster)
	_check("and weapons to choose from", _who(1).weapons.data.only_kit == -1, _who(1).weapons.data.only_kit)
	await _stop()


func _entry(id: int, what: Array) -> Array:
	return what.map(func(one: String) -> int: return _net.roster[id][one])


func _assists() -> void:
	await _host(Mode.FREE_FOR_ALL, 0, 3)
	_hit(1, 4, 1.0)
	_hit(2, 4, 0.5)
	_hit(3, 4)
	await _wait(3)
	_check("a kill is 100 and an assist 50", _entry(3, ["kills", "points"]) == [1, 100] and _entry(1, ["assists", "points", "score"]) == [1, 50, 0], _net.roster)
	_check("half a tick is too little, and killers and victims get none", _entry(2, ["assists", "points"]) == [0, 0] and _net.roster[3].assists == 0
			and _entry(4, ["assists", "points", "deaths"]) == [0, 0, 1], _net.roster)
	_hit(3, 4)
	await _wait(3)
	_check("coming back clears it", _net.roster[1].assists == 1, _net.roster[1])
	_hit(2, 4, 0.5)
	await _wait(30)
	_hit(2, 4, 0.5)
	_hit(1, 4, 2.0)
	_put(4, Vector3(0, -40, 0))
	await _wait(3)
	_check("a fall gives assists too, and small hits add up", _entry(1, ["assists", "kills"]) == [2, 0] and _entry(2, ["assists", "points"]) == [1, 50], _net.roster)
	_hit(1, 4, 1.5)
	await _wait(610)
	_hit(3, 4)
	await _wait(3)
	_check("harm older than 10 seconds is forgotten", _net.roster[1].assists == 2 and _net.roster[3].kills == 3, _net.roster[1])
	_hit(1, 4, 1.5)
	_hit(4, 4)
	await _wait(3)
	_check("no points for killing yourself, but an assist for the other", _entry(4, ["kills", "points"]) == [0, 0] and _net.roster[1].assists == 3, _net.roster[4])
	_net.roster[3].score = 24
	_hit(1, 4, 1.0)
	_hit(3, 4)
	await _wait(3)
	_check("the kill that wins gives an assist as well", _rules.over and _net.roster[1].assists == 4, _net.roster[1])
	await _stop()

	await _host(Mode.TEAM_FIGHT, 3, 3)
	for id: int in [1, 2, 3, 4]:
		_net.roster[id].team = 1 if id < 3 else 2
	await _wait(2)
	_hit(3, 1, 2.0)
	_hit(1, 3, 2.0)
	_hit(2, 3)
	_net.roster[3].team = 1
	await _wait(3)
	_hit(4, 1)
	await _wait(3)
	_check("an assist in a team fight", _entry(1, ["assists", "points"]) == [1, 50] and _entry(2, ["kills", "score"]) == [1, 1], _net.roster)
	_check("none against your own team", _net.roster[3].assists == 0 and _net.roster[4].kills == 1, _net.roster[3])
	_net.count_kill(1, 2)
	_check("and no points for killing a friend", _net.roster[1].points == 50, _net.roster[1])
	await _stop()


## Points in the modes with something to stand on or carry.
func _tally() -> void:
	await _host(Mode.HILL, 0, 2)
	var far := Vector3(21, 0, 27)
	for id: int in [1, 3]:
		_put(id, far + Vector3(-id * 1.2, 0, 0))
	_put(2, _rules.hill_place() + Vector3(1, 0, 2))
	await _wait(125)
	_check("10 for each second on the hill", _entry(2, ["score", "points"]) == [2, 20], _net.roster[2])
	_hit(1, 2)
	await _wait(3)
	_check("a kill there is points, but no score", _entry(1, ["score", "points"]) == [0, 100], _net.roster[1])
	await _stop()

	await _host(Mode.FLAGS, 1, 1)
	var points: MatchPoints = _net.match_.points
	var mine: int = _net.team_of(1)
	var home := points.flag(mine)
	var goal := points.flag(3 - mine)
	_put(2, home)
	await _wait(3)
	_put(2, Vector3(20, 0, 1))
	await _wait(2)
	_hit(1, 2)
	await _wait(3)
	_put(1, _rules.flags[mine][2])
	await _wait(3)
	_check("bringing your flag back is 100", _entry(1, ["returns", "points", "score"]) == [1, 200, 0], _net.roster[1])
	_put(1, goal)
	await _wait(3)
	_put(1, home)
	await _wait(3)
	_check("a capture is 300", _entry(1, ["captures", "points", "score"]) == [1, 500, 1], _net.roster[1])
	# Out for a moment, and back with everything.
	_net._keys[2] = "key"
	_net.roster[2].merge({"assists": 3, "points": 250, "returns": 2}, true)
	_net._on_peer_left(2)
	_check("whoever drops out is remembered", _net._gone["key"].points == 250 and _net._gone["key"].returns == 2, _net._gone)
	_net.start_match(Mode.FREE_FOR_ALL, 0)
	_check("a new match starts at nothing", _counted().all(func(what: String) -> bool: return _net.roster[1][what] == 0), _net.roster[1])
	await _loaded()
	await _wait(5)
	_net.next_mode = 0
	_net.next_map = 0
	await _stop()


## Its type needs "Net", see above.
func _counted() -> Array:
	return _rules.get_script().get_script_constant_map()["COUNTED"]


func _goal_tally() -> void:
	var field := await _pass_field()  # 1 and 2 against 3.
	var core: Object = _rules.core
	var ring: CoreHoop = core.hoops[2]
	var inwards: Vector3 = MovementMotor.flatten(-ring.global_position).normalized()
	var give := func(id: int) -> void: core._catch(id, _who(id))
	var throw := func(id: int, at: Vector3, velocity: Vector3) -> void:
		core.on_thrown(at, velocity, id)
		_who(id).weapons.lose_core()
	for id: int in [1, 2, 3]:
		_put(id, field + Vector3(id * 3.0, 0, 0))
	await _wait(2)
	core._let_loose(field + Vector3.UP * 5.0, Vector3.ZERO, 0.0, 0.0)
	give.call(2)
	throw.call(2, field + Vector3.UP * 5.0, Vector3.ZERO)
	give.call(1)
	throw.call(1, ring.global_position + inwards * 6.0, -inwards * 36.0)
	await _wait(15)
	_check("thrown in is 200, the pass before it 100", core.stage == Stage.SCORED and _entry(1, ["goals", "points", "score"]) == [1, 200, 1]
			and _entry(2, ["goal_assists", "points", "score"]) == [1, 100, 0], _net.roster)
	await _wait(155)
	await _core_down()

	# Carried in, after a pass that the other team caught in between.
	give.call(2)
	throw.call(2, field + Vector3.UP * 5.0, Vector3.FORWARD * 10.0)
	give.call(3)
	_check("catching their throw is 50", _entry(3, ["steals", "points"]) == [1, 50], _net.roster[3])
	throw.call(3, field + Vector3.UP * 5.0, Vector3.ZERO)
	give.call(1)
	_check("picking up a core that lies there is no steal", _net.roster[1].steals == 0, _net.roster[1])
	var me := _who(1)
	me.motor.teleport(ring.global_position + inwards * 1.5 + Vector3.DOWN * 0.9)
	core._carrier_was = core._middle(me)
	me.motor.data.velocity = -inwards * 20.0
	me.motor.data.grounded = false
	await _wait(12)
	_check("carried in is 300, and an old pass is worth nothing", _entry(1, ["goals", "points", "score"]) == [2, 500, 3]
			and _entry(2, ["goal_assists", "points"]) == [1, 100], _net.roster)
	await _wait(155)
	await _core_down()

	# A dropped core is no pass, and an own goal is nothing.
	give.call(2)
	core.on_gone(2, field)
	_who(2).weapons.lose_core()
	give.call(1)
	_check("a dropped core is not a pass", core._passed_by == 0, core._passed_by)
	throw.call(1, field + Vector3.UP * 5.0, Vector3.ZERO)
	give.call(2)
	_check("a thrown one is", core._passed_by == 1, core._passed_by)
	var own: CoreHoop = core.hoops[1]
	inwards = MovementMotor.flatten(-own.global_position).normalized()
	throw.call(2, own.global_position + inwards * 6.0, -inwards * 36.0)
	await _wait(15)
	_check("an own goal is nothing for anyone", core.stage == Stage.SCORED and _entry(2, ["goals", "points"]) == [0, 100] and _entry(1, ["goal_assists", "points"]) == [0, 500], _net.roster)
	await _stop()


func _press_scores(down: bool) -> void:
	var event := AvatarKeys._event(KEY_TAB)
	event.set(&"pressed", down)
	root.push_input(event)
	await process_frame


## The scoreboard: only while the key is held, and only over the game.
func _board() -> void:
	for mode: int in Mode.size():
		await _host(mode, 0, 5)
		var layer: Node = _net.match_.local.get_node(^"../HudLayer")
		var board: Variant = layer.get_node(^"Scoreboard")
		var title := "mode %d" % mode
		layer.get_node(^"MultiplayerMenu").hide_panel()
		var mouse := Input.mouse_mode
		_check("%s: hidden, and costs nothing" % title, not board.visible and not board.is_processing(), "")
		await _press_scores(true)
		_check("%s: up while the key is held" % title, board.visible and not layer.get_node(^"MatchHud").visible and Input.mouse_mode == mouse
				and not _who(1).input.is_still, board.visible)
		var draws := [0]
		board.draw.connect(func() -> void: draws[0] += 1)
		_rules._ticks_left = 30000
		await _wait(20)
		_check("%s: drawn only when something changed" % title, draws[0] < 5, draws[0])
		var titles: Array = board.columns()
		_check("%s: every column can be read" % title, titles.size() >= 4 and titles.all(func(one: Array) -> bool: return _net.roster[1].has(one[1])), titles)
		_net.roster[5].score = 3
		_net.roster[3].score = 3
		_net.roster[3].points = 400
		_net.roster[6].points = 900
		var groups: Array = board.groups()
		var teams: bool = _net.team_of(1) > 0
		var all: Array = []
		var sorted := true
		for group: Array in groups:
			all.append_array(group[1])
			for i: int in range(1, (group[1] as Array).size()):
				var above: Dictionary = _net.roster[group[1][i - 1]]
				var below: Dictionary = _net.roster[group[1][i]]
				sorted = sorted and (above.score > below.score or (above.score == below.score and above.points >= below.points))
			_check("%s: a list of team %d" % [title, group[0]], group[1].all(func(id: int) -> bool: return _net.team_of(id) == group[0]), group)
		all.sort()
		_check("%s: everyone once, best first" % title, all == [1, 2, 3, 4, 5, 6] and groups.size() == (2 if teams else 1) and sorted, groups)
		if not teams:
			_check("%s: score first, then points" % title, groups[0][1].slice(0, 3) == [3, 5, 6], groups)
		await _press_scores(false)
		_check("%s: gone when let go" % title, not board.visible and not board.is_processing() and layer.get_node(^"MatchHud").visible, "")
		if mode == 0:
			await _over_screens(layer, board)
			_net.roster[3].score = 4
			_rules._end()
			await _press_scores(true)
			_check("the result is on it", board.state() == ["P3 wins", "Next match in 10"], board.state())
			await _press_scores(false)
		await _stop()
	_net.next_mode = 0
	_net.next_map = 0


func _over_screens(layer: Node, board: Node) -> void:
	for screen: String in ["MultiplayerMenu", "BuyScreen", "LoadoutScreen"]:
		var one: Variant = layer.get_node(screen)
		await _press_scores(true)
		one.open()
		await _wait(2)
		_check("%s puts it away" % screen, not board.visible, "")
		await _press_scores(false)
		await _press_scores(true)
		_check("not over %s" % screen, not board.visible, "")
		await _press_scores(false)
		if screen == "MultiplayerMenu":
			one.hide_panel()
		else:
			one.hide()
	await _press_scores(true)
	board.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("another window puts it away", not board.visible, "")


## Its key ends the final kill camera and shows the scores at once.
func _camera_board() -> void:
	await _host(Mode.FREE_FOR_ALL, 0, 2)
	var layer: Node = _net.match_.local.get_node(^"../HudLayer")
	layer.get_node(^"MultiplayerMenu").hide_panel()
	_net.roster[1].score = 24
	_shoot(1, 3)
	await _wait(5)
	var playing: bool = _camera().is_playing()
	await _press_scores(true)
	_check("Tab goes from the final kill to the scores", playing and not _camera().is_playing() and layer.visible and layer.get_node(^"Scoreboard").visible, playing)
	await _press_scores(false)
	await _stop()


## Without a game with others it shows the practice.
func _alone() -> void:
	_net.started = true
	change_scene_to_file(Maps.path_of(0))
	for i: int in 300:
		await _wait(1)
		if i > 4 and current_scene and current_scene.has_node(^"TestRig"):
			break
	var rig := current_scene.get_node(^"TestRig")
	var board: Variant = rig.get_node(^"HudLayer/Scoreboard")
	var target: Node = get_nodes_in_group(&"dummies")[0]
	target.get_node(^"Health").apply_damage(100.0)
	(rig.get_node(^"Player") as Player).health.apply_damage(100.0)
	await _wait(3)
	await _press_scores(true)
	await _wait(2)
	_check("targets and deaths", board.visible and board._practice == {"kills": 1, "deaths": 1} and board.columns().size() == 2, board._practice)
	await _press_scores(false)
	_check("and away again", not board.visible, "")


## The clock, the result and the next match.
func _next() -> void:
	await _host(Mode.FREE_FOR_ALL, 0, 0)
	await _wait(70)
	_check("the clock waits for a second player", _rules.seconds_left == 600, _rules.seconds_left)
	_net.roster[2] = _net._new_entry("P2")
	_net.match_._add_player(2)
	await _wait(70)
	_check("then it runs", _rules.seconds_left in [598, 599], _rules.seconds_left)
	_rules._ticks_left = 2
	await _wait(5)
	_check("no points at the end is a draw", _rules.over and _rules.winner == "", _rules.winner)
	_net.roster[1].kills = 5
	_rules._ticks_left = 2
	await _wait(3)
	_net._remove(2)
	await _loaded()
	await _wait(5)
	_check("the next match is on the next map for the mode", _net.map == 2 and current_scene.scene_file_path == Maps.path_of(2) and _net.match_.running and not _rules.over, current_scene.scene_file_path)
	_check("with fresh scores", _net.roster[1].kills == 0 and _rules.seconds_left == 600 and not HealthComponent.peace, _net.roster)
	_net.next_mode = Mode.FLAGS
	_net.next_map = 4
	_rules._end()
	_rules._ticks_left = 2
	await _wait(3)
	await _loaded()
	await _wait(5)
	_check("unless the host chose something", _net.map == 4 and _net.game_mode == Mode.FLAGS and _rules.mode == Mode.FLAGS, _net.map)
	_net.next_mode = 0
	_net.next_map = 0
	await _stop()
	_check("back to the start map", current_scene.scene_file_path == Maps.path_of(0), current_scene.scene_file_path)


## Every mode has maps, and only those can be played or picked in the menu.
func _choice() -> void:
	var modes: Array = _rules_script().MODES
	for mode: Dictionary in modes:
		_check("%s has maps" % mode.name, not Maps.for_mode(mode.key).is_empty(), Maps.for_mode(mode.key))
	var keys: Array = modes.map(func(mode: Dictionary) -> StringName: return mode.key)
	for map: Dictionary in Maps.ALL:
		_check("%s is for modes that exist" % map.name, not map.plays.is_empty() and map.plays.all(func(key: StringName) -> bool: return key in keys), map.plays)
	await _host(Mode.CORE, 0, 0)
	_check("a map that does not fit is not played", Maps.plays(_net.map, &"core"), _net.map)
	var menu: Variant = current_scene.get_node(^"TestRig/HudLayer/MultiplayerMenu")
	menu.open()
	menu.show_page(&"match")
	var picker: Variant = menu._pickers.filter(func(one: Control) -> bool: return one.is_visible_in_tree())[0]
	for i: int in modes.size():
		picker._modes[i].pressed.emit()
		var shown: Array = picker._cards.filter(func(card: Control) -> bool: return card.visible).map(func(card: Variant) -> int: return card.map)
		_check("%s: the menu offers its maps, and one is picked" % modes[i].name, shown == Maps.for_mode(keys[i]) and _net.next_map in shown, shown)
	picker._modes[0].pressed.emit()
	picker._cards[3].pressed.emit()
	_check("a click picks a map", _net.next_map == 3 and _net.next_mode == 0, _net.next_map)
	_net.next_map = 0
	await _stop()


## What the host can change about a match.
func _options() -> void:
	var options: Variant = load("res://net/match_options.gd")
	var modes: Array = _rules_script().MODES.map(func(mode: Dictionary) -> StringName: return mode.key)
	var wrong: Array = []
	for line: Dictionary in options.LIST:
		for key: StringName in line.get("modes", []) + line.get("not", []):
			if key not in modes + [options.ALONE]:
				wrong.append([line.key, key])
		for part: Array in line.sets:
			if options.FILES[part[0]].get(part[1]) == null:
				wrong.append([line.key, part])
		var usual: float = options.usual(line)
		if usual < line.low or usual > line.high or not is_equal_approx(snappedf(usual - line.low, line.step), usual - line.low):
			wrong.append([line.key, usual])
	_check("every line fits its tuning, and its slider can show what is usual", wrong.is_empty(), wrong)
	for key: StringName in modes:
		var lines: Array = options.for_mode(key)
		var keys: Array = lines.map(func(line: Dictionary) -> StringName: return line.key)
		_check("%s has its own settings, each once" % key, (key == &"gungame" or lines.any(func(line: Dictionary) -> bool: return line.has("modes")))
				and keys.all(func(one: StringName) -> bool: return keys.count(one) == 1), keys.size())
	_check("nonsense is left out", options.clean(&"core", {&"core_fly": "fast", &"core_points": NAN, &"bludgers": 3, &"x": 1, &"health": 1e9}) == {&"health": 15.0}, "")
	var core: Resource = load("res://tuning/core.tres")
	var was: Array = [core.fly_slowest, core.fly_fastest, core.fly_turn]
	var bludger_was: float = _net.match_.rules.bedlam.tuning.bludger_fastest
	_net.next_options = {&"core": {&"core_fly": 200.0, &"core_points": 3.0, &"health": 8.0, &"run_speed": 150.0, &"recharge": 50.0, &"gravity": 50.0},
			&"bedlam": {&"bludgers": 2.0, &"bludger_fly": 50.0, &"snitch_reach": 1.5, &"bludger_reach": 3.0, &"bludger_grapple": 25.0, &"wall_bounce": 0.9}} as Dictionary[StringName, Dictionary]
	await _host(Mode.CORE, 0, 1)
	_check("the snitch flies twice as fast", [core.fly_slowest, core.fly_fastest, core.fly_turn] == [was[0] * 2.0, was[1] * 2.0, was[2] * 4.0], core.fly_fastest)
	_check("the score to win is another one", _rules.goal() == 3, _rules.goal())
	_check("everyone has that much health", _who(1).health.current == 8.0 and _who(2).health.maximum == 8.0, _who(2).health.maximum)
	_take_avatar(1)
	await _wait(3)
	_check("runs faster and falls slower", is_equal_approx(_who(1).motor.tuning.run_speed, 12.0) and is_equal_approx(_who(1).motor.tuning.gravity, 11.0), _who(1).motor.tuning.run_speed)
	_check("recharges in half the time", is_equal_approx(_who(1).abilities.sword_tuning.dash_cooldown, 1.125) and is_equal_approx(_who(1).abilities.grapple_cooldown(), 2.5), _who(1).abilities.grapple_cooldown())
	var menu: Variant = current_scene.get_node(^"TestRig/HudLayer/MultiplayerMenu")
	menu.open()
	menu.show_page(&"match")
	var picker: Variant = menu._pickers.filter(func(one: Control) -> bool: return one.is_visible_in_tree())[0]
	picker._tabs[1].pressed.emit()
	_check("the tab says how many are changed", picker._options.is_visible_in_tree() and not picker._scroll.visible and "6" in picker._tabs[1].text, picker._tabs[1].text)
	picker._options.rows[&"core_fly"].slider.value = 50.0
	_check("a slider is for the next match", _net.next_options[&"core"][&"core_fly"] == 50.0 and core.fly_fastest == was[1] * 2.0, core.fly_fastest)
	picker._modes[Mode.BEDLAM].pressed.emit()
	_check("each mode has its own", picker._options.rows.has(&"bludger_fly") and not picker._options.rows.has(&"core_fly")
			and picker._options.rows[&"bludger_fly"].slider.value == 50.0, picker._options.rows.keys())
	_net.start_match(Mode.BEDLAM, _net.next_map)
	await _wait(2)
	await _loaded()
	_check("the next match has its own numbers", _rules.bedlam.bludgers.size() == 2 and _rules.bedlam.balls.size() == 3
			and _rules.bedlam.bludgers[0]._flight.fastest == _rules.bedlam.tuning.bludger_fastest and is_equal_approx(_rules.bedlam.tuning.bludger_fastest, bludger_was * 0.5)
			and _rules.bedlam.snitch.tuning.reach == 1.5, _rules.bedlam.tuning.bludger_fastest)
	_check("also those that are copied", _rules.bedlam.bludgers[1].tuning.reach == 3.0 and _rules.bedlam.bludgers[1].tuning.wall_bounciness == 0.9 and AbilityHolder.ball_range == 25.0, AbilityHolder.ball_range)
	_check("and nothing is left of the last one", [core.fly_slowest, core.fly_fastest, core.fly_turn] == was and _who(1).health.maximum == 5.0, core.fly_fastest)
	menu = current_scene.get_node(^"TestRig/HudLayer/MultiplayerMenu")
	menu.open()
	menu.show_page(&"match")
	picker = menu._pickers.filter(func(one: Control) -> bool: return one.is_visible_in_tree())[0]
	picker._options._reset.pressed.emit()
	_check("reset", not _net.next_options.has(&"bedlam") and _net.next_options.has(&"core"), _net.next_options.keys())
	_net.next_options.clear()
	await _stop()
	_check("all as it was after leaving", _rules.bedlam.tuning.bludger_fastest == bludger_was and AbilityHolder.ball_range == 0.0 and _net.options.is_empty(), _rules.bedlam.tuning.bludger_fastest)


func _take_avatar(id: int) -> void:
	var player := _who(id)
	player.weapons.data.loadout = Classes.AVATAR
	player.follow_loadout()


## The balls still find their way at the slowest and the fastest speed.
func _options_fly() -> void:
	for share: float in [25.0, 300.0]:
		_net.next_options = {&"bedlam": {&"bludger_fly": share, &"snitch_fly": minf(share, 200.0), &"bludgers": 8.0}} as Dictionary[StringName, Dictionary]
		await _host(Mode.BEDLAM, 0, 0)
		_everyone_away()
		var balls: Array = _rules.bedlam.balls
		for i: int in 900:
			await physics_frame
			if balls.all(func(ball: Object) -> bool: return ball._flight.flying):
				break
		var gone := {}
		var lost := 0
		for i: int in 900:
			await physics_frame
			for ball: Object in balls:
				gone[ball] = gone.get(ball, 0.0) + ball.position.distance_to(ball.previous_position)
				if ball._flight.is_lost or ball.stage != Stage.LOOSE:
					lost += 1
		var speeds: Array = balls.map(func(ball: Object) -> float: return snappedf(gone[ball] / 15.0, 0.1))
		var wanted: float = (_rules.bedlam.tuning.bludger_slowest + _rules.bedlam.tuning.bludger_fastest) * 0.5
		_check("at %d%% they fly all the time" % share, lost == 0 and speeds.slice(0, 8).all(func(speed: float) -> bool: return speed > wanted * 0.6 and speed < wanted * 1.4), [speeds, lost])
		await _stop()
	_net.next_options.clear()


func _rules_script() -> Variant:
	return load("res://net/match_rules.gd")


## The weather is chosen with the map, and goes where the map goes.
func _weather() -> void:
	var nonsense := [-5, -1, 7, 1 << 40]
	_check("no weather on a map without", nonsense.all(func(one: int) -> bool: return Maps.fitting_weather(0, one) == 0)
			and Maps.fitting_weather(0, 1) == 0 and Maps.weather_after(0, 0) == 0 and Maps.title_of(0, 1) == Maps.ALL[0].name, Maps.title_of(0, 1))
	var wet: Array = range(Maps.ALL.size()).filter(func(i: int) -> bool: return not Maps.weathers_of(i).is_empty())
	_check("there is a map with a choice", not wet.is_empty(), wet)
	if wet.is_empty():
		return
	var map: int = wet[0]
	_check("its weathers go round", Maps.weather_after(map, 0) == 1 and Maps.weather_after(map, 1) == 0 and Maps.weather_after(map, 0, -1) == 1
			and nonsense.all(func(one: int) -> bool: return Maps.fitting_weather(map, one) == 0) and Maps.fitting_weather(map, 1) == 1, Maps.weathers_of(map))
	# Alone, chosen in the menu.
	_net.next_map = map
	_net.next_weather = 1
	_net.play_alone()
	await _wait(10)
	var air: Node = current_scene.get_node(^"TestRig/Atmosphere")
	_check("alone it is the one you picked", _net.weather == 1 and current_scene.scene_file_path == Maps.path_of(map)
			and air.mood.resource_path.ends_with("_rain.tres") and air.mood.wetness > 0.5, air.mood.resource_path)
	_net.next_weather = 0
	_net.play_alone()
	await _wait(10)
	air = current_scene.get_node(^"TestRig/Atmosphere")
	_check("another weather opens it again", _net.weather == 0 and not air.mood.resource_path.ends_with("_rain.tres") and air.mood.rain == 0.0, air.mood.resource_path)
	# With others.
	_net.next_weather = 1
	await _host(Mode.CORE, map, 1)
	_check("the host's match has it", _net.weather == 1 and (_net.finder.describe.call().what as String).ends_with(Maps.title_of(map, 1)), _net.finder.describe.call())
	var menu: Node = _net.match_.local.get_node(^"../HudLayer/MultiplayerMenu")
	menu._show_choice()
	for picker: Variant in menu._pickers:
		_check("the menu offers it", picker._weathers.visible and picker._weathers.get_child(1).text == Maps.weathers_of(map)[1], picker._weathers.get_child_count())
	menu._pickers[0]._weathers.get_child(0).pressed.emit()
	_check("and changes it for the next match", _net.next_weather == 0 and _net.weather == 1, _net.next_weather)
	_net.start_match(_net.next_mode, _net.next_map, 1)
	await _wait(3)
	await _loaded()
	_check("the same match once more keeps it", _net.weather == 1 and _net.next_weather == 1, _net.weather)
	_net.start_match(Mode.CORE, map, 99)
	await _wait(3)
	await _loaded()
	_check("nonsense is the first one", _net.weather == 0 and _net.next_weather == 0, _net.weather)
	_net.next_weather = 1
	_net._play_next()
	await _wait(3)
	await _loaded()
	_check("only another weather is a choice too", _net.map == map and _net.weather == 1, [_net.map, _net.weather])
	_net._play_next()
	await _wait(3)
	await _loaded()
	_check("the map after it starts with what it has", _net.map != map and _net.weather == Maps.fitting_weather(_net.map, 1), [_net.map, _net.weather])
	menu = _net.match_.local.get_node(^"../HudLayer/MultiplayerMenu")
	_check("and the menu hides the line there", Maps.weathers_of(_net.map).is_empty() != menu._pickers[0]._weathers.visible, _net.map)
	_net._new_match(Mode.CORE, map, 3, false, {}, -8)
	_check("what arrives is held to the map", _net.weather == 0, _net.weather)
	await _wait(3)
	_net.next_mode = 0
	_net.next_map = 0
	_net.next_weather = 0
	await _stop()
	_check("dry after leaving", _net.weather == 0, _net.weather)


# --- Gun Game ---

const LAST: int = 9
## A floor high above the map, with nothing in the way.
const STAGE: Vector3 = Vector3(0, 80, 0)


func _gun_host(others: int) -> void:
	await _host(Mode.GUN_GAME, 0, others)
	current_scene.add_child(_box(STAGE + Vector3.DOWN, Vector3(60, 1, 60)))
	for id: int in _net.match_.players:
		_put(id, STAGE + Vector3(id * 3.0 - 20.0, 0, 25))
	await _wait(3)


func _kit(step: int) -> int:
	return _rules.tuning.gun_game[step]


## Puts someone on a step, with its weapon up and everyone well.
func _on_step(id: int, step: int, take: int = 0) -> void:
	_net.roster[id].score = step
	await _wait(2)
	for i: int in 25:
		_act(id, 0)
	if take:
		_act(id, take)
		for i: int in 25:
			_act(id, 0)
	await _wait(1)
	for other: int in _net.match_.players:
		_who(other).health.reset(5.0)


func _shows_no_katana(id: int) -> bool:
	return not (_who(id).get_node(^"PlayerView/Camera3D/WeaponView/Sword") as Node3D).visible


## One command as the host runs it for a client.
func _act(id: int, buttons: int, yaw: float = 0.0, pitch: float = 0.0, move: Vector2 = NONE) -> void:
	_net.match_._set_acting(id)
	_drive(_who(id), move, buttons, yaw, pitch)
	_net.match_._set_acting(0)


## Real attacks until somebody dies. Returns how many ticks that took.
func _attack(id: int, buttons: int, most: int = 400) -> int:
	var deaths: int = _all_deaths()
	for i: int in most:
		# Most guns want a new click for each shot, the railgun wants to be held.
		var click: bool = i % 8 < 6 or _who(id).weapons.data.kit == WeaponHolder.Kit.RAILGUN
		_act(id, buttons if click else 0, 0.0, -0.05)
		await _wait(1)
		if _all_deaths() > deaths:
			await _wait(1)
			return i
	return -1


func _all_deaths() -> int:
	var sum := 0
	for entry: Dictionary in _net.roster.values():
		sum += entry.deaths
	return sum


## Kills the way something does that names itself, whatever is in hand.
func _hit_with(attacker: int, victim: int, cause: StringName) -> void:
	HealthComponent.cause = cause
	_hit(attacker, victim)
	HealthComponent.cause = &""
	await _wait(3)


func _gun_climb() -> void:
	await _gun_host(2)
	var news: Array[String] = []
	var hear := func(text: String) -> void: news.append(text)
	_net.news.connect(hear)
	_check("ten different weapons, the katana last, and no bola", _rules.goal() == 10 and _kit(LAST) == WeaponHolder.Kit.SWORD
			and not _rules.tuning.gun_game.has(WeaponHolder.Kit.BOLA)
			and range(10).all(func(i: int) -> bool: return _rules.tuning.gun_game.count(_kit(i)) == 1), _rules.tuning.gun_game)
	for step: int in 10:
		await _wait(2)
		var me := _who(2)
		var right: Array = [_kit(step), WeaponHolder.Kit.PEN]
		var gun := me.weapons
		_check("step %d: its weapon at once, with the pen and nothing else" % (step + 1), gun.allowed_kits() == right and gun.data.kit == _kit(step)
				and _net.roster[2].score == step and (not gun.holds_gun() or gun.data.ammo == gun.gun().tuning.magazine_size), [gun.allowed_kits(), gun.data.kit, gun.data.ammo])
		if step > 0:
			_check("and only after the swap", gun.data.swap_ticks >= 16, gun.data.swap_ticks)
		_check("no katana to be seen before the last", step == LAST or _shows_no_katana(2), step)
		for i: int in 25:
			_act(2, 0)
		_check("nor after the swap", _shows_no_katana(2) == (step < LAST), step)
		_put(2, STAGE)
		_put(3, STAGE + Vector3(0, 0, -1.6 if step == LAST else -4.0))
		_who(3).health.reset(5.0)
		await _wait(2)
		var took := await _attack(2, InputCommand.Action.FIRE)
		_check("and it kills", took >= 0 and _net.roster[2].kills == step + 1 and _net.roster[2].score == step + 1, [took, _net.roster[2]])
	_check("a slash at the end wins", _rules.over and _rules.winner == "P2", _rules.winner)
	_check("50 points for each step on top of the kills", _net.roster[2].points == 10 * 100 + 10 * 50, _net.roster[2].points)
	_check("everyone hears who is on the katana", news.has("P2 is on the katana"), news)
	_net.news.disconnect(hear)
	await _stop()

	# The clock ends it too.
	await _gun_host(2)
	_net.roster[3].score = 4
	_net.roster[2].score = 2
	_rules._ticks_left = 2
	await _wait(4)
	_check("most steps win when the time is up", _rules.over and _rules.winner == "P3", _rules.winner)
	await _stop()


func _gun_blade() -> void:
	await _gun_host(2)
	var me := _who(2)
	await _on_step(2, LAST)
	var step := func() -> int: return _net.roster[2].score
	for cause: StringName in [&"satchel", &"pound", &"grimoire", &"shuriken", &"golden", &"sword", &"dagger", &""]:
		await _hit_with(2, 3, cause)
	_check("nothing but a cut wins, whatever it says it was", not _rules.over and step.call() == LAST and _net.roster[2].kills == 8, _net.roster[2])

	_put(2, STAGE)
	_put(3, STAGE + Vector3(1.0, 0, 0))
	_who(3).health.reset(0.5)
	await _wait(2)
	_net.match_._set_acting(2)
	PoundState._blast(me.motor, 1.0)
	_net.match_._set_acting(0)
	await _wait(3)
	_check("a ground pound does not win", not _rules.over and step.call() == LAST and _net.roster[2].kills == 9, _net.roster[2])

	_who(3).health.reset(1.0)
	_who(3).health.ignite(me.health, 1.0, 0.5)
	await _wait(40)
	_check("nor a fire from before", not _rules.over and step.call() == LAST and _net.roster[2].kills == 10, _net.roster[2])

	# Shots into a raised katana.
	for returns: bool in [false, true]:
		for step_of_3: int in [1, 5]:  # A bullet and a shuriken.
			await _on_step(3, step_of_3)
			_put(2, STAGE)
			_put(3, STAGE + Vector3(0, 0, 5))
			me.weapons.returns_blocked = returns
			_who(3).health.reset(0.5)
			var kills: int = _net.roster[2].kills
			var blocked := [0]
			var count := func() -> void: blocked[0] += 1
			me.weapons.bullet_blocked.connect(count)
			for i: int in 90:
				me.stamina.reset()
				_act(2, InputCommand.Action.BLOCK, PI)
				_act(3, InputCommand.Action.FIRE if i % 60 > 10 else 0, 0.0)
				await _wait(1)
				if _net.roster[2].kills > kills:
					break
			me.weapons.bullet_blocked.disconnect(count)
			_check("weapon %d blocked, sent back: %s" % [step_of_3 + 1, returns], blocked[0] > 0 and me.health.current == 5.0 and (_net.roster[2].kills > kills) == returns,
					[blocked[0], me.health.current, _net.roster[2].kills - kills])
			_check("and it never wins", not _rules.over and step.call() == LAST, _net.roster[2])
	me.weapons.returns_blocked = false

	# The melee key with the pen in hand.
	await _on_step(2, LAST, InputCommand.Action.TAKE_PEN)
	_put(2, STAGE)
	_put(3, STAGE + Vector3(0, 0, -1.6))
	await _wait(2)
	_who(3).health.reset(0.5)
	var drawn := 0
	for i: int in 60:
		_act(2, InputCommand.Action.STAB if i % 8 < 6 else 0)
		drawn += me.weapons.data.dagger_tick
		await _wait(1)
	_check("the pen is there, but no dagger beside the katana", me.weapons.data.kit == WeaponHolder.Kit.PEN and drawn == 0 and _who(3).health.is_alive(), [me.weapons.data.kit, drawn])
	await _stop()

	for way: Array in [["slash", InputCommand.Action.FIRE, 1.6], ["stab", InputCommand.Action.GRAPPLE, 1.6], ["stab with the melee key", InputCommand.Action.STAB, 1.6], ["dash cut", InputCommand.Action.DASH, 2.2]]:
		await _gun_host(3)
		await _on_step(2, LAST)
		_put(2, STAGE)
		_put(3, STAGE + Vector3(0, 0, -way[2]))
		_put(4, STAGE + Vector3(0, 0, -way[2] - 0.9))  # Two at once win once.
		await _wait(2)
		_who(3).health.reset(0.5)
		_who(4).health.reset(0.5)
		var took := await _attack(2, way[1], 60)
		_check("a %s wins" % way[0], took >= 0 and _rules.over and _rules.winner == "P2" and _net.roster[2].score == 10, _net.roster[2])
		await _stop()


func _gun_knock() -> void:
	await _gun_host(3)
	var news: Array[String] = []
	var hear := func(text: String) -> void: news.append(text)
	_net.news.connect(hear)
	var stab := func(victims: Array) -> void:
		_put(2, STAGE)
		for i: int in victims.size():
			_put(victims[i], STAGE + Vector3(i * 0.8 - 0.4 * (victims.size() - 1), 0, -1.5))
		await _wait(2)
		for id: int in victims:
			_who(id).health.reset(0.5)
		await _attack(2, InputCommand.Action.STAB, 60)
		await _wait(20)
	_net.roster[3].score = 4
	await _on_step(2, 2)
	await stab.call([3])
	_check("a melee kill is a step as well", _net.roster[2].score == 3 and _who(2).weapons.data.kit == _kit(3), _net.roster[2])
	_check("and takes one from the other", _net.roster[3].score == 3 and _who(3).weapons.allowed_kits() == [_kit(3), WeaponHolder.Kit.PEN] and _who(3).weapons.data.kit == _kit(3), _net.roster[3])
	_check("for 100 more points", _net.roster[2].points == 100 + 50 + 100, _net.roster[2].points)
	_check("everyone hears of it", news == ["P2 knocked P3 back a weapon"], news)
	_net.roster[3].score = 0
	await _on_step(2, 3, InputCommand.Action.TAKE_PEN)
	await stab.call([3])
	_check("nobody falls below the first", _net.roster[3].score == 0 and _net.roster[2].score == 4 and _net.roster[2].points == 250 + 150 and news.size() == 1, _net.roster[2])
	_net.roster[3].score = LAST
	await _on_step(2, 0)
	_check("the last step shows a katana", not _shows_no_katana(3), "")
	await stab.call([3])
	_check("from the katana back to the golden gun", _net.roster[3].score == LAST - 1 and _who(3).weapons.allowed_kits() == [WeaponHolder.Kit.GOLDEN, WeaponHolder.Kit.PEN]
			and _shows_no_katana(3), _who(3).weapons.allowed_kits())

	# Two at once.
	await _on_step(2, 2)
	_hit(2, 3)
	_hit(2, 4)
	await _wait(3)
	_check("two in one blast are one step", _net.roster[2].score == 3, _net.roster[2])
	await _on_step(2, LAST - 1)
	_net.roster[3].score = 5
	_net.roster[4].score = 5
	var kills: int = _net.roster[2].kills
	await stab.call([3, 4])
	_check("two in one stab are one step, and no win", _net.roster[2].score == LAST and _net.roster[2].kills == kills + 2 and not _rules.over
			and _net.roster[3].score == 4 and _net.roster[4].score == 4, _net.roster)
	# The second steps in when the first is already down.
	for step: int in [1, LAST - 1]:
		await _on_step(2, step)
		kills = _net.roster[2].kills
		_put(2, STAGE)
		_put(3, STAGE + Vector3(0, 0, -1.5))
		_put(4, STAGE + Vector3(0, 0, -12))
		await _wait(2)
		_who(3).health.reset(0.5)
		await _attack(2, InputCommand.Action.STAB, 60)
		_put(4, STAGE + Vector3(0, 0, -1.5))
		_who(4).health.reset(0.5)
		for i: int in 12:
			_act(2, InputCommand.Action.STAB)
			await _wait(1)
		_check("a stab is over with the step it brought", _net.roster[2].score == step + 1 and _net.roster[2].kills == kills + 1 and not _rules.over, [_net.roster[2], kills])

	# Everything else is only a kill.
	await _on_step(2, 3)
	for cause: StringName in [&"satchel", &"pound", &"grimoire", &"uzis"]:
		await _hit_with(2, 3, cause)
	_check("other kills are no step", _net.roster[2].score == 3, _net.roster[2])
	await _on_step(2, 4)
	_who(3).health.reset(1.0)
	_who(3).health.ignite(_who(2).health, 1.0, 0.5)
	await _wait(40)
	_check("a fire counts while you still hold the grimoire", _net.roster[2].score == 5, _net.roster[2])
	_put(2, Vector3(0, -40, 0))
	await _wait(3)
	_hit(2, 2)
	await _wait(3)
	_check("falling and killing yourself change nothing", _net.roster[2].score == 5 and _net.roster[2].deaths >= 2, _net.roster[2])
	_net.news.disconnect(hear)
	await _stop()


func _gun_kits() -> void:
	await _gun_host(2)
	var me := _who(2)
	# Coming back.
	await _on_step(2, 3, InputCommand.Action.TAKE_PEN)
	_hit(3, 2)
	await _wait(3)
	_check("back with the weapon of the step, full and ready", me.weapons.data.kit == _kit(3) and me.weapons.data.ammo == me.weapons.gun().tuning.magazine_size
			and me.weapons.data.swap_ticks == 0 and me.weapons.data.previous_kit == WeaponHolder.Kit.PEN, [me.weapons.data.kit, me.weapons.data.ammo])
	_act(2, 0)
	_act(2, InputCommand.Action.SWAP_KIT)
	_check("the swap key gets the pen", me.weapons.data.kit == WeaponHolder.Kit.PEN, me.weapons.data.kit)
	for i: int in 25:
		_act(2, 0)
	_act(2, InputCommand.Action.SWAP_KIT)
	_check("and the gun again", me.weapons.data.kit == _kit(3), me.weapons.data.kit)

	# A client that wants more.
	var right: Array = [_kit(3), WeaponHolder.Kit.PEN]
	var build := me.build.copy()
	build.kits.assign([WeaponHolder.Kit.RAILGUN, WeaponHolder.Kit.BOLA])
	var client: Variant = (_net.match_.get_script() as GDScript).get_script_constant_map()["ClientInput"].new()
	client.builds.append([0, build.to_wire()])
	me.weapons.data.ammo = 2
	_net.match_._use_build_for(2, client, 1)
	_check("picking other weapons changes nothing now, nor reloads", me.weapons.allowed_kits() == right and me.weapons.data.kit == _kit(3) and me.weapons.data.ammo == 2,
			[me.weapons.allowed_kits(), me.weapons.data.ammo])
	_check("but is kept", me.build.kits == [WeaponHolder.Kit.RAILGUN, WeaponHolder.Kit.BOLA], me.build.kits)
	var wrong: Array = []
	for loadout: int in Classes.LOADOUT_ACTIONS:
		_act(2, 0)
		_act(2, loadout)
		if me.weapons.allowed_kits() != right or me.weapons.ammo_of(_kit(3)) > 2:
			wrong.append(loadout)
		for action: int in WeaponHolder.TAKE_ACTIONS.keys() + [InputCommand.Action.NEXT_KIT, InputCommand.Action.LAST_KIT, InputCommand.Action.SWAP_KIT]:
			_act(2, 0)
			_act(2, action)
			for i: int in 20:
				_act(2, 0)
			if me.weapons.data.kit not in right:
				wrong.append([loadout, action])
	_check("no button gives anything else", wrong.is_empty(), wrong)
	await _on_step(2, LAST)
	for action: int in WeaponHolder.TAKE_ACTIONS.keys() + [InputCommand.Action.NEXT_KIT, InputCommand.Action.LAST_KIT, InputCommand.Action.SWAP_KIT]:
		_act(2, 0)
		_act(2, action)
		if me.weapons.data.kit not in [WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN]:
			wrong.append(action)
	_check("on the last step there are only the katana and the pen", wrong.is_empty() and me.weapons.allowed_kits() == [WeaponHolder.Kit.SWORD, WeaponHolder.Kit.PEN], me.weapons.allowed_kits())
	_act(2, 0)
	_act(2, Classes.LOADOUT_ACTIONS[Classes.AVATAR])
	_check("abilities stay your own", me.abilities.mobility.free_moves and me.abilities.mobility.dash == me.build.switches[&"dash"], me.is_avatar())
	# What is sent to the others, and back.
	var copy := WeaponData.new()
	NetState.unpack(NetState.pack(me.weapons.data), copy)
	_check("the weapon travels with the state", copy.issued_kit == WeaponHolder.Kit.SWORD and copy.kit == me.weapons.data.kit, copy.issued_kit)
	me.issue(-1)
	_check("without the match, your own picks are back", me.weapons.allowed_kits() == [WeaponHolder.Kit.RAILGUN, WeaponHolder.Kit.BOLA, WeaponHolder.Kit.PEN], me.weapons.allowed_kits())

	# The loadout screen.
	var layer: Node = _net.match_.local.get_node(^"../HudLayer")
	var screen: Variant = layer.get_node(^"LoadoutScreen")
	screen.open()
	_check("the loadout screen says that it is for later", screen._note.text.contains("next match"), screen._note.text)
	screen.hide()

	# Late, and back after a dropout.
	_net.roster[9] = _net._new_entry("Late")
	_net.match_._add_player(9)
	_net.match_._place_at_spawn(9)
	_check("whoever comes late starts with the first", _who(9).weapons.allowed_kits() == [_kit(0), WeaponHolder.Kit.PEN] and _who(9).weapons.data.kit == _kit(0)
			and not _who(9).weapons.returns_blocked, _who(9).weapons.allowed_kits())
	_net.roster[3].score = 6
	_net._keys[3] = "key"
	_net._on_peer_left(3)
	await _wait(3)
	_net._hello("P3", _net.PROTOCOL, "key")  # Nobody sent it, so it is number 0.
	_net.roster[7] = _net.roster[0]
	_net.roster.erase(0)
	_net.match_._add_player(7)
	_net.match_._place_at_spawn(7)
	_check("whoever comes back keeps the step", _net.roster[7].score == 6 and _who(7).weapons.data.kit == _kit(6), _net.roster[7])

	# Blocking.
	var all: Array = _net.match_.players.values()
	_check("no katana sends anything back", all.size() == 4 and all.all(func(one: Player) -> bool: return not one.weapons.returns_blocked), all.size())
	_net.match_.end()
	_check("until the mode ends", all.all(func(one: Player) -> bool: return one.weapons.returns_blocked), "")
	await _stop()
	await _host(Mode.FREE_FOR_ALL, 0, 1)
	_check("the next mode has its own weapons and blocks", _who(1).weapons.returns_blocked and _who(2).weapons.returns_blocked and _who(1).weapons.data.issued_kit == -1, "")
	_net.start_match(Mode.GUN_GAME, 2)
	await _loaded()
	await _wait(3)
	_check("and back again", _net.map == 2 and not _who(1).weapons.returns_blocked and _who(1).weapons.allowed_kits() == [_kit(0), WeaponHolder.Kit.PEN], _who(1).weapons.allowed_kits())
	_net.next_mode = 0
	_net.next_map = 0
	await _stop()


## Two weapons on every step: every way to switch, and new steps with the pen out.
func _gun_pen() -> void:
	await _gun_host(2)
	var me := _who(2)
	var gun := me.weapons
	_act(2, Classes.LOADOUT_ACTIONS[Classes.AVATAR])
	# From the weapon to the pen and back, by [out, back].
	var ways: Array = [[InputCommand.Action.NEXT_KIT, InputCommand.Action.NEXT_KIT], [InputCommand.Action.LAST_KIT, InputCommand.Action.LAST_KIT],
			[InputCommand.Action.SWAP_KIT, InputCommand.Action.SWAP_KIT]]
	for step: int in 10:
		await _on_step(2, step)
		var keys: Dictionary = me.input.bindings
		var own: int = WeaponHolder.TAKE_ACTIONS.find_key(_kit(step))
		_check("step %d: key 1 is the weapon, 3 the pen, and 2 nothing" % (step + 1), keys.get(&"avatar_weapon_1") == own
				and keys.get(&"avatar_weapon_3") == InputCommand.Action.TAKE_PEN and not keys.has(&"avatar_weapon_2"), keys)
		var wrong: Array = []
		for way: Array in ways + [[InputCommand.Action.TAKE_PEN, own]]:
			for i: int in 2:
				_act(2, 0)
				_act(2, way[i])
				for j: int in 25:
					_act(2, 0)
				if gun.data.kit != (WeaponHolder.Kit.PEN if i == 0 else _kit(step)):
					wrong.append([way, i, gun.data.kit])
		if step < LAST:
			_act(2, InputCommand.Action.TAKE_SWORD)
			if gun.data.kit != _kit(step):
				wrong.append("katana")
		_check("every way of switching goes between those two", wrong.is_empty(), wrong)

	# Up and down with the pen out, halfway to it, and in the middle of a hit.
	for change: int in [1, -1]:
		for step: int in range(LAST) if change > 0 else range(1, 10):
			for ticks: int in [1, 30]:
				await _on_step(2, step)
				_act(2, InputCommand.Action.TAKE_PEN)
				for i: int in ticks:
					_act(2, InputCommand.Action.FIRE if i == 27 else 0)
				var had: int = gun.data.kit
				_net.roster[2].score = step + change
				await _wait(2)
				var right := had == WeaponHolder.Kit.PEN and gun.data.kit == _kit(step + change) and gun.data.previous_kit == WeaponHolder.Kit.PEN
				for i: int in 25:
					_act(2, 0)
				right = right and gun.data.swap_ticks == 0 and gun.data.pen_tick == 0
				_act(2, InputCommand.Action.SWAP_KIT)
				if not right or gun.data.kit != WeaponHolder.Kit.PEN:
					_check("from step %d by %d with the pen out" % [step + 1, change], false, [had, gun.data.kit, gun.data.previous_kit, gun.data.swap_ticks])
	_check("a new step always puts its weapon in hand, and the pen stays", true, "")

	# For real: a stab with the pen in hand, then the new weapon kills.
	await _on_step(2, 0, InputCommand.Action.TAKE_PEN)
	_put(2, STAGE)
	_put(3, STAGE + Vector3(0, 0, -1.5))
	await _wait(2)
	_who(3).health.reset(0.5)
	await _attack(2, InputCommand.Action.STAB, 60)
	_check("a stab beside the pen brings the next weapon", _net.roster[2].score == 1 and gun.data.kit == _kit(1), [_net.roster[2], gun.data.kit])
	for i: int in 25:
		_act(2, 0)
	_put(2, STAGE)
	_put(3, STAGE + Vector3(0, 0, -4))
	_who(3).health.reset(5.0)
	await _wait(2)
	await _attack(2, InputCommand.Action.FIRE)
	_check("which works at once", _net.roster[2].score == 2, _net.roster[2])
	# A fire that kills after the pen came out.
	await _on_step(2, 4, InputCommand.Action.TAKE_PEN)
	_who(3).health.reset(1.0)
	_who(3).health.ignite(me.health, 1.0, 0.5)
	await _wait(40)
	_check("so does a fire from before", _net.roster[2].score == 5 and gun.data.kit == _kit(5), [_net.roster[2], gun.data.kit])
	await _stop()


## Five Avatars with every button at random, close together.
func _gun_wild(map: int) -> void:
	await _host(Mode.GUN_GAME, map, 4)
	var random := RandomNumberGenerator.new()
	random.seed = 11 + map
	var all_buttons: Array = InputCommand.Action.values()
	var orders: Dictionary[int, Array] = {}
	var problem := ""
	var middle: Vector3 = _net.match_.points.spawns[0]
	var most := 0
	var back := 0
	var ticks := 0
	var before: Dictionary[int, int] = {}
	for id: int in [2, 3, 4, 5]:
		_act(id, Classes.LOADOUT_ACTIONS[Classes.AVATAR])
		before[id] = 0
	for i: int in 5000:
		ticks = i
		for id: int in [2, 3, 4, 5]:
			if i % 300 == 0:
				_put(id, middle + Vector3(random.randf_range(-1, 1), 0, random.randf_range(-1, 1)))
			if i % 10 == 0:
				# Mostly at somebody, or nobody would ever get anywhere.
				var other := _who(2 + (id - 1 + random.randi() % 3) % 4)
				var way := other.global_position - _who(id).global_position
				var yaw := atan2(-way.x, -way.z) if random.randf() < 0.7 else random.randf() * TAU
				var buttons: int = InputCommand.Action.FIRE if random.randf() < 0.7 else 0
				for button: int in all_buttons:
					buttons |= button if random.randf() < 0.06 else 0
				orders[id] = [buttons, yaw, random.randf_range(-0.2, 0.2), Vector2(random.randf_range(-1, 1), random.randf_range(-0.3, 1))]
			_act(id, orders[id][0] if i % 10 < 8 else 0, orders[id][1], orders[id][2], orders[id][3])
		var scores := [2, 3, 4, 5].map(func(id: int) -> int: return _net.roster[id].score)
		await _wait(1)
		for id: int in [2, 3, 4, 5]:
			var score: int = _net.roster[id].score
			var held: WeaponHolder = _who(id).weapons
			if score - before[id] > 1 or before[id] - score > 3 or score < 0 or score > 10:
				problem = "%d went from step %d to %d" % [id, before[id], score]
			elif score == scores[id - 2] and score == before[id] and not _rules.over and (held.data.issued_kit != _kit(mini(score, LAST)) or held.data.kit not in held.allowed_kits()
					or held.allowed_kits() != [_kit(mini(score, LAST)), WeaponHolder.Kit.PEN]):
				problem = "%d has %s on step %d" % [id, held.allowed_kits(), score]
			elif held.returns_blocked or not _who(id).global_position.is_finite():
				problem = "%d is broken" % id
			back += 1 if score < before[id] else 0
			before[id] = score
			most = maxi(most, score)
		if problem or _rules.over:
			problem += " (tick %d)" % i if problem else ""
			break
	_check("wild gun game on map %d" % map, problem.is_empty() and most >= 2, problem if problem else "most steps %d, %d knocked back, won by %s, %s deaths, %d ticks" % [most, back, _rules.winner, _all_deaths(), ticks])
	await _stop()


# --- Surfing ---

## A ridge going down along -Z, with a fresh player just above its right side.
func _on_ramp(drop: float) -> void:
	_clear()
	await _flat_world()
	var ramp := SurfRamp.new()
	var line := PackedVector3Array()
	for i: int in 31:
		line.append(Vector3(0, 20.0 - i * drop, -i * 2.0))
	ramp.line = line
	_world.add_child(ramp)
	await physics_frame
	await physics_frame
	_player.motor.teleport(Vector3(1.6, 18.6, -1))
	_player.motor.data.velocity = Vector3(0, 0, -10)


## Speed that height is worth. Surfing trades one for the other and adds nothing.
func _worth() -> float:
	var move := _player.motor.data
	return move.velocity.length_squared() * 0.5 + _player.motor.tuning.gravity * move.position.y


func _surf() -> void:
	await _on_ramp(0.4)
	_steps(12, NONE)
	var fast := 0.0
	var ticks := 0
	var most := -INF
	var before := _worth()
	for i: int in 130:
		var move := _player.motor.data
		var hold := clampf(0.6 + 0.5 * (17.4 + move.position.z * 0.2 - move.position.y) - 0.2 * (move.velocity.y + 3.0), 0.0, 1.0)
		_step(Vector2(-hold, 0), 0, 0.0)
		ticks += 1 if move.surf_normal != Vector3.ZERO else 0
		fast = maxf(fast, move.velocity.length())
		most = maxf(most, _worth() - before)
		before = _worth()
	_check("steering into a ramp rides it, faster and faster", ticks > 90 and fast > 15.0, "%d ticks, %.1f m/s" % [ticks, fast])
	_check("speed only comes from height", most < 1.0, "%.2f" % most)
	await _on_ramp(0.4)
	_steps(60, NONE)
	_check("without steering you slide off", _player.motor.data.position.x > 3.5, _player.motor.data.position)
	await _on_ramp(0.0)
	_steps(12, NONE)
	var start := _player.motor.data.velocity.length()
	_steps(40, Vector2(0, -1))
	_check("pulling back brakes", MovementMotor.flatten(_player.motor.data.velocity).dot(Vector3.FORWARD) < start * 0.5, _player.motor.data.velocity)
	await _on_ramp(0.0)
	_player.motor.data.velocity = Vector3.ZERO
	var high := -INF
	for i: int in 200:
		_step(Vector2(-1, 0), 0, 0.0)
		if i > 20:
			high = maxf(high, _player.motor.data.position.y)
	_check("nobody walks up from standing still", high < 18.6, high)
	# Back up with speed, and off the top.
	var leaves: Array[float] = []
	for speed: float in [8.0, 18.0]:
		await _on_ramp(0.0)
		_player.motor.teleport(Vector3(3.5, 15.4, -1))
		_player.motor.data.velocity = Vector3(0, 0, -speed)
		high = 0.0
		for i: int in 150:
			_step(Vector2(-1, 0), 0, PI * 0.25)
			high = maxf(high, _player.motor.data.position.y - 20.0)
		leaves.append(high)
	_check("with speed you surf up and jump off the top", leaves[1] > 1.5 and leaves[0] <= 0.0, leaves)
	# Up and down again and again.
	await _on_ramp(0.0)
	_player.motor.teleport(Vector3(3.0, 16.2, -1))
	_player.motor.data.velocity = Vector3(0, 0, -20)
	fast = 0.0
	ticks = 0
	var rising := false
	for i: int in 1500:
		var move := _player.motor.data
		if move.position.z < -45.0:
			_player.motor.set_body_position(move.position + Vector3(0, 0, 40))
		rising = move.position.y < 16.0 or (rising and move.position.y < 17.0)
		_step(Vector2(-1, 0), 0, 0.5 if rising else -0.25)
		ticks += 1 if move.surf_normal != Vector3.ZERO else 0
		fast = maxf(fast, move.velocity.length())
	_check("weaving up and down does not speed you up forever", ticks > 1200 and fast < 28.0, "%d ticks, %.1f m/s" % [ticks, fast])
	# Off the end with the side key still held: straight on, then where you look.
	await _on_ramp(0.4)
	_player.motor.data.surfed = true
	_player.motor.teleport(Vector3(0, 30, -80))
	_player.motor.data.surfed = true
	_player.motor.data.velocity = Vector3(0, 0, -20)
	_steps(20, Vector2(-1, 0))
	var way := _player.motor.data.velocity
	_check("leaving a ramp hardly bends your path", absf(way.x) < 5.0 and MovementMotor.flatten(way).length() > 19.9, way)
	for i: int in 30:
		_step(Vector2(-1, 0), 0, PI * 0.5)
	way = _player.motor.data.velocity
	_check("looking elsewhere turns you in the air at full speed", way.x < -18.0 and MovementMotor.flatten(way).length() > 19.9, way)
	_clear()


## Runs at a curved ramp from its foot. Returns how high the feet get above its floor.
func _run_up(ramp: LaunchRamp, speed: float) -> float:
	var foot: float = ramp.outline()[0].x
	_player.motor.teleport(ramp.global_transform * Vector3(0, 0.02, foot + 0.9))
	var yaw := ramp.global_rotation.y
	_step(NONE, 0, yaw)
	_player.motor.data.velocity = ramp.global_basis * Vector3(0, 0, -speed)
	var top := 0.0
	for i: int in 100:
		_step(FORWARD, 0, yaw)
		top = maxf(top, _player.motor.data.position.y - ramp.global_position.y)
	return top


func _fling() -> void:
	await _flat_world()
	var alone := LaunchRamp.new()
	alone.position = Vector3(0, 0, -10)
	_world.add_child(alone)
	await physics_frame
	await physics_frame
	_check("running is too slow for a curved ramp", _run_up(alone, 8.0) < 2.4, _run_up(alone, 8.0))
	var tops: Array[float] = []
	for speed: float in [10.0, 13.0, 18.0, 25.0]:
		tops.append(_run_up(alone, speed))
	_check("faster in is higher up", tops[0] > 3.5 and tops[1] > tops[0] + 1.0 and tops[2] > tops[1] + 1.0 and tops[3] > tops[2] + 2.0, tops)
	_player.motor.teleport(Vector3(0, 0.02, -4))
	_step(NONE)
	_player.motor.data.velocity = Vector3(0, 0, -13)
	for i: int in 60:
		_step(FORWARD)
		if _player.motor.data.flung:
			break
	var way := _player.motor.data.velocity
	_check("mostly up, not forward", way.y > 2.0 * MovementMotor.flatten(way).length(), way)
	for map: Dictionary in Maps.ALL:
		if map.plays == [&"bomb"]:
			continue  # Nobody flies there.
		await _load_map(map.path, Vector3(0, 60, 0))
		var low: Array[String] = []
		var ramps := _world.find_children("*", "LaunchRamp", true, false)
		for ramp: LaunchRamp in ramps:
			var top := _run_up(ramp, 15.0)
			if top < ramp.height + 1.5:
				low.append("%s %.1f" % [ramp.name, top])
		_check("%s: every launch ramp flings" % map.name, ramps.size() >= 2 and low.is_empty(), "%d ramps, not: %s" % [ramps.size(), low])


# --- Maps ---

## Every spawn, hill and flag has room and can be walked, jumped and climbed to.
func _points() -> void:
	for map: Dictionary in Maps.ALL:
		await _load_map(map.path, Vector3(0, 60, 0))
		var points: MatchPoints = _world.get_node(^"MatchPoints")
		var places: Dictionary[String, Vector3] = {"flag 1": points.flag_1, "flag 2": points.flag_2}
		for list: Array in [["spawn", points.spawns], ["home 1", points.home_spawns_1], ["home 2", points.home_spawns_2], ["hill", points.hills], ["zone", points.zones], ["site 1", points.sites_1], ["site 2", points.sites_2]]:
			for i: int in list[1].size():
				places["%s %d" % [list[0], i]] = list[1][i]
		var blocked := places.keys().filter(func(title: String) -> bool:
			return not _player.motor.has_room(places[title] + Vector3.UP * 0.06, 1.8) or not _has_floor(places[title]))
		_check("%s: everything has room" % map.name, blocked.is_empty(), blocked)
		var reached := _walk_from(points.spawns[0])
		var cut_off := places.keys().filter(func(title: String) -> bool: return not _was_reached(reached, places[title]))
		_check("%s: everything can be reached" % map.name, cut_off.is_empty(), "%d places, not: %s" % [reached.size(), cut_off])
		for team: int in ([1, 2] if map.plays.has(&"breach") else []):
			var sites := points.sites(team)
			_check("%s: two points for team %d, apart and on its side" % [map.name, team], sites.size() == 2 and sites[0].distance_to(sites[1]) > 14.0
					and sites.all(func(site: Vector3) -> bool: return signf(site.z) == signf(points.flag(team).z)), sites)
			var narrow := sites.filter(func(site: Vector3) -> bool:
				return range(8).any(func(i: int) -> bool:
					var at := site + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8) * 2.0
					return not _has_floor(at) or not _player.motor.has_room(at + Vector3.UP * 0.08, 1.8)))
			_check("%s: room to stand all over them" % map.name, narrow.is_empty(), narrow)
		var mean := INF
		for i: int in points.spawns.size():
			for j: int in i:
				mean = minf(mean, points.spawns[i].distance_to(points.spawns[j]))
		# In Bomb defusal a whole side starts together.
		_check("%s: enough spawns, well apart" % map.name, points.spawns.size() >= 8 and mean > (4.0 if not map.plays.has(&"bomb") else 2.0) and points.hills.size() >= 4, "%d, %.1f m" % [points.spawns.size(), mean])
		_check("%s: three zones where Zones is played" % map.name, points.zones.size() == (3 if map.plays.has(&"zones") else 0), points.zones)


func _has_floor(at: Vector3) -> bool:
	return not _ray(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.3).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


## Floods the map in steps of a metre. Up by at most a jump and a climb.
func _walk_from(start: Vector3) -> Dictionary[Vector3i, float]:
	var levels: Dictionary[Vector2i, Array] = {}
	var seen: Dictionary[Vector3i, float] = {}
	var waiting: Array[Vector3] = [Vector3(roundf(start.x), start.y, roundf(start.z))]
	while not waiting.is_empty():
		var at: Vector3 = waiting.pop_back()
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var cell := Vector2i(roundi(at.x), roundi(at.z)) + way
			if not levels.has(cell):
				levels[cell] = _levels(cell)
			for y: float in levels[cell]:
				var key := Vector3i(cell.x, roundi(y * 10.0), cell.y)
				if seen.has(key) or y - at.y > 2.6:
					continue
				var to := Vector3(cell.x + OFF_EDGES.x, y, cell.y + OFF_EDGES.y)
				var high := maxf(at.y, y) + 0.1
				var clear := _player.motor.has_room(Vector3(at.x, high, at.z), 1.0) and _player.motor.has_room(Vector3(to.x, high, to.z), 1.0) \
						and _player.motor.has_room(Vector3((at.x + to.x) * 0.5, high, (at.z + to.z) * 0.5), 1.0)
				if clear:
					seen[key] = y
					waiting.append(to)
	return seen


## The heights of every floor above one spot.
func _levels(cell: Vector2i) -> Array:
	var found: Array = []
	var y := 30.0
	while true:
		var hit := _ray(Vector3(cell.x + OFF_EDGES.x, y, cell.y + OFF_EDGES.y), Vector3(cell.x + OFF_EDGES.x, -2, cell.y + OFF_EDGES.y))
		if hit.is_empty():
			return found
		y = hit.position.y - 0.05
		if hit.normal.y > 0.7 and _player.motor.has_room(hit.position + Vector3.UP * (0.1 if hit.normal.y > 0.99 else 0.3), 1.0):
			found.append(hit.position.y)
	return found


func _was_reached(reached: Dictionary[Vector3i, float], place: Vector3) -> bool:
	for key: Vector3i in reached:
		if Vector2(key.x - place.x, key.z - place.z).length() < 1.3 and absf(reached[key] - place.y) < 0.6:
			return true
	return false


## Random play with each weapon must not get out of the map or stuck in it.
func _wild(index: int) -> void:
	var path := Maps.path_of(index)
	var half: Vector2 = Vector2(26, 32) if index == 0 else ((load(path) as PackedScene).instantiate().get_node(^"SkyWalls") as SkyWalls).half_size - Vector2.ONE
	for kit: int in [InputCommand.Action.TAKE_SWORD, InputCommand.Action.TAKE_GUN]:
		await _load_map(path, Vector3(0, 0.02, 0))
		var start: Vector3 = (_world.get_node(^"MatchPoints") as MatchPoints).spawns[0]
		_player.motor.teleport(start)
		_player.set_slow_pace(Maps.ALL[index].plays == [&"bomb"])
		_step(NONE, kit)
		_steps(40, NONE)
		await _chaos_run([path, half, 9.0, LOWEST.get(Maps.ALL[index].name, 0.0)], 5 + index, [JUMP, InputCommand.Action.GRAPPLE, InputCommand.Action.DASH], [CROUCH, InputCommand.Action.FIRE])
