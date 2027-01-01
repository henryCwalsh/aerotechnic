class_name NetMatch
extends Node
## Runs a match. The host simulates everyone from their input commands. Each
## other computer runs its own player ahead at once, then corrects it if the
## host saw something else, and shows everybody else slightly in the past.
##
## Shots are fair because the host moves everyone back to where the shooter
## saw them before it checks a hit.

signal respawned
## Someone killed the player of this computer in this tick of the host. lag is how
## many ticks ago the killer saw everyone else. bullet is where it came from, where
## it hit and where you stood, or empty.
signal killed(killer: int, at_tick: int, lag: int, bullet: PackedVector3Array)
## You killed someone with a bullet. body is whoever it hit, at is where they
## stood, and won is true if that decided the match.
signal bullet_kill(body: RemoteBody, from: Vector3, to: Vector3, at: Vector3, won: bool)

const PLAYER: PackedScene = preload("res://player/player.tscn")
const FALL_LIMIT: float = -20.0
## Each packet repeats the last commands, so a lost one does no harm.
const COMMANDS_PER_PACKET: int = 10
## Commands a client may be behind before the host catches up.
const QUEUE_START: float = 2.0
## On uneven Wi-Fi more commands are kept waiting, up to this many.
const QUEUE_MOST: float = 8.0
## This many too many means someone froze. The oldest are given up.
const QUEUE_TOO_LONG: int = 60
## After this many seconds without a word, a player is taken off the field until
## they are heard again.
const AWAY_AFTER: float = 3.0
## Commands a client may catch up at once, after either side froze.
const MOST_CREDIT: float = 60.0
## How far back in time a shot may count, in ticks.
const MOST_REWIND: int = 30
## Older commands are given up when the connection stalls.
const MOST_UNANSWERED: int = 90
## Seconds you can keep moving without hearing from the host.
const PLAY_ON_FOR: float = 1.5
const MOST_BYTES: int = 1 << 18
const LEAST_DELAY: float = 2.0
const MOST_DELAY: float = 14.0
## Corrections further than this are shown at once, like a respawn.
const JUMP_DISTANCE: float = 3.0
## Nobody comes back this close to the hill.
const SPAWN_OFF_HILL: float = 12.0
## Ticks between telling the others about new Avatar builds of one player.
const BUILDS_EVERY: int = 6
## Builds that may wait for their command. Older ones are given up.
const MOST_BUILDS: int = 60
## Out until the next round of Bomb defusal. Longer than any match.
const UNTIL_NEXT_ROUND: int = 1 << 30

## Signals the host passes on, as [component, signal].
const EVENTS: Array[Array] = [
	[&"weapons", &"fired"], [&"weapons", &"reload_started"], [&"weapons", &"reload_finished"],
	[&"weapons", &"kit_swapped"], [&"weapons", &"swung"], [&"weapons", &"melee_hit"],
	[&"weapons", &"bullet_blocked"], [&"weapons", &"block_broken"], [&"weapons", &"bow_drawn"],
	[&"weapons", &"projectile_launched"], [&"weapons", &"projectile_hit"], [&"weapons", &"grenade_bounced"],
	[&"abilities", &"dashed"], [&"abilities", &"grapple_fired"], [&"abilities", &"grapple_hit"],
	[&"abilities", &"grapple_missed"], [&"abilities", &"blinked"], [&"weapons", &"hit_confirmed"],
	[&"weapons", &"bullet_returned"], [&"weapons", &"volley_fired"], [&"weapons", &"flint_fired"],
	[&"abilities", &"satchel_thrown"], [&"abilities", &"satchel_stuck"], [&"abilities", &"satchel_exploded"],
	[&"abilities", &"hopped"], [&"abilities", &"wall_kicked"], [&"abilities", &"bunny_hopped"],
	[&"abilities", &"smoking"], [&"abilities", &"healed"],
	[&"weapons", &"stabbed"], [&"abilities", &"updrafted"], [&"weapons", &"dash_cut"],
	[&"abilities", &"air_jumped"], [&"abilities", &"charge_jumped"], [&"abilities", &"slide_jumped"],
	[&"abilities", &"power_slid"], [&"abilities", &"pound_started"], [&"abilities", &"pounded"],
	[&"abilities", &"pound_bounced"], [&"health", &"died"], [&"weapons", &"damage_dealt"],
	[&"weapons", &"core_taken"], [&"weapons", &"core_lost"], [&"weapons", &"core_thrown"],
	[&"weapons", &"bolt_cast"], [&"weapons", &"charge_started"], [&"weapons", &"charge_cancelled"],
	[&"weapons", &"bola_caught"], [&"abilities", &"legs_wrapped"], [&"abilities", &"legs_freed"],
	[&"weapons", &"dagger_drawn"]]
const HIT_CONFIRMED: int = 17
const MELEE_HIT: int = 5
const DAMAGE_DEALT: int = 40
const BOLA_CAUGHT: int = 47

## What others need to draw a player, as [component data, variables].
const SHOWN: Array[Array] = [
	[&"motor", [&"position", &"velocity", &"state", &"body_height", &"grounded", &"look_yaw",
		&"mantle_to", &"mantle_tick", &"mantle_total_ticks"]],
	[&"weapons", [&"loadout", &"issued_kit", &"kit", &"previous_kit", &"swap_ticks", &"reload_ticks", &"recoil", &"aim", &"blocking", &"facing_yaw",
		&"swing_tick", &"stabbing", &"draw_ticks", &"nock_ticks", &"projectiles", &"pen_tick", &"flip_tick", &"carry_ticks", &"charge_ticks", &"dagger_tick"]],
	[&"abilities", [&"harpoon", &"harpoon_position", &"harpoon_direction", &"harpoon_ticks",
		&"grapple_point", &"grapple_enemy", &"wall_normal",
		&"satchel_stage", &"satchel_ticks", &"satchel_position", &"satchel_velocity", &"satchel_normal",
		&"smoke_ticks", &"smoked_ticks", &"bola_ticks"]]]

