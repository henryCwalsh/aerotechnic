class_name VisualPreview
extends Control
## Shows the picked crosshair, hit marker, damage numbers and kill feed by
## firing at a target again and again.

const ROUND: float = 3.4
## When it hits, how much and whether it is the head. The last one kills.
const HITS: Array[Array] = [[0.35, 0.5, false], [0.5, 0.5, false], [0.65, 0.5, false], [0.8, 0.5, false],
		[0.95, 1.0, true], [1.4, 1.0, true], [1.55, 1.0, true]]
## How far the bullets can stray, in pixels, at rest and right after a shot.
const SPREAD: Vector2 = Vector2(6, 12)
const PELLET_SPREAD: float = 46.0

var kit: WeaponHolder.Kit = WeaponHolder.Kit.GUN

var _time: float = 0.0
var _hit_age: float = 10.0
var _hit_time: float = HitMarker.TIME
var _headshot: bool = false
var _killed: bool = false
var _numbers: DamageNumbers = DamageNumbers.new()
var _feed: KillFeed = KillFeed.new()


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Control in [_numbers, _feed]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var before := _time
	_time += delta
	_hit_age += delta
	for hit: Array in HITS:
		if before < hit[0] and _time >= hit[0]:
			_hit(hit)
	if _time >= ROUND:
		_time = 0.0
	queue_redraw()


func _hit(hit: Array) -> void:
	_headshot = hit[2]
	_killed = hit == HITS[-1]
	_hit_time = HitMarker.KILL_TIME if _killed else HitMarker.TIME
	_hit_age = 0.0
	var at := size * 0.5 + Vector2(20.0, 6.0)
	_numbers.show_damage(hit[1], hit[2], Vector3(at.x, at.y, 0.0), 1)
	if _killed:
		_feed.add("You", "Target", (WeaponHolder.Kit.find_key(kit) as String).to_lower(), true, true, Color.WHITE, Color.WHITE,
				kit == WeaponHolder.Kit.SNIPER)


func _draw() -> void:
	var horizon := size.y * 0.62
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.60, 0.65, 0.72))
	draw_rect(Rect2(0.0, horizon, size.x, size.y - horizon), Color(0.40, 0.44, 0.50))
	var center := (size * 0.5).round()
	# The target falls with the last hit and is back for the next round.
	if _time < HITS[-1][0] or _time > ROUND - 0.4:
		var color := Color(0.72, 0.42, 0.32).lerp(Color.WHITE, maxf(0.0, 0.7 - _hit_age * 6.0))
		draw_circle(center + Vector2(0, -24), 9.0, color, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([center + Vector2(-15, -12), center + Vector2(15, -12), center + Vector2(10, 52), center + Vector2(-10, 52)]), color)
	var pellets := kit == WeaponHolder.Kit.SHOTGUN
	var spread := PELLET_SPREAD if pellets else lerpf(SPREAD.y, SPREAD.x, minf(1.0, _hit_age / 0.25))
	Crosshair.draw(self, kit, center, spread, Crosshair.picked_color())
	if _hit_age < _hit_time:
		HitMarker.draw(self, center, HitMarker.color_of(_killed, _headshot), _headshot, 1.0 - _hit_age / _hit_time)
