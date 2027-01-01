extends Node
## Hosting, joining and who is in the game. Available everywhere as "Net".
## The match itself runs in the Match child, see net_match.gd.

signal roster_changed
## Something the player should read, such as why joining failed.
signal notice(text: String)
signal kill(killer: int, victim: int, killed_with: String, headshot: bool, no_scope: bool)
## Something about the match that everyone should know.
signal news(text: String)

enum Mode { OFFLINE, HOST, JOINING, CLIENT }

## Raise this when the network messages change, so old copies are turned away.
const PROTOCOL: int = 48
const PORT: int = 47800
const PORTS_TO_TRY: int = 6
const MAX_PLAYERS: int = 8
## Wi-Fi often goes quiet for a few seconds, and so does a computer that is
## loading. Only this many milliseconds of silence count as gone.
const SILENCE_ALLOWED: int = 15000
const SILENCE_AT_MOST: int = 20000
## Seconds to keep trying to get back in after losing the host.
const REJOIN_TIME: float = 40.0
const REJOIN_EVERY: float = 4.0
const SETTINGS: String = "user://multiplayer.cfg"

var mode: Mode = Mode.OFFLINE
## Peer id to {name, color, team} and MatchRules.COUNTED. The host is always 1.
var roster: Dictionary[int, Dictionary] = {}
var player_name: String = ""
var port: int = PORT
## What is being played, as numbers in MatchRules.MODES and Maps.ALL.
var game_mode: int = 0:
	set(new_mode):
		game_mode = new_mode
		_set_up_mode()
var map: int = 0
## Number in the "weathers" of the map. 0 on maps without. Only for show.
var weather: int = 0
## Counts the matches, so late packets from the last one can be told apart.
var round_number: int = 0
## What the player chose for the next match they host.
var next_mode: int = 0
var next_map: int = 0
var next_weather: int = 0
var last_notice: String = ""
## Points for the ability shop while playing alone. In a match they are in the roster.
var earned_alone: int = 0
## Everyone has every ability and wall move for free in this game. The host
## chooses it for the next one.
var unlocked: bool = false
var next_unlocked: bool = false
## What the host changed about this match, as MatchOptions takes it.
var options: Dictionary = {}
## The same for the next one, by the key of its mode. Kept for other days too.
var next_options: Dictionary[StringName, Dictionary] = {}
## False while the start screen is up.
var started: bool = false
## Whether hosting also answers players who are looking for games.
var announce: bool = true

## Lost the host in the middle of a game, and trying to get back in.
var rejoining: bool = false

var match_: NetMatch
var finder: NetFinder
var door: NetDoor
var loading: LoadingScreen

var _address: String = ""
var _give_up_at: int = 0
var _sharing: bool = false
## Proves to the host that a returning player is the same one.
var _key: String = Crypto.new().generate_random_bytes(12).hex_encode()
# Host only: who has which key, and the scores of those who dropped out.
var _keys: Dictionary[int, String] = {}
var _gone: Dictionary[String, Dictionary] = {}
## Someone chose their side, so the teams stay how the players made them.
var _teams_chosen: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	match_ = NetMatch.new()
	match_.name = "Match"
	add_child(match_)
	match_.rules.news.connect(func(text: String) -> void: _tell_news.rpc(text))
	match_.rules.finished.connect(_play_next)
	finder = NetFinder.new()
	finder.name = "Finder"
	finder.describe = func() -> Dictionary:
		return {"name": player_name, "players": roster.size(), "limit": MAX_PLAYERS, "port": port, "protocol": PROTOCOL,
				"what": "%s on %s" % [MatchRules.MODES[game_mode].name, Maps.title_of(map, weather)]}
	add_child(finder)
	door = NetDoor.new()
	door.name = "Door"
	add_child(door)
	loading = LoadingScreen.new()
	loading.name = "Loading"
	add_child(loading)
	if not AvatarBuild.is_test():
		add_child(MenuMusic.new())
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	player_name = clean_name(saved.get_value("player", "name", "Player %d" % randi_range(10, 99)))
	# Clients only ever talk to the host.
	(multiplayer as SceneMultiplayer).server_relay = false
	if not AvatarBuild.is_test():
		for key: String in saved.get_section_keys("options") if saved.has_section("options") else PackedStringArray():
			var values: Variant = saved.get_value("options", key)
			if values is Dictionary:
				next_options[StringName(key)] = MatchOptions.clean(StringName(key), values)
	multiplayer.peer_connected.connect(_set_up_link)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(func() -> void: _hello.rpc_id(1, player_name, PROTOCOL, _key))
	multiplayer.connection_failed.connect(func() -> void:
		if not rejoining:
			leave(_unreachable()))
	multiplayer.server_disconnected.connect(_on_host_lost)