## For testing bad connections: extra delay in seconds, and share of packets lost.
var fake_delay: Vector2 = Vector2.ZERO
var fake_loss: float = 0.0
## How often this computer's prediction had to be corrected.
var corrections: int = 0
## The biggest packet sent, in bytes. Above about 1390 they are split up.
var largest_packet: int = 0
## How long the host's last tick took.
var tick_usec: int = 0

## The score, the clock and the goals of the mode.
var rules: MatchRules = MatchRules.new()
var points: MatchPoints
## What just happened, for replays.
var record: MatchRecord = MatchRecord.new()

var local: Player
var local_id: int = 0
var players: Dictionary[int, Player] = {}
var running: bool = false
var tick: int = 0

## Peer id to that player's AvatarBuild as sent. Clients hear them from the host.
var _builds: Dictionary[int, PackedFloat32Array] = {}
## Host only. Peer id to build, for those who had the map before this computer.
var _early: Dictionary[int, Variant] = {}
## The local build changed since the last tick.
var _build_due: bool = false

# Host.
## Players whose build the others have not heard yet.
var _untold: Array[int] = []
var _clients: Dictionary[int, ClientInput] = {}
var _past: Dictionary[int, Dictionary] = {}  # Peer id to {tick: [position, height, yaw]}.
var _core_past: Dictionary[int, PackedVector3Array] = {}  # Tick to where the grapple could take each ball.
var _fallen: Array[int] = []  # Died this tick.
## Peer id to ticks until they come back, for everyone who was killed.
var _down: Dictionary[int, int] = {}
## The tick that whoever acts now saw the others in.
var _acting_view: float = 0.0
## Peer id to the harm done to them since they came back, as [who, how much, tick].
var _harm: Dictionary[int, Array] = {}
var _acting: int = 0
var _outbox: Array = []
var _told: Array = []  # What the others know about the rules.

# Clients.
var _commands: Array[Array] = []  # [command, view tick, where the core was to grapple], oldest first.
var _predicted: Dictionary[int, Array] = {}
var _snapshots: Array[Dictionary] = []
var _newest_own: Array = []
var _answered: int = -1  ## The last command the host has answered.
var _offsets: Array[int] = []
## Snapshots in a row that came much later than usual.
var _late: int = 0
var _heard_msec: int = 0
var _clock: int = 0
var _view_tick: float = -1.0
var _waiting_events: Array = []
## While the host's word on this player's own actions is passed on.
var _repeating: bool = false
var _looks: Dictionary[int, Array] = {}  # Peer id to [yaw and pitch before, now].


class ClientInput:
	extends RefCounted
	var queue: Dictionary[int, Array] = {}
	## New builds as [first command that uses it, build], oldest first.
	var builds: Array[Array] = []
	var last_tick: int = -1
	var flowing: bool = false
	## Host tick of the latest packet.
	var heard: int = 0
	var away: bool = false
	## How many commands should be waiting. Grows when they run out.
	var target: float = QUEUE_START
	## Stops a cheater from sending more ticks than time allows.
	var credit: float = 0.0
	var credit_usec: int = Time.get_ticks_usec()


func _ready() -> void:
	# Before the views, which read what happened this tick.
	process_physics_priority = -10
	process_priority = -10
	rules.core.kickoff.connect(_kick_off)
	rules.bomb.new_round.connect(_kick_off)
	rules.bomb.blast.connect(_blow_up)
	rules.breach.kickoff.connect(_kick_off)


## Called by the map once it is loaded.
func begin(own_player: Player) -> void:
	var early := _early.duplicate()
	end()
	running = true
	local = own_player
	local_id = multiplayer.get_unique_id()
	points = own_player.get_tree().get_first_node_in_group(&"match_points")
	rules.start(Net.game_mode as MatchRules.Mode, points)
	if Net.game_mode in [MatchRules.Mode.HILL, MatchRules.Mode.FLAGS]:
		points.add_child(Objectives.new())
	elif rules.mode == MatchRules.Mode.CORE:
		points.add_child(load("res://world/core_view.gd").new())
	elif rules.mode == MatchRules.Mode.BEDLAM:
		for ball: CoreRun in rules.balls():
			points.add_child(load("res://world/core_view.gd").of(ball, ball == rules.balls()[0]))
	elif rules.mode == MatchRules.Mode.BOMB:
		points.add_child(load("res://world/bomb_view.gd").new())
		points.add_child(load("res://world/spectator.gd").new())
	elif rules.extra:
		points.add_child(load("res://world/mode_props.gd").new())
	elif rules.mode == MatchRules.Mode.BREACH:
		points.add_child(BreachView.new())
	_register(local_id, local)
	rules.arm(local_id, local)
	_builds[local_id] = local.build.to_wire()
	local.build_changed.connect(func() -> void: _build_due = true)
	if Net.is_host():
		_place_at_spawn(local_id)
		for id: int in early:
			_let_in(id, early[id])
	else:
		_ready_to_play.rpc_id(1, _builds[local_id])


func end() -> void:
	running = false
	for player: Variant in players.values():
		if is_instance_valid(player):
			player.weapons.returns_blocked = true
	local = null
	players.clear()
	NetState.peer_of.clear()
	NetState.instance_of.clear()
	for store: Variant in [_clients, _past, _fallen, _outbox, _commands, _predicted, _snapshots,
			_newest_own, _offsets, _waiting_events, _looks, _told, _builds, _untold, _core_past, _down, _early, _harm]:
		store.clear()
	record.clear()
	HealthComponent.acting = null
	HealthComponent.peace = false
	HealthComponent.take_hits()
	_build_due = false
	tick = 0
	_clock = 0
	_view_tick = -1.0
	_answered = -1
	_late = 0
	_heard_msec = Time.get_ticks_msec()
	corrections = 0


## Seconds since the host was last heard. 0 for the host.
func silence() -> float:
	return 0.0 if not running or Net.is_host() else (Time.get_ticks_msec() - _heard_msec) / 1000.0


