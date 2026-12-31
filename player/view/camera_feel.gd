class_name CameraFeel
extends RefCounted
## Every shake, push and opening of the first-person view in one place.
## PlayerView adds it up once per frame, so it stands still when the view does.
## It rolls and moves the picture but never turns it, because shots go exactly
## where the camera points.
##
## Works the same at any frame rate: everything here is worked out from the time
## that passed, not from frame to frame.

const TUNING: String = "res://tuning/camera.tres"

static var tuning: CameraTuning = load(TUNING)

## 0 to 1.
var trauma: float = 0.0
## Where the eye is moved to, in the world, in metres.
var place: Vector3 = Vector3.ZERO
## In radians.
var roll: float = 0.0
## Added to the field of view, in degrees.
var opened: float = 0.0

var _time: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()
var _push: Vector3 = Vector3.ZERO
var _push_speed: Vector3 = Vector3.ZERO
var _open: float = 0.0
var _open_speed: float = 0.0


func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_noise.frequency = 0.5
	_noise.seed = randi()


## How much of it the player wants, from 0 to 1.
static func wanted() -> float:
	return GameSettings.value(GameSettings.CAMERA_SHAKE) / 100.0


## Adds shake, but never past most.
func shake(amount: float, most: float = 1.0) -> void:
	trauma = maxf(trauma, minf(trauma + maxf(amount, 0.0), most))


## Moves the eye this far along way and lets it come back.
func push(way: Vector3) -> void:
	_push_speed += way * exp(1.0) * _pull()


## Opens the view this many degrees and lets it come back. The strongest of
## several at once counts.
func open(degrees: float) -> void:
	_open_speed = maxf(_open_speed, degrees * exp(1.0) * _pull())


func update(delta: float, share: float) -> void:
	_time += delta
	trauma = maxf(0.0, trauma - tuning.drain * delta)
	var pull := _pull()
	var fade := exp(-pull * delta)
	# A spring that is just stiff enough never to swing past its rest. Exact.
	var pushed := _push_speed + pull * _push
	_push_speed = (_push_speed - pull * pushed * delta) * fade
	_push = (_push + pushed * delta) * fade
	var opening := _open_speed + pull * _open
	_open_speed = (_open_speed - pull * opening * delta) * fade
	_open = (_open + opening * delta) * fade
	if _push.length_squared() < 1e-12 and _push_speed.length_squared() < 1e-9:
		_push = Vector3.ZERO
		_push_speed = Vector3.ZERO
	if absf(_open) < 1e-4 and absf(_open_speed) < 1e-3:
		_open = 0.0
		_open_speed = 0.0
	var much := trauma * trauma
	var at := _time * tuning.pace
	roll = _noise.get_noise_2d(at, 0.0) * much * deg_to_rad(tuning.most_roll_degrees) * share
	place = Vector3(_noise.get_noise_2d(at, 40.0), _noise.get_noise_2d(at, 80.0), _noise.get_noise_2d(at, 120.0)) \
			* much * tuning.most_move
	place = (place + _push.limit_length(tuning.most_push)) * share
	opened = _open * share


static func _pull() -> float:
	return 2.0 * log(2.0) / maxf(tuning.half_life, 0.005)


## Someone's blast at center, as felt by whoever looks at this screen.
static func blast(from: Node, center: Vector3, share: float = 1.0) -> void:
	_from_afar(from, center, tuning.blast * share, tuning.blast_push * share, tuning.blast_view * share)


static func pound(from: Node, center: Vector3) -> void:
	_from_afar(from, center, tuning.pound, tuning.pound_push, tuning.pound_view)


static func _from_afar(from: Node, center: Vector3, amount: float, push_by: float, open_by: float) -> void:
	if not from.is_inside_tree():
		return
	var here := from.get_tree().get_first_node_in_group(&"local_player") as Node3D
	var view := here.get_node_or_null(^"PlayerView") as PlayerView if here else null
	if view == null:
		return
	var away := view.global_position - center
	var near := 1.0 - clampf(away.length() / tuning.blast_reach, 0.0, 1.0)
	if near <= 0.0:
		return
	view.feel.shake(amount * near)
	view.feel.push(away.normalized() * push_by * near)
	view.open(open_by * near)