## Closing the window says goodbye, so the others do not have to wait.
func _exit_tree() -> void:
	_say_goodbye()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()


func _set_up_link(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and (id == 1 or multiplayer.is_server()):
		var link := peer.get_peer(id)
		link.set_timeout(32, SILENCE_ALLOWED, SILENCE_AT_MOST)
		# By default ENet throws packets away on purpose when Wi-Fi gets uneven.
		link.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)


## Bedlam has no weapons, a grapple for everyone, and only bludgers hurt. The
## builds are made while the next map loads, so this must be known before.
func _set_up_mode() -> void:
	var bedlam := game_mode == MatchRules.Mode.BEDLAM
	var tuning: BedlamTuning = match_.rules.bedlam.tuning
	WeaponHolder.nobody_armed = bedlam
	HealthComponent.only_cause = Bludger.CAUSE if bedlam else &""
	AbilityHolder.ball_range = tuning.ball_range if bedlam else 0.0
	AbilityHolder.ball_aim = tuning.ball_aim if bedlam else 0.0
	AbilityShop.given.clear()
	if bedlam:
		AbilityShop.given.append(&"grapple")


func is_online() -> bool:
	return mode == Mode.HOST or mode == Mode.CLIENT


func is_host() -> bool:
	return mode == Mode.HOST


func set_player_name(new_name: String) -> void:
	player_name = clean_name(new_name)
	var saved := ConfigFile.new()
	saved.load(SETTINGS)  # Keeps the rest.
	saved.set_value("player", "name", player_name)
	saved.save(SETTINGS)


## What a line of MatchOptions is for the next match of this mode.
func next_option(mode_key: StringName, line: Dictionary) -> float:
	return next_options.get(mode_key, {}).get(line.key, MatchOptions.usual(line))


func set_next_option(mode_key: StringName, line: Dictionary, value: float) -> void:
	var values: Dictionary = next_options.get(mode_key, {}).duplicate()
	values[line.key] = value
	next_options[mode_key] = MatchOptions.clean(mode_key, values)


func reset_next_options(mode_key: StringName) -> void:
	next_options.erase(mode_key)
	save_next_options()


func save_next_options() -> void:
	if AvatarBuild.is_test():
		return
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	if saved.has_section("options"):
		saved.erase_section("options")
	for mode_key: StringName in next_options:
		if next_options[mode_key]:
			saved.set_value("options", mode_key, next_options[mode_key])
	saved.save(SETTINGS)


## Before the map opens, because players are made from the changed numbers.
func _use_options(mode_key: StringName, values: Dictionary) -> void:
	options = MatchOptions.clean(mode_key, values)
	MatchOptions.apply(mode_key, options)
	_set_up_mode()  # Some of it is copied from the tuning.


func _next_options_of(a_mode: int) -> Dictionary:
	return next_options.get(MatchRules.key_of(a_mode), {})


static func clean_name(text: String) -> String:
	var clean := text.strip_edges().strip_escapes().left(16)
	return clean if clean else "Player"


func host(first_port: int = PORT) -> bool:
	_close()
	var peer := ENetMultiplayerPeer.new()
	var error := FAILED
	for i: int in PORTS_TO_TRY:
		port = first_port + i
		error = peer.create_server(port, MAX_PLAYERS - 1)
		if error == OK:
			break
	if error != OK:
		_tell("Could not start a game on this computer.")
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	started = true
	_tell("")
	game_mode = next_mode
	next_map = Maps.fitting(next_map, MatchRules.key_of(next_mode))
	map = next_map
	unlocked = next_unlocked
	next_weather = Maps.fitting_weather(map, next_weather)
	weather = next_weather
	_use_options(MatchRules.key_of(game_mode), _next_options_of(game_mode))
	round_number = 0
	_teams_chosen = false
	roster = {1: _new_entry(player_name)}
	if announce:
		finder.answer_as_host()
	_open_map()
	roster_changed.emit()
	return true


