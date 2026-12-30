class_name Hud
extends Control
## Crosshair, hit marker, stamina or fuel bar, and a red edge flash when hurt.
## The crosshair gap shows the rifle's real spread. The dot in the rifle's
## sight replaces it while aiming. With the sword, a ring
## close to the dot means the grapple is ready and something is in range, yellow for an enemy.

const HIT_MARKER_TIME: float = 0.18
const LINE_LENGTH: float = 7.0
const HURT_TIME: float = 0.35
## The wider ring fills while the grapple cools down, then flashes.
const COOLDOWN_RADIUS: float = 27.0
const COOLDOWN_COLOR: Color = Color(0.6, 0.88, 1.0)
const READY_FLASH_TIME: float = 0.35
const BAR_SIZE: Vector2 = Vector2(90, 5)
const OUTLINE: Color = Color(0, 0, 0, 0.6)

@export var player: Player

const LAUNCHER_GAP: float = 10.0

var _hit_time_left: float = 0.0
var _hit_color: Color = Color.WHITE
var _hit_head: bool = false
var _gap: float = 4.0
var _hurt_time_left: float = 0.0
var _ready_time_left: float = 0.0


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready
	player.weapons.fired.connect(_on_fired)
	player.weapons.volley_fired.connect(_on_volley_fired)
	player.abilities.satchel_exploded.connect(
			func(_center: Vector3, hurt: bool, killed: bool) -> void: if hurt: _mark_hit(killed))
	player.weapons.melee_hit.connect(func(hit: MeleeHit) -> void: _mark_hit(hit.killed))
	player.weapons.projectile_hit.connect(func(hit: ProjectileHit) -> void:
		if hit.damage > 0.0:
			_mark_hit(hit.killed))
	player.weapons.bullet_returned.connect(_on_fired)
	player.weapons.hit_confirmed.connect(_mark_hit)
	player.abilities.grapple_ready.connect(func() -> void: _ready_time_left = READY_FLASH_TIME)
	player.health.damaged.connect(func(_amount: float) -> void: _hurt_time_left = HURT_TIME)


func _process(delta: float) -> void:
	_hit_time_left = maxf(0.0, _hit_time_left - delta)
	_hurt_time_left = maxf(0.0, _hurt_time_left - delta)
	_ready_time_left = maxf(0.0, _ready_time_left - delta)
	_gap = lerpf(_gap, _spread_pixels(), 1.0 - exp(-25.0 * delta))
	queue_redraw()


func _draw() -> void:
	var center := (size * 0.5).round()
	var kit := player.weapons.data.kit
	var crosshair := 1.0 - smoothstep(0.35, 0.75, player.weapons.data.aim)
	if crosshair <= 0.0:
		pass
	elif kit == WeaponHolder.Kit.GUN or kit == WeaponHolder.Kit.LAUNCHER:
		var gap := maxf(3.0, _gap) if kit == WeaponHolder.Kit.GUN else LAUNCHER_GAP
		for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var start := center + direction * gap
			_line(start, start + direction * LINE_LENGTH, Color(1, 1, 1, crosshair))
	else:
		draw_circle(center, 3.5, OUTLINE)
		draw_circle(center, 2.0, Color.WHITE)
		if kit == WeaponHolder.Kit.SWORD:
			_draw_grapple_cooldown(center)
			_draw_grapple_ring(center)
		else:
			_draw_bow_ring(center)
	if _hit_time_left > 0.0:
		for direction: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			_line(center + direction * 9.0, center + direction * (22.0 if _hit_head else 17.0), _hit_color)
	_draw_bar(center)
	if player.abilities.mobility.satchels:
		_draw_speed_lines(center)
		_draw_satchels(center)
	if _hurt_time_left > 0.0:
		var edge := Color(0.8, 0.1, 0.08, 0.45 * _hurt_time_left / HURT_TIME)
		draw_rect(Rect2(Vector2.ZERO, size), edge, false, 60.0)


## Fills while drawing and turns yellow at full power.
func _draw_bow_ring(center: Vector2) -> void:
	var share := player.weapons.bow.draw_share(player.weapons.data)
	if share > 0.0:
		var color := Color(1.0, 0.92, 0.2) if share >= 1.0 else Color.WHITE
		draw_arc(center, 14.0, 0.0, TAU, 48, OUTLINE, 4.5, true)
		draw_arc(center, 14.0, -PI * 0.5, -PI * 0.5 + TAU * share, 48, color, 2.5, true)


func _draw_grapple_cooldown(center: Vector2) -> void:
	var ticks := player.abilities.data.grapple_cooldown_ticks
	if ticks > 0:
		var total := maxi(1, Ticks.from_seconds(player.abilities.sword_tuning.grapple_cooldown))
		var share := clampf(1.0 - float(ticks) / total, 0.0, 1.0)
		draw_arc(center, COOLDOWN_RADIUS, 0.0, TAU, 64, Color(0, 0, 0, 0.5), 5.0, true)
		if share > 0.0:
			draw_arc(center, COOLDOWN_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * share, 64, COOLDOWN_COLOR, 3.0, true)
	elif _ready_time_left > 0.0:
		var left := _ready_time_left / READY_FLASH_TIME
		var color := COOLDOWN_COLOR.lerp(Color.WHITE, left)
		color.a = left
		draw_arc(center, COOLDOWN_RADIUS + 5.0 * (1.0 - left), 0.0, TAU, 64, color, 2.0 + 3.0 * left, true)


