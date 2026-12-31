class_name NetFinder
extends Node
## Finds games on the same network. Players looking for one call out to
## everybody, and hosts answer. Nothing leaves the local network.

signal changed

const PORT: int = 47790
const QUESTION: String = "AEROTECHNIC?"
const ANSWER: String = "AEROTECHNIC!"
const ASK_EVERY: float = 1.0
const FORGET_AFTER: float = 3.5

## Where hosts answer. Tests take another one, or they find a real game.
static var port: int = PORT

## Address to {name, players, limit, port, protocol, what}.
var games: Dictionary[String, Dictionary] = {}
## Fills in what a host says about its game.
var describe: Callable

var _socket: PacketPeerUDP
var _hosting: bool = false
var _wait: float = 0.0
var _seen: Dictionary[String, float] = {}


## False if another game on this computer already answers. Joining by address still works.
func answer_as_host() -> bool:
	stop()
	_socket = PacketPeerUDP.new()
	_hosting = true
	if _socket.bind(port) != OK:
		stop()
		return false
	return true


func look() -> void:
	if _socket and not _hosting:
		return
	stop()
	_socket = PacketPeerUDP.new()
	_socket.set_broadcast_enabled(true)
	_socket.bind(0)
	_wait = 0.0


func stop() -> void:
	if _socket:
		_socket.close()
	_socket = null
	_hosting = false
	_seen.clear()
	if not games.is_empty():
		games.clear()
		changed.emit()


func _process(delta: float) -> void:
	if _socket == null:
		return
	while _socket.get_available_packet_count() > 0:
		var text := _socket.get_packet().get_string_from_utf8()
		var from := _socket.get_packet_ip()
		if _hosting:
			if text == QUESTION:
				_socket.set_dest_address(from, _socket.get_packet_port())
				_socket.put_packet((ANSWER + JSON.stringify(describe.call())).to_utf8_buffer())
		elif text.begins_with(ANSWER):
			_add(from, JSON.parse_string(text.trim_prefix(ANSWER)))
	if _hosting:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = ASK_EVERY
		for address: String in _everyone():
			_socket.set_dest_address(address, port)
			_socket.put_packet(QUESTION.to_utf8_buffer())
	for address: String in _seen.keys():
		_seen[address] -= delta
		if _seen[address] <= 0.0:
			_seen.erase(address)
			games.erase(address)
			changed.emit()


func _add(from: String, answer: Variant) -> void:
	if not answer is Dictionary or not (answer as Dictionary).has_all(["name", "players", "limit", "port", "protocol"]):
		return
	var game := {
		"name": str(answer.name).left(24), "players": int(answer.players), "limit": int(answer.limit),
		"port": clampi(int(answer.port), 1, 65535), "protocol": int(answer.protocol),
		"what": str(answer.get("what", "")).left(48)}
	# The same computer can answer on several addresses.
	if from == "127.0.0.1" or from in IP.get_local_addresses():
		from = "127.0.0.1"
	var is_news := not games.has(from) or games[from] != game
	games[from] = game
	_seen[from] = FORGET_AFTER
	if is_news:
		changed.emit()


## Every network this computer is on. The general address only reaches one of them.
static func _everyone() -> Array[String]:
	var all: Array[String] = ["127.0.0.1", "255.255.255.255"]
	for address: String in local_addresses():
		all.append(address.get_slice(".", 0) + "." + address.get_slice(".", 1) + "." + address.get_slice(".", 2) + ".255")
	return all


## This computer's addresses on home networks, the likeliest first.
static func local_addresses() -> Array[String]:
	var found: Array[String] = []
	for start: String in ["192.168.", "10.", "172."]:
		for address: String in IP.get_local_addresses():
			if address.begins_with(start) and address.count(".") == 3 and not found.has(address):
				found.append(address)
	return found