func remove_player(id: int) -> void:
	var player: Player = players.get(id)
	if player and Net.is_host():
		rules.on_gone(id, player.motor.data.position)
	players.erase(id)
	for store: Dictionary in [_clients, _past, _looks, _builds, _down, _early, _harm]:
		store.erase(id)
	_untold.erase(id)
	if player and player != local:
		NetState.peer_of.erase(player.get_instance_id())
		player.queue_free()
	NetState.instance_of.erase(id)
	_fallen.erase(id)


func _physics_process(_delta: float) -> void:
	if not running or not is_instance_valid(local):
		return
	HealthComponent.peace = rules.is_peaceful()
	for id: int in players:
		players[id].health.team = Net.team_of(id)
	if rules.mode == MatchRules.Mode.BOMB:
		local.may_change_build = rules.over or rules.bomb.may_change_weapons()
	if Net.is_host():
		_host_tick()
	else:
		_client_tick()


func _process(_delta: float) -> void:
	if not running:
		return
	# Heads turn smoothly between ticks.
	var share := Engine.get_physics_interpolation_fraction()
	for id: int in _looks:
		var look: Array = _looks[id]
		var before: Vector2 = look[0]
		var now: Vector2 = look[1]
		players[id].input.yaw = lerp_angle(before.x, now.x, share)
		players[id].input.pitch = lerpf(before.y, now.y, share)


# --- Players ---

func _register(id: int, player: Player) -> void:
	players[id] = player
	NetState.peer_of[player.get_instance_id()] = id
	NetState.instance_of[id] = player.get_instance_id()
	player.set_physics_process(false)
	player.health.authority = Net.is_host()
	if rules.mode == MatchRules.Mode.BOMB:
		player.set_slow_pace(true)
		player.can_use = func() -> bool: return rules.bomb.use_of(id, player) != BombRun.Use.NONE
	# The last step of Gun Game has to be swung, so blocking only stops things.
	player.weapons.returns_blocked = not rules.gives_weapons()
	if Net.is_host():
		_past[id] = {}
		player.health.damaged.connect(_note_harm.bind(id))
		player.health.died.connect(_on_died.bind(id))
		player.weapons.core_thrown.connect(rules.on_thrown.bind(id))
		player.abilities.core_hooked.connect(func() -> void: rules.on_hooked(id, player.abilities.data.harpoon_position))
		for i: int in EVENTS.size():
			var sender: Object = player.get(EVENTS[i][0])
			sender.connect(EVENTS[i][1], func(a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null) -> void:
				_on_event(id, i, _given([a, b, c, d])))
	elif id == local_id:
		player.weapons.core_thrown.connect(rules.guess_throw.bind(id))
		player.abilities.core_hooked.connect(rules.guess_haul.bind(player))
		# The host does not send your own actions back.
		for i: int in EVENTS.size():
			var sender: Object = player.get(EVENTS[i][0])
			sender.connect(EVENTS[i][1], func(a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null) -> void:
				if not _repeating:
					record.keep_event(tick + 1, [id, i, NetState.pack_event(_given([a, b, c, d]))]))


static func _given(arguments: Array) -> Array:
	return arguments.filter(func(value: Variant) -> bool: return value != null)


func _add_player(id: int) -> void:
	var player := PLAYER.instantiate() as Player
	player.name = "Player%d" % id
	RemotePlayer.dress(player, id)
	player.position = Vector3(0, -50, 0)
	local.get_parent().add_child(player)
	player.input.set_process_unhandled_input(false)
	_looks[id] = [Vector2.ZERO, Vector2.ZERO]
	_register(id, player)
	if _builds.has(id):
		player.show_build(AvatarBuild.from_wire(_builds[id]))


func _spawn_point(for_id: int) -> Vector3:
	var team := Net.team_of(for_id)
	var at_home := rules.mode in [MatchRules.Mode.FLAGS, MatchRules.Mode.CORE, MatchRules.Mode.BEDLAM, MatchRules.Mode.BREACH]
	var spots := points.home_spawns(team) if at_home else points.spawns
	if rules.mode == MatchRules.Mode.BOMB:
		spots = points.home_spawns(1 if rules.bomb.is_attacker(for_id) else 2)
	if rules.ticks_to_wait() > 0 or rules.mode == MatchRules.Mode.BOMB:
		# Everyone starts at once, so each gets a place of their own.
		var side := players.keys().filter(func(id: int) -> bool: return Net.team_of(id) == team)
		side.sort()
		return spots[side.find(for_id) % spots.size()]
	if rules.mode == MatchRules.Mode.HILL:
		spots = spots.filter(func(spot: Vector3) -> bool:
			return MovementMotor.flatten(spot - rules.hill_place()).length() > SPAWN_OFF_HILL)
	var best := spots[0]
	var best_distance := -1.0
	for spot: Vector3 in spots:
		var nearest := 1000.0
		for id: int in players:
			if id != for_id and players[id].health.is_alive() and (team == 0 or Net.team_of(id) != team):
				nearest = minf(nearest, spot.distance_to(players[id].motor.data.position))
		if nearest > best_distance:
			best = spot
			best_distance = nearest
	return best


## Starts again at the new home.
func changed_side(id: int) -> void:
	if players.has(id):
		rules.on_gone(id, players[id].motor.data.position)
		_bring_in(id)


## At once, or in the next round of Bomb defusal.
func _bring_in(id: int) -> void:
	_place_at_spawn(id)
	if not rules.comes_back():
		_down[id] = UNTIL_NEXT_ROUND
		players[id].health.current = 0.0
		players[id].collision_layer = 0


func _place_at_spawn(id: int) -> void:
	var player := players[id]
	_down.erase(id)
	rules.arm(id, player)
	player.respawn_at(_spawn_point(id))
	player.collision_layer = 2
	if rules.balls() or rules.mode in [MatchRules.Mode.BOMB, MatchRules.Mode.BREACH]:
		player.motor.data.held_ticks = rules.ticks_to_wait()
	_past[id].clear()
	_harm.erase(id)
	# Face the middle of the map.
	var to_middle := -player.global_position
	var yaw := atan2(-to_middle.x, -to_middle.z)
	if id == local_id:
		_face(yaw)
	else:
		_looks[id] = [Vector2(yaw, 0), Vector2(yaw, 0)]
		_face.rpc_id(id, yaw)