func _draw_grapple_ring(center: Vector2) -> void:
	var abilities := player.abilities
	if not abilities.mobility.grapple or not abilities.has_sword_moves() \
			or abilities.data.grapple_cooldown_ticks > 0 or abilities.data.harpoon != AbilityData.Harpoon.STOWED:
		return
	var target := abilities.find_grapple_target(player.input.yaw, player.input.pitch)
	if target.is_empty():
		return
	draw_arc(center, 8.0, 0.0, TAU, 32, OUTLINE, 3.5, true)
	draw_arc(center, 8.0, 0.0, TAU, 32, Color(1.0, 0.92, 0.2) if target.enemy else Color.WHITE, 2.0, true)


## Stamina with the sword, hover fuel with the gun. Hidden while full.
func _draw_bar(center: Vector2) -> void:
	if player.weapons.data.kit not in [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SWORD]:
		return
	var share := player.abilities.data.fuel / player.abilities.gun_tuning.fuel_time
	var low := share < 0.2
	if player.weapons.data.kit == WeaponHolder.Kit.SWORD:
		share = player.stamina.current / player.stamina.maximum()
		low = (not player.weapons.data.blocking
				and player.stamina.current < player.weapons.sword.tuning.stamina_to_raise)
	elif not player.abilities.mobility.hover:
		return
	if share >= 1.0:
		return
	var bar := Rect2(center + Vector2(-BAR_SIZE.x * 0.5, 34.0), BAR_SIZE)
	draw_rect(bar.grow(2.0), OUTLINE)
	bar.size.x *= share
	draw_rect(bar, Color(0.95, 0.4, 0.3) if low else Color.WHITE)


## Streaks at the edge of the view that build from a run to the speed cap, so
## speed reads clearly without having to go faster.
func _draw_speed_lines(center: Vector2) -> void:
	var speed := player.motor.data.velocity.length()
	var tuning := player.abilities.blast_tuning
	var strength := clampf(inverse_lerp(11.0, tuning.speed_cap(), speed), 0.0, 1.0)
	if strength <= 0.0:
		return
	var step := int(Time.get_ticks_msec() / 45.0)
	for i: int in 26:
		var seed_value := hash(Vector2i(step + i * 7, i))
		var angle := TAU * (i + (seed_value % 100) / 100.0) / 26.0
		var direction := Vector2.from_angle(angle)
		var from := size.length() * (0.30 + 0.12 * ((seed_value / 100) % 100) / 100.0)
		draw_line(center + direction * from, center + direction * (from + size.length() * 0.12 * strength),
				Color(1, 1, 1, 0.38 * strength), 2.0, true)


## A red dot means a satchel is out and waiting to be set off. The marks below
## are the bunny hops left. AbilityBar shows how many satchels there are.
func _draw_satchels(center: Vector2) -> void:
	var data := player.abilities.data
	# Below the crosshair, which grows with the screen.
	var below := size.y * 0.1
	if data.satchel_stage != Satchel.Stage.NONE:
		draw_circle(center + Vector2(0.0, below), 6.5, OUTLINE)
		draw_circle(center + Vector2(0.0, below), 4.5, Color(1.0, 0.3, 0.2))
	for i: int in data.hops_left:
		var at := center + Vector2((i - (data.hops_left - 1) * 0.5) * 18.0, below + 18.0)
		_line(at + Vector2(-5, 3), at + Vector2(0, -3), Color.WHITE)
		_line(at + Vector2(0, -3), at + Vector2(5, 3), Color.WHITE)


func _line(from: Vector2, to: Vector2, color: Color) -> void:
	var step := (to - from).normalized()
	draw_line(from - step, to + step, Color(OUTLINE, OUTLINE.a * color.a), 4.0)
	draw_line(from, to, color, 2.0)


func _spread_pixels() -> float:
	var degrees := player.weapons.rifle.spread(player.weapons.data, player.motor)
	var half_view := deg_to_rad(get_viewport().get_camera_3d().fov * 0.5)
	return tan(deg_to_rad(degrees)) / tan(half_view) * size.y * 0.5


func _on_fired(shot: ShotResult) -> void:
	if shot.damage > 0.0:
		_mark_hit(shot.killed, shot.headshot)


func _on_volley_fired(shots: Array[ShotResult]) -> void:
	if shots.any(func(shot: ShotResult) -> bool: return shot.damage > 0.0):
		_mark_hit(shots.any(func(shot: ShotResult) -> bool: return shot.killed),
				shots.any(func(shot: ShotResult) -> bool: return shot.headshot))


## Red for a kill, gold and longer for the head.
func _mark_hit(killed: bool, headshot: bool = false) -> void:
	_hit_time_left = HIT_MARKER_TIME * (1.8 if killed else 1.0)
	_hit_head = headshot
	_hit_color = Color(1.0, 0.3, 0.25) if killed else Color(1.0, 0.82, 0.25) if headshot else Color.WHITE
