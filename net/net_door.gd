class_name NetDoor
extends Node
## Lets friends on other networks in. Asks the router to pass one port on to
## this computer (UPnP) while a game is hosted online, and takes that back after.
## Talking to a router is slow, so it happens beside the game.

signal changed

enum Status { SHUT, OPENING, OPEN, FAILED }

const PORTS_TO_TRY: int = 6
## In seconds. If the game crashes, the router shuts the port by itself.
const LEASE: int = 4 * 3600
const RENEW_AFTER: float = 1.5 * 3600.0

var status: Status = Status.SHUT
## What friends type to join. Only while OPEN.
var address: String = ""
## Why it failed, for the player.
var problem: String = ""
## Tests put a pretend router here.
var make_router: Callable = func() -> Object: return UPNP.new()

var _port: int = 0
## Goes up with every open and shut, so late answers can be recognised.
var _turn: int = 0
var _tasks: Array[int] = []
var _lock: Mutex = Mutex.new()
## Ports that are open right now, as [router, outside port]. Behind _lock.
var _opened: Array[Array] = []
var _renew_in: float = 0.0


func open(port: int) -> void:
	shut()
	_port = port
	status = Status.OPENING
	_run(_open_port.bind(_turn, port, 0))
	changed.emit()


func shut() -> void:
	_turn += 1
	address = ""
	problem = ""
	if status == Status.SHUT:
		return
	status = Status.SHUT
	_run(_shut_ports)
	changed.emit()


func _process(delta: float) -> void:
	for task: int in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_tasks.erase(task)
	if status == Status.OPEN:
		_renew_in -= delta
		if _renew_in <= 0.0:
			_renew_in = RENEW_AFTER
			_run(_open_port.bind(_turn, _port, address.get_slice(":", 1).to_int()))


## The port must not stay open after the game is closed.
func _exit_tree() -> void:
	_turn += 1
	for task: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()
	_shut_ports()


func _run(work: Callable) -> void:
	_tasks.append(WorkerThreadPool.add_task(work))


# --- Beside the game ---

## again is the outside port to ask for once more, or 0 to look for a free one.
func _open_port(turn: int, port: int, again: int) -> void:
	var router: Object = make_router.call()
	var found: int = router.discover(3000, 2, "InternetGatewayDevice")
	var gateway: Object = router.get_gateway() if found == UPNP.UPNP_RESULT_SUCCESS and router.get_device_count() > 0 else null
	if gateway == null or not gateway.is_valid_gateway():
		_finish.call_deferred(turn, "", "Your router did not answer. UPnP may be turned off in its settings.")
		return
	var outside: String = router.query_external_address()
	if outside.is_empty():
		_finish.call_deferred(turn, "", "Your router did not say what its address on the internet is.")
		return
	if not is_public(outside):
		_finish.call_deferred(turn, "", "Your internet provider shares one address between several homes, so nobody can reach this computer directly. Let a friend host instead.")
		return
	for i: int in PORTS_TO_TRY:
		var wanted := again if again else port + i
		if _ask_for(router, wanted, port):
			_lock.lock()
			_opened = _opened.filter(func(one: Array) -> bool: return one[1] != wanted)
			_opened.append([router, wanted])
			var late := turn != _turn
			_lock.unlock()
			if late:
				_shut_ports()  # The game ended in the meantime.
			else:
				_finish.call_deferred(turn, "%s:%d" % [outside, wanted], "")
			return
	_finish.call_deferred(turn, "", "Your router refused to open a port.")


## Some routers only know ports that stay open until they are shut.
func _ask_for(router: Object, outside_port: int, port: int) -> bool:
	for seconds: int in [LEASE, 0]:
		if router.add_port_mapping(outside_port, port, "Aerotechnic", "UDP", seconds) == UPNP.UPNP_RESULT_SUCCESS:
			return true
	return false


func _shut_ports() -> void:
	_lock.lock()
	var ports := _opened
	_opened = []
	_lock.unlock()
	for one: Array in ports:
		(one[0] as Object).call(&"delete_port_mapping", one[1], "UDP")


func _finish(turn: int, found: String, trouble: String) -> void:
	if turn != _turn:
		return
	if status == Status.OPEN and trouble:
		return  # Renewing can fail for a moment. The port is still open.
	address = found
	problem = trouble
	status = Status.FAILED if trouble else Status.OPEN
	_renew_in = RENEW_AFTER
	changed.emit()


## False for addresses that only exist inside a home or a provider's network.
static func is_public(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ip.count(".") != 3:
		return false
	var a := ip.get_slice(".", 0).to_int()
	var b := ip.get_slice(".", 1).to_int()
	return not (a in [0, 10, 127] or a >= 224 or (a == 192 and b == 168) or (a == 169 and b == 254)
			or (a == 172 and b >= 16 and b <= 31) or (a == 100 and b >= 64 and b <= 127))


## Splits "address:port", as pasted by a player. Empty if it makes no sense.
static func read_address(text: String, usual_port: int) -> Array:
	var clean := text.strip_edges().trim_prefix("http://").trim_prefix("https://").trim_suffix("/")
	var port := usual_port
	if clean.count(":") == 1:
		var number := clean.get_slice(":", 1)
		if not number.is_valid_int() or number.to_int() < 1 or number.to_int() > 65535:
			return []
		port = number.to_int()
		clean = clean.get_slice(":", 0)
	return [] if clean.is_empty() or clean.contains(" ") else [clean, port]