@rpc("authority", "call_remote", "reliable")
func _face(yaw: float) -> void:
	if local:
		local.input.yaw = yaw
		local.input.pitch = 0.0
		respawned.emit()


# --- Host ---

@rpc("any_peer", "call_remote", "reliable")
func _ready_to_play(build: Variant = null) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not Net.is_host():
		return
	if running:
		_let_in(id, build)
	elif Net.roster.has(id):
		_early[id] = build  # This computer is still loading.


func _let_in(id: int, build: Variant) -> void:
	if Net.roster.has(id) and not players.has(id):
		# Before their first command, so an Avatar never starts with the wrong moves.
		_builds[id] = _clean_build(id, build)
		_add_player(id)
		_clients[id] = ClientInput.new()
		_clients[id].heard = tick
		_told.clear()  # So that the new one hears it all.
		_bring_in(id)
		for other: int in _builds:
			if other != id:
				_receive_build.rpc_id(id, other, _builds[other])
		_untold.append(id)


## Someone changed their Avatar, starting with this command. Waits in line with
## their commands, so both computers change at the same moment. At most one is
## used per command, however many are sent.
@rpc("any_peer", "call_remote", "reliable")
func _change_build(first_command: Variant, build: Variant) -> void:
	var client: ClientInput = _clients.get(multiplayer.get_remote_sender_id())
	if client == null or not first_command is int or not AvatarBuild.is_wire(build):
		return
	client.builds.append([first_command, build])
	if client.builds.size() > MOST_BUILDS:
		client.builds.pop_front()


func _clean_build(id: int, build: Variant) -> PackedFloat32Array:
	return AbilityShop.fit(AvatarBuild.from_wire(build if AvatarBuild.is_wire(build) else PackedFloat32Array()), Net.earned_by(id)).to_wire()


## The newest build that is due by this command.
func _use_build_for(id: int, client: ClientInput, command: int) -> void:
	if rules.mode == MatchRules.Mode.BOMB and not rules.over and not rules.bomb.may_change_weapons(1.0):
		return  # It stays in line until the next round.
	var due: Variant = null
	while not client.builds.is_empty() and client.builds[0][0] <= command:
		due = client.builds.pop_front()[1]
	if due == null:
		return
	var build := AbilityShop.fit(AvatarBuild.from_wire(due), Net.earned_by(id))
	_builds[id] = build.to_wire()
	players[id].use_build(build)
	if not _untold.has(id):
		_untold.append(id)


func _tell_builds() -> void:
	if tick % BUILDS_EVERY != 0:
		return
	for id: int in _untold:
		for other: int in _clients:
			if other != id:
				_receive_build.rpc_id(other, id, _builds[id])
	_untold.clear()


@rpc("any_peer", "call_remote", "unreliable")
func _receive_commands(bytes: PackedByteArray) -> void:
	var client: ClientInput = _clients.get(multiplayer.get_remote_sender_id())
	# The last byte says which match this is for.
	if (client == null or bytes.size() % NetState.COMMAND_SIZE != 1 or bytes.size() > NetState.COMMAND_SIZE * 32
			or bytes[-1] != Net.round_number):
		return
	client.heard = tick
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = bytes
	for i: int in bytes.size() / NetState.COMMAND_SIZE:
		var sent := NetState.read_command(buffer)
		if sent.is_empty():
			continue
		var number := (sent[0] as InputCommand).tick
		if number > client.last_tick:
			client.queue[number] = sent
	while client.queue.size() > QUEUE_TOO_LONG:
		client.last_tick = client.queue.keys().min()
		client.queue.erase(client.last_tick)


func _host_tick() -> void:
	tick += 1
	var started := Time.get_ticks_usec()
	for id: int in _clients:
		_check_away(id, _clients[id])
		_run_client(id, _clients[id])
	if _build_due:
		_build_due = false
		_builds[local_id] = local.build.to_wire()
		if not _untold.has(local_id):
			_untold.append(local_id)
	_tell_builds()
	_set_acting(local_id)
	_acting_view = tick
	local.simulate_tick(local.input.sample(local.current_tick))
	_set_acting(0)
	_burn()
	_tell_damage()
	rules.host_tick(players)
	_core_past[tick] = rules.places_to_grapple()
	_core_past.erase(tick - MOST_REWIND - 2)
	_tell_rules()
	for id: int in players:
		var player := players[id]
		if player.health.is_alive() and player.global_position.y < FALL_LIMIT:
			player.health.apply_damage(10000.0)
		_past[id][tick] = [player.motor.data.position, player.motor.data.body_height, player.motor.data.look_yaw]
		_past[id].erase(tick - MOST_REWIND - 2)
	_bring_back()
	_send_snapshots()
	tick_usec = Time.get_ticks_usec() - started


## Fires go on by the host's clock, whatever the one who burns or the one who lit
## it does. A kill counts for the latter, if they are still in the game.
func _burn() -> void:
	for id: int in players:
		var by := players[id].health.burner()
		_set_acting(NetState.peer_of.get(by.get_parent().get_instance_id(), 0) if by else 0)
		players[id].health.burn_tick()
	_set_acting(0)


## Each attacker hears how much harm they did, and nobody else.
func _tell_damage() -> void:
	for hit: Array in HealthComponent.take_hits():
		for id: int in players:
			if players[id].health == hit[0]:
				players[id].weapons.damage_dealt.emit(hit[2], hit[3], hit[4], NetState.peer_of.get(hit[1].get_parent().get_instance_id(), 0))


func _set_acting(id: int) -> void:
	_acting = id
	HealthComponent.acting = players[id].health if id else null
	if id:
		players[id].abilities.core_at = _core_to_grapple(players[id], rules.places_to_grapple(), players[id].input.yaw, players[id].input.pitch)


## Only sent when it changed, which is about once a second.
func _tell_rules() -> void:
	var now := rules.pack()
	if now != _told:
		_told = now.duplicate(true)
		_receive_rules.rpc(now, Net.round_number)


