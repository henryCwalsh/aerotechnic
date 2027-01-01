class_name FallingParts
extends Node3D
## A few copies of one small thing that take turns to be thrown: empty cases and
## dropped magazines. Made once, so a shot builds nothing. Only for show.

const GRAVITY: float = 9.8

var _time: float
var _parts: Array[Node3D] = []
var _speeds: Array[Vector3] = []
var _spins: Array[Vector3] = []
var _ages: PackedFloat32Array = []
var _next: int = 0


## like is copied and not kept. seconds is how long each one is seen.
func _init(like: Node3D, count: int, seconds: float) -> void:
	top_level = true
	_time = seconds
	for i: int in count:
		var part := like.duplicate() as Node3D
		part.visible = false
		add_child(part)
		_parts.append(part)
		_speeds.append(Vector3.ZERO)
		_spins.append(Vector3.ZERO)
		_ages.append(seconds)


func throw(from: Transform3D, speed: Vector3, spin: Vector3) -> void:
	_parts[_next].global_transform = from
	_speeds[_next] = speed
	_spins[_next] = spin
	_ages[_next] = 0.0
	_next = (_next + 1) % _parts.size()


func _process(delta: float) -> void:
	for i: int in _parts.size():
		if _ages[i] >= _time:
			continue
		_ages[i] += delta
		_parts[i].visible = _ages[i] < _time
		_speeds[i].y -= GRAVITY * delta
		_parts[i].global_position += _speeds[i] * delta
		var turn := _spins[i].length()
		if turn > 0.0:
			_parts[i].rotate_object_local(_spins[i] / turn, turn * delta)