func join(address: String, at_port: int = PORT) -> bool:
	_close()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, at_port) != OK:
		_tell("That address does not look right.")
		return false
	multiplayer.multiplayer_peer = peer
	_address = address
	port = at_port
	mode = Mode.JOINING
	_tell("Joining…")
	# Give up sooner than the default, which feels like a hang.
	get_tree().create_timer(6.0).timeout.connect(func() -> void:
		if mode == Mode.JOINING and multiplayer.multiplayer_peer == peer:
			leave(_unreachable()))
	return true


## Hosts for friends on other networks too. See door for how that goes.
func host_online() -> void:
	if is_host() or host():
		door.open(port)


## Back to playing alone.
func leave(reason: String = "") -> void:
	var was_playing := is_online() or rejoining
	_say_goodbye()
	_close()
	if was_playing:
		started = false
	_tell(reason)
	map = 0
	weather = 0
	game_mode = 0
	unlocked = false
	_use_options(MatchOptions.ALONE, {})
	if was_playing:
		_open_map()


## Leaves the start screen without anyone else, on the chosen map.
func play_alone() -> void:
	started = true
	last_notice = ""
	earned_alone = 0
	unlocked = next_unlocked
	var before := options
	_use_options(MatchOptions.ALONE, next_options.get(MatchOptions.ALONE, {}))
	next_weather = Maps.fitting_weather(next_map, next_weather)
	if map != next_map or weather != next_weather or options != before:
		map = next_map
		weather = next_weather
		_open_map()


## Host only. Starts a new match with everyone who is here.
func start_match(new_mode: int, new_map: int, new_weather: int = 0) -> void:
	if not is_host():
		return
	new_map = Maps.fitting(new_map, MatchRules.key_of(new_mode))
	game_mode = new_mode
	map = new_map
	unlocked = next_unlocked
	weather = Maps.fitting_weather(new_map, new_weather)
	next_mode = new_mode
	next_map = new_map
	next_weather = weather
	round_number = (round_number + 1) % 256
	for entry: Dictionary in roster.values():
		for what: String in MatchRules.COUNTED:
			entry[what] = 0
	_gone.clear()
	if not _teams_chosen:
		_even_out_teams()
	_share_roster()
	_new_match.rpc(game_mode, map, round_number, unlocked, MatchOptions.clean(MatchRules.key_of(game_mode), _next_options_of(game_mode)), weather)


## The same mode on the next map, unless the host chose something else meanwhile.
func _play_next() -> void:
	var chosen := next_mode != game_mode or next_map != map or next_weather != weather
	start_match.call_deferred(next_mode, next_map if chosen else Maps.after(map, MatchRules.key_of(next_mode)), next_weather)


## People who left can leave one team short.
func _even_out_teams() -> void:
	while absi(_team_size(1) - _team_size(2)) > 1:
		var larger := 1 if _team_size(1) > _team_size(2) else 2
		var last: Dictionary = roster.values().filter(func(entry: Dictionary) -> bool: return entry.team == larger).back()
		last.team = 3 - larger


## All the points for the ability shop that someone got in this match, or
## AbilityShop.UNLOCKED when nobody needs any.
func earned_by(id: int) -> int:
	if unlocked:
		return AbilityShop.UNLOCKED
	return roster[id].earned if roster.has(id) else 0


## The same for the player of this computer, also alone.
func earned() -> int:
	return earned_by(match_.local_id) if is_online() or unlocked else earned_alone


func _team_size(team: int) -> int:
	return roster.values().filter(func(entry: Dictionary) -> bool: return entry.team == team).size()


## 0 when the mode has no teams.
func team_of(id: int) -> int:
	return roster[id].team if roster.has(id) and MatchRules.MODES[game_mode].teams else 0


func color_of(id: int) -> Color:
	if not roster.has(id):
		return Color.WHITE
	var team := team_of(id)
	return MatchRules.TEAM_COLORS[team] if team else RemotePlayer.COLORS[int(roster[id].color) % RemotePlayer.COLORS.size()]


