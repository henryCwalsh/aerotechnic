class_name DamageNumbers
extends Control
## The damage you do out of 100, popping up where it landed: white for the body, gold for
## the head. Quick hits on the same enemy add up in one number, in the color of
## the latest hit. How they look and how long they add up is picked in the
## settings. In a game with others the host says how much it was. Only reads the
## simulation. Without a player it is a preview, where places are points on it.

const TIME: float = 0.95
const FADE_TIME: float = 0.35
const RISE: float = 46.0
## How quickly a number follows an enemy who moved between two hits.
const FOLLOW: float = 14.0
## Numbers right after each other go to different sides.
const SIDES: Array[float] = [18.0, -20.0, 40.0, -44.0, 4.0]
const MOST: int = 24

@export var player: Player

## Oldest first.
var _numbers: Array[Number] = []
var _count: int = 0


class Number:
	extends RefCounted
	var victim: int
	## In ticks of health.
	var amount: float = 0.0
	var headshot: bool
	## Where it is drawn, and where the enemy was last hit.
	var place: Vector3
	var target: Vector3
	var side: float
	var age: float = 0.0
	var since_hit: float = 0.0


func _ready() -> void:
	if player == null:
		return
	if not player.is_node_ready():
		await player.ready
	player.weapons.damage_dealt.connect(show_damage)


func show_damage(amount: float, headshot: bool, place: Vector3, victim: int) -> void:
	var within := GameSettings.value(GameSettings.DAMAGE_WINDOW) if GameSettings.is_on(GameSettings.DAMAGE_ADDS) else -1.0
	var at := _numbers.find_custom(func(one: Number) -> bool: return one.victim == victim and one.since_hit <= within)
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
	if player == null or Net.is_online():
		return  # NetMatch does this.
	for hit: Array in HealthComponent.take_hits():
		if hit[0] == null or hit[0] == player.health:
			player.weapons.damage_dealt.emit(hit[2], hit[3], hit[4], (hit[1] as HealthComponent).get_instance_id())


func _process(delta: float) -> void:
	var time := _time()
	for number: Number in _numbers:
		number.age += delta
		number.since_hit += delta
		number.place = number.place.lerp(number.target, 1.0 - exp(-FOLLOW * delta))
	_numbers = _numbers.filter(func(number: Number) -> bool: return number.since_hit < time)
	queue_redraw()


## A number stays at least as long as something can still be added to it.
func _time() -> float:
	if not GameSettings.is_on(GameSettings.DAMAGE_ADDS):
		return TIME
	return maxf(TIME, GameSettings.value(GameSettings.DAMAGE_WINDOW) + FADE_TIME)


func _draw() -> void:
	if GameSettings.choice(GameSettings.DAMAGE_STYLE) == DamageStyle.Style.NONE:
		return
	var camera := get_viewport().get_camera_3d() if player else null
	if player and camera == null:
		return
	var style := GameSettings.choice(GameSettings.DAMAGE_STYLE) as DamageStyle.Style
	var zoom := size.y / 900.0 if player else 1.0
	var time := _time()
	for i: int in _numbers.size():
		var number := _numbers[i]
		var at := Vector2(number.place.x, number.place.y)
		if style == DamageStyle.Style.FIXED:
			# The newest is next to the crosshair, older ones below it.
			at = size * 0.5 + Vector2(44.0, 30.0 + 26.0 * (_numbers.size() - 1 - i)) * zoom
		elif camera and camera.is_position_behind(number.place):
			continue
		elif camera:
			at = camera.unproject_position(number.place)
		if style != DamageStyle.Style.FIXED:
			var up := 1.0 - pow(1.0 - minf(number.age / TIME, 1.0), 3.0)
			at += Vector2(number.side, -14.0 - RISE * up) * zoom
		DamageStyle.draw(self, style, number.amount, number.headshot, number.side, number.since_hit, at,
				zoom * GameSettings.value(GameSettings.DAMAGE_SIZE), minf(1.0, (time - number.since_hit) / FADE_TIME))