@rpc("authority", "call_remote", "reliable")
func _receive_rules(state: Array, number: int) -> void:
	if running and number == Net.round_number:
		rules.follow(state)


## Nobody should be an easy target because their Wi-Fi went away.
func _check_away(id: int, client: ClientInput) -> void:
	if tick - client.heard == Ticks.from_seconds(Net.SILENCE_AT_MOST / 1000.0):
		Net.drop_silent.call_deferred(id)
	var silent := tick - client.heard > Ticks.from_seconds(AWAY_AFTER)
	if silent == client.away:
		return
	client.away = silent
	if silent:
		players[id].health.current = 0.0
		players[id].collision_layer = 0
		if not rules.comes_back():
			rules.on_gone(id, players[id].motor.data.position)
	else:
		_bring_in(id)


func _run_client(id: int, client: ClientInput) -> void:
	var player := players[id]
	var before := player.global_position
	var recoil := player.weapons.data.recoil
	var aim := player.weapons.data.aim
	# By the clock, not per tick: after this computer froze, everybody's commands
	# from that time are still waiting. A little extra lets a backlog drain.
	var now := Time.get_ticks_usec()
	client.credit = minf(client.credit + (now - client.credit_usec) * Ticks.RATE * 1.05 / 1000000.0, MOST_CREDIT)
	client.credit_usec = now
	client.target = maxf(QUEUE_START, client.target - 0.002)
	var extra := client.queue.size() - client.target
	if extra >= 0.0:
		client.flowing = true
	var runs := 1 if extra <= 3.0 else 2 if extra <= 8.0 else 4
	var look: Array = _looks[id]
	look[0] = look[1]
	for i: int in runs:
		if client.queue.is_empty():
			if client.flowing:
				client.target = minf(client.target + 1.0, QUEUE_MOST)
			client.flowing = false
		if not client.flowing or client.credit < 1.0:
			break
		var number: int = client.queue.keys().min()
		var sent: Array = client.queue[number]
		client.queue.erase(number)
		client.last_tick = number
		client.credit -= 1.0
		var command: InputCommand = sent[0]
		_set_acting(id)
		_acting_view = sent[1]
		_use_build_for(id, client, number)
		_rewind(id, sent[1])
		player.abilities.core_at = _core_to_grapple(player, _core_seen_at(sent[1]), command.yaw, command.pitch)
		player.simulate_tick(command)
		_undo_rewind(id)
		look[1] = Vector2(command.yaw, command.pitch)
	_set_acting(0)
	player.previous_position = before
	player.previous_recoil = recoil
	player.previous_aim = aim
	if before.distance_to(player.global_position) > 8.0:
		player.previous_position = player.global_position


## Puts everyone else where this player saw them.
func _rewind(shooter: int, view_tick: float) -> void:
	var at := clampf(view_tick, tick - MOST_REWIND, tick - 1)
	var early := floori(at)
	for id: int in players:
		if id == shooter or not players[id].health.is_alive():
			continue
		var a: Array = _past[id].get(early, [])
		var b: Array = _past[id].get(early + 1, a)
		if a.is_empty():
			a = b
		if not a.is_empty():
			players[id].motor.place_now((a[0] as Vector3).lerp(b[0], at - early), a[1],
					lerp_angle(a[2], b[2], at - early))


## The ball that the grapple of this player would take: the one closest to where
## they look, or to where their harpoon flies.
static func _core_to_grapple(player: Player, places: PackedVector3Array, yaw: float, pitch: float) -> Vector3:
	if places.size() < 2:
		return places[0] if places else Vector3.INF
	var from := player.motor.eye_position()
	var way := Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3.FORWARD
	if player.abilities.data.harpoon == AbilityData.Harpoon.FLYING:
		from = player.abilities.data.harpoon_position
		way = player.abilities.data.harpoon_direction
	var best := Vector3.INF
	var closest := INF
	for place: Vector3 in places:
		if not place.is_finite():
			continue
		var off := place.distance_to(from + way * maxf(0.0, (place - from).dot(way)))
		if AbilityHolder.ball_range > 0.0:
			# Here only a close one counts, and the one you look at most directly.
			off = way.angle_to(place - from) + (0.0 if place.distance_to(from) <= AbilityHolder.ball_range else 100.0)
		if off < closest:
			closest = off
			best = place
	return best


## Where a client saw the balls, worked out as CoreRun.follow() does.
func _core_seen_at(view_tick: float) -> PackedVector3Array:
	var at := clampf(view_tick, tick - MOST_REWIND, tick - 1)
	var early := floori(at)
	var before: PackedVector3Array = _core_past.get(early, PackedVector3Array())
	var after: PackedVector3Array = _core_past.get(early + 1, before)
	var seen := before.duplicate()
	for i: int in mini(before.size(), after.size()):
		if before[i].is_finite() and after[i].is_finite() and before[i].distance_to(after[i]) < CoreRun.JUMP:
			seen[i] = before[i].lerp(after[i], at - early)
	return seen


func _undo_rewind(shooter: int) -> void:
	for id: int in players:
		if id != shooter:
			var data := players[id].motor.data
			players[id].motor.place_now(data.position, data.body_height, data.look_yaw)


## Something thrown by this player hit someone, long after they threw it.
func hit_by(thrower: int, victim: HealthComponent, damage: float) -> void:
	_acting = thrower if players.has(thrower) else 0
	_acting_view = tick
	var dealt := victim.apply_damage(damage)
	if _acting and dealt > 0.0:
		_outbox.append([_acting, HIT_CONFIRMED, [not victim.is_alive(), false], false])
		if _acting == local_id:
			local.weapons.hit_confirmed.emit(not victim.is_alive(), false)
	_acting = 0


func _note_harm(amount: float, victim: int) -> void:
	var attacker := HealthComponent.returning if HealthComponent.returning else HealthComponent.acting
	for id: int in players:
		if players[id].health == attacker and id != victim:
			var harm: Array = _harm.get_or_add(victim, [])
			while not harm.is_empty() and _is_old(harm[0]):
				harm.pop_front()
			harm.append([id, amount, tick])