## The sides of this match say nothing about the next one.
func forget_teams() -> void:
	_teams_chosen = false


## Always allowed, so friends can all be on one side. Only in Outbreak nobody can choose.
func switch_team() -> void:
	if is_host():
		_switch(1)
	elif is_online():
		_ask_to_switch.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _ask_to_switch() -> void:
	_switch(multiplayer.get_remote_sender_id())


func _switch(id: int) -> void:
	if not is_host() or not team_of(id) or match_.rules.extra is OutbreakRules:
		return
	_teams_chosen = true
	roster[id].team = 3 - int(roster[id].team)
	match_.changed_side(id)
	_share_roster()
	match_.rules.news.emit("%s is on the %s team now" % [name_of(id), MatchRules.TEAM_NAMES[roster[id].team].to_lower()])


## Tells the others that this was on purpose, so they do not try to get back in.
func _say_goodbye() -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mode == Mode.HOST and peer and not multiplayer.get_peers().is_empty():
		_goodbye.rpc()
		peer.host.flush()
		OS.delay_msec(100)  # Closing at once would overtake the message.


func _on_host_lost() -> void:
	if mode == Mode.CLIENT:
		rejoining = true
		_give_up_at = Time.get_ticks_msec() + int(REJOIN_TIME * 1000.0)
		match_.end()
		_tell("Connection lost. Getting you back in…")
		_try_to_rejoin.call_deferred()
	elif not rejoining:
		leave("The host closed the game.")


func _try_to_rejoin() -> void:
	if not rejoining:
		return
	if Time.get_ticks_msec() > _give_up_at:
		leave("Lost the connection to the host.")
		return
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	mode = Mode.JOINING
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(_address, port) == OK:
		multiplayer.multiplayer_peer = peer
	get_tree().create_timer(REJOIN_EVERY).timeout.connect(func() -> void:
		if mode == Mode.JOINING and multiplayer.multiplayer_peer == peer:
			_try_to_rejoin())


func name_of(id: int) -> String:
	return roster[id].name if roster.has(id) else "Someone"


## Host only. killer is 0 for a fall. helpers are the others who hurt the victim
## enough for an assist. by_blade: a katana itself did it, not what it sent back.
## no_scope: a sniper rifle did it before its scope was up. Only for the kill feed.
func count_kill(killer: int, victim: int, killed_with: String = "", headshot: bool = false, helpers: Array[int] = [], by_blade: bool = false,
		no_scope: bool = false) -> void:
	if roster.has(victim):
		roster[victim].deaths += 1
	if roster.has(killer) and killer != victim:
		roster[killer].kills += 1
		if not match_.rules.over:
			roster[killer].earned += AbilityShop.KILL
		if team_of(killer) == 0 or team_of(killer) != team_of(victim):
			roster[killer].points += match_.rules.tuning.kill_points
	for helper: int in helpers:
		match_.rules.reward(helper, match_.rules.tuning.assist_points, "assists")
	var was_over := match_.rules.over
	match_.rules.on_kill(killer, victim, killed_with, by_blade)
	match_.show_bullet_kill(killer, victim, match_.rules.over and not was_over)
	_share_roster()
	_show_kill.rpc(killer if killer != victim else 0, victim, killed_with, headshot, no_scope)


func _unreachable() -> String:
	if _address.is_valid_ip_address() and not NetDoor.is_public(_address):
		return "Could not reach that game. Check that both computers are on the same Wi-Fi."
	return "Could not reach that game. Check the address, and that your friend is still hosting online."


func _close() -> void:
	match_.end()
	finder.stop()
	door.shut()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = Mode.OFFLINE
	rejoining = false
	_keys.clear()
	_gone.clear()
	roster = {}
	roster_changed.emit()


func _open_map() -> void:
	earned_alone = 0
	loading.open.call_deferred(Maps.path_of(map), Maps.title_of(map, weather), MatchRules.MODES[game_mode].name if is_online() else "")


## Behind the start screen.
func open_first_map() -> void:
	loading.open(Maps.path_of(map), "Aerotechnic")


