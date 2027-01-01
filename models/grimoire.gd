class_name GrimoireModel
extends Node3D
## Moves the parts of the spell book. Looks only.
##
## The origin is where the open palm carries it: the middle of the outside of the
## spine. The pages face up (+Y), the top of the book points forward (-Z), so the
## reader is behind it (+Z) and above. Tilt the whole node to show more of it.
## FireFrom is a hand's width above the open pages.

## The covers when it is open, up from lying flat. 90 degrees is shut.
const OPEN_LEAN: float = 9.0
const SHUT_LEAN: float = 90.0
## The clasp hangs down when the book is open and lies over the pages when shut.
const CLASP_OPEN: float = -68.0
const CLASP_SHUT: float = 90.0
const PICTURES: int = 6
const PAGE_BEND: float = 0.95

## 0 is shut, 1 is open.
@export_range(0.0, 1.0) var open: float = 1.0:
	set(value):
		open = value
		_place()
## 0 is dark ink, 1 is a blaze.
@export_range(0.0, 1.0) var glow: float = 0.0:
	set(value):
		glow = value
		for part: MeshInstance3D in _burning:
			part.set_instance_shader_parameter(&"glow", glow)

var _spread: int = 0
var _turning: Tween
var _burning: Array[MeshInstance3D] = []

@onready var _left: MeshInstance3D = $CoverLeft
@onready var _right: MeshInstance3D = $CoverRight
@onready var _clasp: MeshInstance3D = $CoverRight/Clasp
@onready var _pile_left: MeshInstance3D = $PagesLeft
@onready var _pile_right: MeshInstance3D = $PagesRight
@onready var _next: MeshInstance3D = $Page1
@onready var _last: MeshInstance3D = $Page2
@onready var _ribbon: MeshInstance3D = $Ribbon


func _ready() -> void:
	_burning = [_left, _right, _pile_left, _pile_right, _next, _last, _ribbon]
	_next.set_instance_shader_parameter(&"lifts", Vector2(1.0, 3.0))
	_last.set_instance_shader_parameter(&"lifts", Vector2(2.0, 1.0))
	_last.set_instance_shader_parameter(&"turn", 1.0)
	_show_spread()
	open = open
	glow = glow


## Turns one page from the right to the left. The book never runs out of pages,
## and turning again before the last page lies flat is fine.
func turn_page(seconds: float = 0.35) -> void:
	if _turning and _turning.is_running():
		_turning.kill()
		_finish_turn()
	_turning = create_tween()
	_turning.tween_method(turn_to, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turning.tween_callback(_finish_turn)


## Puts the next page somewhere between the right (0) and the left (1) by hand.
func turn_to(amount: float) -> void:
	_next.set_instance_shader_parameter(&"turn", amount)
	_next.set_instance_shader_parameter(&"bend", sin(amount * PI) * PAGE_BEND)


## The turned page is now the one on the left, and a new one lies on the right.
func _finish_turn() -> void:
	_spread = (_spread + 1) % (PICTURES / 2)
	_show_spread()
	turn_to(0.0)


func _show_spread() -> void:
	var left := _spread * 2
	_last.set_instance_shader_parameter(&"cells", _cells(left - 1))
	_next.set_instance_shader_parameter(&"cells", _cells(left + 1))
	_pile_right.set_instance_shader_parameter(&"cells", _cells(left + 3))
	_pile_left.set_instance_shader_parameter(&"cells", _cells(left - 3))


## The pictures on the front and the back of one leaf.
func _cells(front: int) -> Vector2:
	return Vector2(posmod(front, PICTURES), posmod(front + 1, PICTURES))


func _place() -> void:
	if not is_node_ready():
		return
	var lean := deg_to_rad(lerpf(SHUT_LEAN, OPEN_LEAN, open))
	_left.rotation.z = -lean
	_right.rotation.z = lean
	_clasp.rotation.z = deg_to_rad(lerpf(CLASP_SHUT, CLASP_OPEN, smoothstep(0.0, 0.7, open)))
	for part: MeshInstance3D in [_pile_left, _pile_right, _next, _last, _ribbon]:
		part.set_instance_shader_parameter(&"lean", lean)