func _is_old(harm: Array) -> bool:
	return tick - int(harm[2]) > Ticks.from_seconds(rules.tuning.assist_time)


## Everyone but the killer who hurt this one enough lately.
func _helpers(victim: int, killer: int) -> Array[int]:
	var sums: Dictionary[int, float] = {}
	for harm: Array in _harm.get(victim, []):
		if not _is_old(harm):
			sums[harm[0]] = sums.get(harm[0], 0.0) + harm[1]
	var found: Array[int] = []
	for id: int in sums:
		var is_friend := Net.team_of(id) > 0 and Net.team_of(id) == Net.team_of(victim)
		if id != killer and not is_friend and sums[id] >= rules.tuning.assist_harm:
			found.append(id)
	return found


func _on_died(id: int) -> void:
	if _fallen.has(id):
		return
	_fallen.append(id)
	rules.on_gone(id, players[id].motor.data.position)
	var killer := _acting
	for other: int in players:
		if players[other].weapons.returning_bullet:
			killer = other
	if killer != id and players.has(killer) and rules.tuning.replay_time > 0.0:
		_down[id] = Ticks.from_seconds(rules.tuning.replay_time)
		players[id].collision_layer = 0
		var lag := roundi(clampf(tick - _acting_view, 0.0, MOST_REWIND)) if killer == _acting else 0
		var bullet := players[id].health.killed_by_bullet.duplicate()
		if bullet:
			bullet.append(players[id].health.died_at)
		if id == local_id:
			_hear_death.call_deferred(killer, tick, lag, bullet, Net.round_number)
		else:
			_hear_death.rpc_id(id, killer, tick, lag, bullet, Net.round_number)
	if not rules.comes_back():
		_down[id] = UNTIL_NEXT_ROUND
		players[id].collision_layer = 0
	var helpers: Array[int] = [] if rules.over else _helpers(id, killer)
	Net.count_kill.call_deferred(killer, id, players[id].health.killed_with, players[id].health.killed_by_head, helpers,
			players[id].health.killed_by_blade, players[id].health.killed_by_no_scope)


@rpc("authority", "call_remote", "reliable")
func _hear_death(killer: int, at_tick: int, lag: int, bullet: PackedVector3Array, number: int) -> void:
	if running and number == Net.round_number:
		killed.emit(killer, at_tick, lag, bullet)


## Host only. Tells the killer, and nobody else, what their bullet did.
func show_bullet_kill(killer: int, victim: int, won: bool) -> void:
	if not players.has(killer) or not players.has(victim) or killer == victim:
		return
	var health := players[victim].health
	if health.killed_by_bullet.is_empty():
		return
	var from := health.killed_by_bullet[0]
	var to := health.killed_by_bullet[1]
	if killer == local_id:
		_hear_bullet_kill(victim, from, to, health.died_at, won, Net.round_number)
	else:
		_hear_bullet_kill.rpc_id(killer, victim, from, to, health.died_at, won, Net.round_number)


@rpc("authority", "call_remote", "reliable")
func _hear_bullet_kill(victim: int, from: Vector3, to: Vector3, at: Vector3, won: bool, number: int) -> void:
	if not running or number != Net.round_number or victim == local_id or not players.has(victim):
		return
	bullet_kill.emit(players[victim].get_node(^"Body") as RemoteBody, from, to, at, won)


## The bomb goes off. Walls do not help, only being far away does.
func _blow_up(at: Vector3) -> void:
	var reach := rules.tuning.bomb_blast
	HealthComponent.cause = &"bomb"
	for id: int in players.keys():
		var health := players[id].health
		var share := 1.0 - clampf(inverse_lerp(reach.x, reach.y, players[id].motor.data.position.distance_to(at)), 0.0, 1.0)
		health.apply_damage(health.maximum * share)
	HealthComponent.cause = &""


## Core Run, Bomb defusal and Breach: everyone goes home and waits for the start.
func _kick_off() -> void:
	for id: int in players:
		if not _clients.has(id) or not _clients[id].away:
			_place_at_spawn(id)


## Whoever fell is back at once, far from the others. Whoever was killed watches
## that first, see DeathReplay.
func _bring_back() -> void:
	for id: int in _fallen:
		if _down.has(id):
			_put_away(players[id])
		else:
			_place_at_spawn(id)
	_fallen.clear()
	for id: int in _down.keys():
		_down[id] -= 1
		if _down[id] > 0:
			continue
		_down.erase(id)
		if not _clients.has(id) or not _clients[id].away:
			_place_at_spawn(id)


## What a dead player had in the air is gone, as it would be after respawning.
func _put_away(player: Player) -> void:
	player.weapons.data.projectiles.clear()
	player.abilities.data.satchel_stage = Satchel.Stage.NONE
	player.abilities.data.harpoon = AbilityData.Harpoon.STOWED


## Keeps what just happened, for the players who did not see it themselves.
func _on_event(owner_id: int, event: int, arguments: Array) -> void:
	if not running:
		return
	# Your own actions were already shown on your screen. The harm they did was not.
	var expected := _acting == owner_id and event not in [MELEE_HIT, HIT_CONFIRMED, BOLA_CAUGHT]
	_outbox.append([owner_id, event, NetState.pack_event(arguments), expected])
	record.keep_event(tick, _outbox[-1])
	if _acting == owner_id:
		var harm := _harm_of(arguments)
		if harm > 0:
			_outbox.append([owner_id, HIT_CONFIRMED, [harm == 2, _hit_a_head(arguments[0])], false])


## 0 for none, 1 if it hurt someone, 2 if it killed.
static func _harm_of(arguments: Array) -> int:
	if arguments.is_empty():
		return 0
	if arguments[0] is ShotResult or arguments[0] is ProjectileHit:
		return 0 if arguments[0].damage <= 0.0 else 2 if arguments[0].killed else 1
	if arguments[0] is Array:
		return (arguments[0] as Array).map(func(shot: ShotResult) -> int: return _harm_of([shot])).max()
	if arguments.size() == 3:  # A satchel or a ground pound: where, hurt, killed.
		return 0 if not arguments[1] else 2 if arguments[2] else 1
	return 0


