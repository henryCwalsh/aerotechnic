extends Node
## Hosting, joining and who is in the game. Available everywhere as "Net".
## The match itself runs in the Match child, see net_match.gd.

signal roster_changed
## Something the player should read, such as why joining failed.
signal notice(text: String)
signal kill(killer: String, victim: String)

enum Mode { OFFLINE, HOST, JOINING, CLIENT }

## Raise this when the network messages change, so old copies are turned away.
const PROTOCOL: int = 4
const PORT: int = 47800
const PORTS_TO_TRY: int = 6
const MAX_PLAYERS: int = 8
const MAP: String = "res://world/arena.tscn"
const SETTINGS: String = "user://multiplayer.cfg"

var mode: Mode = Mode.OFFLINE
## Peer id to {name, color, kills, deaths}. The host is always 1.
var roster: Dictionary[int, Dictionary] = {}
var player_name: String = ""
var port: int = PORT
var last_notice: String = ""
## False while the start screen is up.
var started: bool = false
## Whether hosting also answers players who are looking for games.
var announce: bool = true

var match_: NetMatch
var finder: NetFinder


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	match_ = NetMatch.new()
	match_.name = "Match"
	add_child(match_)
	finder = NetFinder.new()
	finder.name = "Finder"
	finder.describe = func() -> Dictionary:
		return {"name": player_name, "players": roster.size(), "limit": MAX_PLAYERS, "port": port, "protocol": PROTOCOL}
	add_child(finder)
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	player_name = clean_name(saved.get_value("player", "name", "Player %d" % randi_range(10, 99)))
	# Clients only ever talk to the host.
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(_notice_silence)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(func() -> void: _hello.rpc_id(1, player_name, PROTOCOL))
	multiplayer.connection_failed.connect(func() -> void:
		leave("Could not reach that game. Check that both computers are on the same Wi-Fi."))
	multiplayer.server_disconnected.connect(func() -> void: leave("The host closed the game."))


## Closing the window says goodbye, so the others do not have to wait.
func _exit_tree() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()


## Drops someone who crashed or lost Wi-Fi after 5 to 10 seconds, not 30.
func _notice_silence(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and (id == 1 or multiplayer.is_server()):
		peer.get_peer(id).set_timeout(32, 5000, 10000)


func is_online() -> bool:
	return mode == Mode.HOST or mode == Mode.CLIENT


func is_host() -> bool:
	return mode == Mode.HOST


func set_player_name(new_name: String) -> void:
	player_name = clean_name(new_name)
	var saved := ConfigFile.new()
	saved.set_value("player", "name", player_name)
	saved.save(SETTINGS)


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
	mode = Mode.JOINING
	_tell("Joining…")
	# Give up sooner than the default, which feels like a hang.
	get_tree().create_timer(6.0).timeout.connect(func() -> void:
		if mode == Mode.JOINING and multiplayer.multiplayer_peer == peer:
			leave("Could not reach that game. Check that both computers are on the same Wi-Fi."))
	return true


## Back to playing alone.
func leave(reason: String = "") -> void:
	var was_playing := is_online()
	_close()
	if was_playing:
		started = false
	_tell(reason)
	if was_playing:
		_open_map()


func name_of(id: int) -> String:
	return roster[id].name if roster.has(id) else "Someone"


## Host only. killer is 0 for a fall.
func count_kill(killer: int, victim: int) -> void:
	if roster.has(victim):
		roster[victim].deaths += 1
	if roster.has(killer) and killer != victim:
		roster[killer].kills += 1
	_share_roster()
	_show_kill.rpc(name_of(killer) if killer and killer != victim else "", name_of(victim))


func _close() -> void:
	match_.end()
	finder.stop()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = Mode.OFFLINE
	roster = {}
	roster_changed.emit()


func _open_map() -> void:
	get_tree().change_scene_to_file.call_deferred(MAP)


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
	return {"name": unique, "color": color, "kills": 0, "deaths": 0}


func _on_peer_left(id: int) -> void:
	if mode == Mode.HOST and roster.erase(id):
		match_.remove_player(id)
		_share_roster()


func _share_roster() -> void:
	_set_roster.rpc(roster)
	roster_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _hello(wanted_name: String, protocol: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if mode != Mode.HOST or roster.has(id):
		return
	if protocol != PROTOCOL or roster.size() >= MAX_PLAYERS:
		_refuse.rpc_id(id, "That game is full." if protocol == PROTOCOL
				else "You have different versions of the game. Update both copies.")
		return
	roster[id] = _new_entry(clean_name(wanted_name))
	_welcome.rpc_id(id)
	_share_roster()


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	leave.call_deferred(reason)


@rpc("authority", "call_remote", "reliable")
func _welcome() -> void:
	mode = Mode.CLIENT
	started = true
	_tell("")
	_open_map()


@rpc("authority", "call_remote", "reliable")
func _set_roster(new_roster: Dictionary) -> void:
	roster.assign(new_roster)
	roster_changed.emit()


@rpc("authority", "call_local", "reliable")
func _show_kill(killer: String, victim: String) -> void:
	kill.emit(killer, victim)