func _tell(text: String) -> void:
	last_notice = text
	notice.emit(text)


func _new_entry(wanted: String) -> Dictionary:
	var unique := wanted
	var number := 2
	while roster.values().any(func(entry: Dictionary) -> bool: return entry.name == unique):
		unique = "%s %d" % [wanted, number]
		number += 1
	var color := 0
	while roster.values().any(func(entry: Dictionary) -> bool: return entry.color == color):
		color += 1
	var team := 1 if _team_size(1) <= _team_size(2) else 2
	var entry := {"name": unique, "color": color, "team": team}
	for what: String in MatchRules.COUNTED:
		entry[what] = 0
	return entry


func _on_peer_left(id: int) -> void:
	if mode == Mode.HOST and roster.has(id):
		_gone[_keys.get(id, "")] = roster[id]
		_remove(id)
		_share_roster()


## ENet only looks for a lost connection when it sends something again, and it
## waits longer every time. The host does not wait for that.
func drop_silent(id: int) -> void:
	if mode == Mode.HOST and roster.has(id):
		(multiplayer as SceneMultiplayer).disconnect_peer(id)
		_on_peer_left(id)


func _remove(id: int) -> void:
	roster.erase(id)
	_keys.erase(id)
	match_.remove_player(id)


## Once at the end of this frame, however often it is asked for.
func share_roster_soon() -> void:
	if not _sharing:
		_sharing = true
		_share_roster.call_deferred()


func _share_roster() -> void:
	_sharing = false
	if mode != Mode.HOST:
		return
	_set_roster.rpc(roster)
	roster_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _hello(wanted_name: String, protocol: int, key: String = "") -> void:
	var id := multiplayer.get_remote_sender_id()
	if mode != Mode.HOST or roster.has(id):
		return
	# Someone can be back before the host noticed that they were gone.
	var before: Variant = _keys.find_key(key) if key else null
	if before != null:
		_gone[key] = roster[before]
		_remove(before)
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(before, true)
	if protocol != PROTOCOL or roster.size() >= MAX_PLAYERS:
		_refuse.rpc_id(id, "That game is full." if protocol == PROTOCOL
				else "You have different versions of the game. Update both copies.")
		return
	roster[id] = _new_entry(clean_name(wanted_name))
	_keys[id] = key
	if key and _gone.has(key):
		for what: String in MatchRules.COUNTED:
			roster[id][what] = _gone[key][what]
		if _teams_chosen:
			roster[id].team = _gone[key].team
		_gone.erase(key)
	_welcome.rpc_id(id, game_mode, map, round_number, unlocked, options, weather)
	_share_roster()


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	leave.call_deferred(reason)


@rpc("authority", "call_remote", "reliable")
func _goodbye() -> void:
	leave.call_deferred("The host closed the game.")


@rpc("authority", "call_remote", "reliable")
func _welcome(playing: int, on_map: int, number: int, is_unlocked: bool, changed: Dictionary, in_weather: int) -> void:
	mode = Mode.CLIENT
	unlocked = is_unlocked
	game_mode = playing
	_use_options(MatchRules.key_of(playing), changed)
	map = on_map
	weather = Maps.fitting_weather(map, in_weather)
	round_number = number
	rejoining = false
	started = true
	_tell("")
	_open_map()


@rpc("authority", "call_local", "reliable")
func _new_match(playing: int, on_map: int, number: int, is_unlocked: bool, changed: Dictionary, in_weather: int) -> void:
	match_.end()
	unlocked = is_unlocked
	game_mode = playing
	_use_options(MatchRules.key_of(playing), changed)
	map = on_map
	weather = Maps.fitting_weather(map, in_weather)
	round_number = number
	_open_map()


@rpc("authority", "call_local", "reliable")
func _tell_news(text: String) -> void:
	news.emit(text)


@rpc("authority", "call_remote", "reliable")
func _set_roster(new_roster: Dictionary) -> void:
	roster.assign(new_roster)
	roster_changed.emit()


@rpc("authority", "call_local", "reliable")
func _show_kill(killer: int, victim: int, killed_with: String, headshot: bool, no_scope: bool) -> void:
	kill.emit(killer, victim, killed_with, headshot, no_scope)
