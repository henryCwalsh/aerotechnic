class_name DamageNumbers
extends Control
## The damage you do, popping up where it landed: white for the body, gold for
## the head. Quick hits on the same enemy add up in one number, in the color of
## the latest hit. In a game with others the host says how much it was. Only
## reads the simulation.

const BODY: Color = Color(1, 1, 1)
const HEAD: Color = Color(1.0, 0.80, 0.30)
const BODY_SIZE: int = 32
const HEAD_SIZE: int = 40
## Harm within this many seconds of the last is added to the same number.
const ADD_WITHIN: float = 0.5
const TIME: float = 0.95
const POP_TIME: float = 0.14
const FADE_TIME: float = 0.35
const RISE: float = 46.0
## How quickly a number follows an enemy who moved between two hits.
const FOLLOW: float = 14.0
## Numbers right after each other go to different sides.
const SIDES: Array[float] = [18.0, -20.0, 40.0, -44.0, 4.0]
const MOST: int = 24

@export var player: Player

## The lettering, with what to use on computers without the first ones.
static var font: SystemFont = _new_font()

## Oldest first.
var _numbers: Array[Number] = []
var _count: int = 0


class Number:
	extends RefCounted
	var victim: int
	var amount: int = 0
	var headshot: bool
	## Where it is drawn, and where the enemy was last hit.
	var place: Vector3
	var target: Vector3
	var side: float
	var age: float = 0.0
	var since_hit: float = 0.0


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready
	player.weapons.damage_dealt.connect(show_damage)


func show_damage(amount: int, headshot: bool, place: Vector3, victim: int) -> void:
	var at := _numbers.find_custom(func(one: Number) -> bool: return one.victim == victim and one.since_hit <= ADD_WITHIN)
	var number := _numbers[at] if at >= 0 else Number.new()
	number.amount += amount
	number.headshot = headshot
	number.target = place
	number.since_hit = 0.0
	if at >= 0:
		return
	number.victim = victim
	number.place = place
	number.side = SIDES[_count % SIDES.size()]
	_numbers.append(number)
	_count += 1
	if _numbers.size() > MOST:
		_numbers.pop_front()


func _physics_process(_delta: float) -> void:
	if Net.is_online():
		return  # NetMatch does this.
	for hit: Array in HealthComponent.take_hits():
		if hit[0] == null or hit[0] == player.health:
			player.weapons.damage_dealt.emit(hit[2], hit[3], hit[4], (hit[1] as HealthComponent).get_instance_id())


func _process(delta: float) -> void:
	for number: Number in _numbers:
		number.age += delta
		number.since_hit += delta
		number.place = number.place.lerp(number.target, 1.0 - exp(-FOLLOW * delta))
	_numbers = _numbers.filter(func(number: Number) -> bool: return number.since_hit < TIME)
	queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var zoom := size.y / 900.0
	for number: Number in _numbers:
		if camera.is_position_behind(number.place):
			continue
		var text := str(number.amount)
		var up := 1.0 - pow(1.0 - minf(number.age / TIME, 1.0), 3.0)
		var at := camera.unproject_position(number.place) + Vector2(number.side, -14.0 - RISE * up) * zoom
		var pop := lerpf(1.55, 1.0, 1.0 - pow(1.0 - minf(number.since_hit / POP_TIME, 1.0), 2.0))
		var alpha := minf(1.0, (TIME - number.since_hit) / FADE_TIME)
		var letters := HEAD_SIZE if number.headshot else BODY_SIZE
		var half := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x * 0.5
		draw_set_transform(at, 0.0, Vector2.ONE * zoom * pop)
		draw_string_outline(font, Vector2(-half, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 5, Color(0.03, 0.02, 0.01, 0.7 * alpha))
		draw_string(font, Vector2(-half, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(HEAD if number.headshot else BODY, alpha))


static func _new_font() -> SystemFont:
	var made := SystemFont.new()
	made.font_names = PackedStringArray(["Times New Roman", "Times", "Liberation Serif", "Tinos", "DejaVu Serif", "serif"])
	made.font_weight = 700
	return made
