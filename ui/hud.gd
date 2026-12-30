class_name Hud
extends Control
## Crosshair and hit marker. The crosshair gap shows the rifle's real spread.

const HIT_MARKER_TIME: float = 0.18
const LINE_LENGTH: float = 7.0
const OUTLINE: Color = Color(0, 0, 0, 0.6)

@export var player: Player

var _hit_time_left: float = 0.0
var _hit_color: Color = Color.WHITE
var _gap: float = 4.0


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready
	player.weapons.fired.connect(_on_fired)


func _process(delta: float) -> void:
	_hit_time_left = maxf(0.0, _hit_time_left - delta)
	_gap = lerpf(_gap, _spread_pixels(), 1.0 - exp(-25.0 * delta))
	queue_redraw()


func _draw() -> void:
	var center := (size * 0.5).round()
	if player.weapons.data.kit == WeaponHolder.Kit.GUN:
		for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var start := center + direction * maxf(3.0, _gap)
			_line(start, start + direction * LINE_LENGTH, Color.WHITE)
	else:
		draw_circle(center, 3.5, OUTLINE)
		draw_circle(center, 2.0, Color.WHITE)
	if _hit_time_left > 0.0:
		for direction: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			_line(center + direction * 9.0, center + direction * 17.0, _hit_color)


func _line(from: Vector2, to: Vector2, color: Color) -> void:
	var step := (to - from).normalized()
	draw_line(from - step, to + step, OUTLINE, 4.0)
	draw_line(from, to, color, 2.0)


func _spread_pixels() -> float:
	var degrees := player.weapons.rifle.spread(player.weapons.data, player.motor)
	var half_view := deg_to_rad(get_viewport().get_camera_3d().fov * 0.5)
	return tan(deg_to_rad(degrees)) / tan(half_view) * size.y * 0.5


func _on_fired(shot: ShotResult) -> void:
	if shot.damage > 0.0:
		_hit_time_left = HIT_MARKER_TIME * (1.8 if shot.killed else 1.0)
		_hit_color = Color(1.0, 0.3, 0.25) if shot.killed else Color.WHITE