static func _hit_a_head(argument: Variant) -> bool:
	if argument is Array:
		return (argument as Array).any(_hit_a_head)
	return (argument is ShotResult or argument is ProjectileHit) and argument.headshot


func _send_snapshots() -> void:
	if players.size() < 2:
		_outbox.clear()
		return
	var everyone := {}
	for id: int in players:
		everyone[id] = _describe(id)
	record.keep_state(tick, everyone)
	if _clients.is_empty():
		_outbox.clear()
		return
	# The same for everybody, so it is only packed once.
	var snapshot := _squeeze([tick, everyone, Net.round_number, rules.pack_balls()])
	for id: int in _clients:
		var player := players[id]
		_send(id, &"_receive_snapshot", snapshot)
		_send(id, &"_receive_own", _squeeze([_clients[id].last_tick, NetState.save(player),
				player.health.current, Net.round_number, player.health.burn_ticks]))
		var news := _outbox.filter(func(one: Array) -> bool:
			if one[0] == id:
				return not one[3]
			return one[1] not in [HIT_CONFIRMED, DAMAGE_DEALT, BOLA_CAUGHT])
		if not news.is_empty():
			_receive_events.rpc_id(id, var_to_bytes([tick, news, Net.round_number]))
	_outbox.clear()


func _describe(id: int) -> Array:
	var player := players[id]
	var look := Vector2(player.input.yaw, player.input.pitch) if id == local_id else (_looks[id][1] as Vector2)
	var values: Array = [look, player.health.current, player.health.burn_ticks]
	for part: Array in SHOWN:
		var data: Object = player.get(part[0]).data
		for name: StringName in part[1]:
			var value: Variant = data.get(name)
			if value is Vector3 and _is_left_over(player, name):
				value = Vector3.ZERO
			values.append(NetState._to_wire(name, value))
	return values


## Where things were the last time they were used. Nobody draws those, and
## zeros take no room in the packet.
static func _is_left_over(player: Player, name: StringName) -> bool:
	match name:
		&"satchel_position", &"satchel_velocity", &"satchel_normal":
			return player.abilities.data.satchel_stage == Satchel.Stage.NONE
		&"harpoon_position", &"harpoon_direction", &"grapple_point":
			return player.abilities.data.harpoon == AbilityData.Harpoon.STOWED
		&"mantle_to":
			return player.motor.data.state != MovementMotor.StateId.MANTLE
	return false


# --- Clients ---

## Another player's Avatar.
@rpc("authority", "call_remote", "reliable")
func _receive_build(id: int, build: PackedFloat32Array) -> void:
	if not running or id == local_id:
		return
	_builds[id] = build
	if players.has(id):
		players[id].show_build(AvatarBuild.from_wire(build))


@rpc("authority", "call_remote", "unreliable")
func _receive_snapshot(bytes: PackedByteArray) -> void:
	if not running:
		return
	var sent := _unsqueeze(bytes)
	if sent[2] != Net.round_number:
		return
	var number: int = sent[0]
	_heard_msec = Time.get_ticks_msec()
	# If all of them are late, the host froze and its clock is behind now.
	_late = _late + 1 if not _offsets.is_empty() and number - _clock < _offsets.max() - 12 else 0
	if _late >= 5:
		_offsets.clear()
		_late = 0
	_offsets.append(number - _clock)
	if _offsets.size() > 90:
		_offsets.pop_front()
	if _snapshots.any(func(one: Dictionary) -> bool: return one.tick == number):
		return
	record.keep_state(number, sent[1])
	_snapshots.append({"tick": number, "players": sent[1], "core": sent[3]})
	_snapshots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.tick < b.tick)
	if number > tick:
		tick = number


## Only for this player: how the host sees them after their last command.
@rpc("authority", "call_remote", "unreliable")
func _receive_own(bytes: PackedByteArray) -> void:
	if not running:
		return
	var own := _unsqueeze(bytes)
	if own[3] == Net.round_number and own[0] >= _answered:
		_answered = own[0]
		_newest_own = own


@rpc("authority", "call_remote", "reliable")
func _receive_events(bytes: PackedByteArray) -> void:
	if not running:
		return
	var sent: Array = bytes_to_var(bytes)
	if sent[2] != Net.round_number:
		return
	for event: Array in sent[1]:
		record.keep_event(sent[0], event)
		if event[0] == local_id:
			_repeating = true
			_replay_event(event)
			_repeating = false
		else:
			_waiting_events.append([sent[0], event])


func _replay_event(event: Array) -> void:
	var player: Player = players.get(event[0])
	if player:
		act_out(player, event)


## Lets a player's signals tell again what happened, for everything that is seen
## and heard of it.
static func act_out(player: Player, event: Array) -> void:
	var source: Object = player.get(EVENTS[event[1]][0])
	var name: StringName = EVENTS[event[1]][1]
	source.callv(&"emit_signal", [name] + NetState.unpack_event(event[2]))


func _client_tick() -> void:
	HealthComponent.acting = local.health
	_clock += 1
	if _snapshots.is_empty():
		# The host may still have been loading when this was first sent.
		if _clock % Ticks.RATE == 0:
			_ready_to_play.rpc_id(1, local.build.to_wire())
		return
	if not _newest_own.is_empty():
		_correct(_newest_own)
		_newest_own = []
	_advance_view()
	_show_others()
	if rules.mode == MatchRules.Mode.BOMB:
		rules.bomb.client_tick()
	while not _waiting_events.is_empty() and _waiting_events[0][0] <= _view_tick + 1.0:
		_replay_event(_waiting_events.pop_front()[1])
	# Whatever you did while the connection is out would be taken back later.
	if silence() > PLAY_ON_FOR:
		local.previous_position = local.global_position
		return
	if _build_due:
		_build_due = false
		_change_build.rpc_id(1, local.current_tick, local.build.to_wire())
	var command := NetState.as_sent(local.input.sample(local.current_tick))
	local.abilities.core_at = _core_to_grapple(local, rules.places_to_grapple(), command.yaw, command.pitch)
	_commands.append([command, _view_tick, local.abilities.core_at])
	if _commands.size() > MOST_UNANSWERED:
		_commands.pop_front()
	local.simulate_tick(command)
	_predicted[command.tick] = NetState.save(local)
	_send_commands()


