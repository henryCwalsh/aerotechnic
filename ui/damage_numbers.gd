class_name DamageNumbers
extends Control
## The damage you do, popping up where it landed: white for the body, gold for
## the head. In a game with others the host says how much it was. Only reads
## the simulation.

const BODY: Color = Color(1, 1, 1)
const HEAD: Color = Color(1.0, 0.80, 0.30)
const BODY_SIZE: int = 32
const HEAD_SIZE: int = 40
const TIME: float = 0.95
const POP_TIME: float = 0.14
const FADE_TIME: float = 0.35
const RISE: float = 46.0
## Hits right after each other go to different sides.
const SIDES: Array[float] = [18.0, -20.0, 40.0, -44.0, 4.0]
const MOST: int = 24

@export var player: Player

## The lettering, with what to use on computers without the first ones.
static var font: SystemFont = _new_font()

## Oldest first, as [text, headshot, place, age, side].
var _numbers: Array[Array] = []
var _count: int = 0


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready
	player.weapons.damage_dealt.connect(show_damage)


func show_damage(amount: int, headshot: bool, place: Vector3) -> void:
	_numbers.append([str(amount), headshot, place, 0.0, SIDES[_count % SIDES.size()]])
	_count += 1
	if _numbers.size() > MOST:
		_numbers.pop_front()


func _physics_process(_delta: float) -> void:
	if Net.is_online():
		return  # NetMatch does this.
	for hit: Array in HealthComponent.take_hits():
		if hit[0] == null or hit[0] == player.health:
			player.weapons.damage_dealt.emit(hit[2], hit[3], hit[4])


func _process(delta: float) -> void:
	for number: Array in _numbers:
		number[3] += delta
	_numbers = _numbers.filter(func(number: Array) -> bool: return number[3] < TIME)
	queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var zoom := size.y / 900.0
	for number: Array in _numbers:
		var place: Vector3 = number[2]
		if camera.is_position_behind(place):
			continue
		var age: float = number[3]
		var up := 1.0 - pow(1.0 - age / TIME, 3.0)
		var at := camera.unproject_position(place) + Vector2(number[4], -14.0 - RISE * up) * zoom
		var pop := lerpf(1.55, 1.0, 1.0 - pow(1.0 - minf(age / POP_TIME, 1.0), 2.0))
		var alpha := minf(1.0, (TIME - age) / FADE_TIME)
		var letters := HEAD_SIZE if number[1] else BODY_SIZE
		var half := font.get_string_size(number[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x * 0.5
		draw_set_transform(at, 0.0, Vector2.ONE * zoom * pop)
		draw_string_outline(font, Vector2(-half, 0.0), number[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 5, Color(0.03, 0.02, 0.01, 0.7 * alpha))
		draw_string(font, Vector2(-half, 0.0), number[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(HEAD if number[1] else BODY, alpha))


static func _new_font() -> SystemFont:
	var made := SystemFont.new()
	made.font_names = PackedStringArray(["Times New Roman", "Times", "Liberation Serif", "Tinos", "DejaVu Serif", "serif"])
	made.font_weight = 700
	return made