func _send_commands() -> void:
	var buffer := StreamPeerBuffer.new()
	for i: int in range(maxi(0, _commands.size() - COMMANDS_PER_PACKET), _commands.size()):
		NetState.write_command(buffer, _commands[i][0], _commands[i][1])
	buffer.put_u8(Net.round_number)
	_send(1, &"_receive_commands", buffer.data_array)


## The host's word on your own player. If it differs from what was predicted for
## the same command, start from there and run the newer commands again.
func _correct(own: Array) -> void:
	var done: int = own[0]
	while not _commands.is_empty() and (_commands[0][0] as InputCommand).tick <= done:
		_commands.pop_front()
	var guess: Array = _predicted.get(done, [])
	for number: int in _predicted.keys():
		if number <= done:
			_predicted.erase(number)
	var was_alive := local.health.is_alive()
	local.health.follow(own[2])
	local.health.follow_burn(own[4])
	local.collision_layer = 2 if local.health.is_alive() else 0
	if was_alive == local.health.is_alive() and not guess.is_empty() and NetState.same(guess, own[1]):
		return
	corrections += 1
	var before := local.global_position
	local.weapons.set_block_signals(true)
	local.abilities.set_block_signals(true)
	NetState.restore(local, own[1])
	local.previous_position = local.global_position
	local.current_tick = done + 1
	for sent: Array in _commands:
		local.abilities.core_at = sent[2]
		local.simulate_tick(sent[0])
		_predicted[(sent[0] as InputCommand).tick] = NetState.save(local)
	local.weapons.set_block_signals(false)
	local.abilities.set_block_signals(false)
	var error := before - local.global_position
	local.view_error = Vector3.ZERO if error.length() > JUMP_DISTANCE else local.view_error + error


## Others are shown a little in the past, just enough to cover uneven arrival.
func _advance_view() -> void:
	var newest: int = _offsets.max()
	var uneven := newest - int(_offsets.min())
	var delay := clampf(LEAST_DELAY + uneven, LEAST_DELAY, MOST_DELAY)
	var wanted := _clock + newest - delay
	if _view_tick < 0.0 or absf(wanted - _view_tick) > 20.0:
		_view_tick = wanted
	else:
		_view_tick += 1.0 + clampf((wanted - _view_tick) * 0.05, -0.15, 0.15)
	while _snapshots.size() > 2 and _snapshots[1].tick <= _view_tick:
		_snapshots.pop_front()


func _show_others() -> void:
	var early := _snapshots[0]
	var late := _snapshots[1] if _snapshots.size() > 1 else early
	var share := 0.0
	if late.tick > early.tick:
		share = clampf((_view_tick - early.tick) / float(late.tick - early.tick), 0.0, 1.0)
	for id: int in players.keys():
		if id != local_id and not Net.roster.has(id):
			remove_player(id)
	for id: int in early.players:
		if id == local_id or not Net.roster.has(id):
			continue
		if not players.has(id):
			_add_player(id)
		_show(id, early.players[id], (late.players as Dictionary).get(id, early.players[id]), share)
	if early.core:
		rules.follow_balls(early.core, late.core, share, local_id)


func _show(id: int, a: Array, b: Array, share: float) -> void:
	var player := players[id]
	pose(player, _looks[id], a, b, share)
	player.collision_layer = 2 if player.health.is_alive() else 0


## Puts a player between two states from _describe(). look is where they looked,
## as [before, now].
static func pose(player: Player, look: Array, a: Array, b: Array, share: float) -> void:
	look[0] = look[1]
	look[1] = Vector2(lerp_angle(a[0].x, b[0].x, share), lerpf(a[0].y, b[0].y, share))
	var old_projectiles := {}
	for one: ProjectileData in player.weapons.data.projectiles:
		old_projectiles[one.id] = one.position
	player.previous_aim = player.weapons.data.aim
	var i := 3
	for part: Array in SHOWN:
		var data: Object = player.get(part[0]).data
		for name: StringName in part[1]:
			NetState._from_wire(data, name, a[i])
			i += 1
	player.follow_loadout()
	for one: ProjectileData in player.weapons.data.projectiles:
		one.previous_position = old_projectiles.get(one.id, one.previous_position)
	player.previous_recoil = player.weapons.data.recoil
	var from: Vector3 = a[3]
	var to: Vector3 = b[3]
	var at := from.lerp(to, share) if from.distance_to(to) < 8.0 else from
	player.previous_position = player.global_position if player.global_position.distance_to(at) < 8.0 else at
	player.motor.data.position = at
	player.motor.place_now(at, player.motor.data.body_height, player.motor.data.look_yaw)
	player.health.follow(a[1])
	player.health.follow_burn(a[2])


# --- Sending ---

static func _squeeze(value: Array) -> PackedByteArray:
	var bytes := var_to_bytes(value)
	var packet := PackedByteArray([0, 0, 0, 0])
	packet.encode_u32(0, bytes.size())
	packet.append_array(bytes.compress(FileAccess.COMPRESSION_ZSTD))
	return packet


static func _unsqueeze(packet: PackedByteArray) -> Array:
	var length := mini(packet.decode_u32(0), MOST_BYTES)
	return bytes_to_var(packet.slice(4).decompress(length, FileAccess.COMPRESSION_ZSTD))


func _send(to: int, method: StringName, bytes: PackedByteArray) -> void:
	largest_packet = maxi(largest_packet, bytes.size())
	if fake_loss > 0.0 and randf() < fake_loss:
		return
	if fake_delay.y > 0.0:
		await get_tree().create_timer(randf_range(fake_delay.x, fake_delay.y)).timeout
		if not running or (to != 1 and not _clients.has(to)):
			return
	rpc_id(to, method, bytes)
