class_name Hud
extends Control
## Crosshair, hit marker, stamina or fuel bar, and a red edge flash when hurt.
## The crosshair gap shows the rifle's real spread. The dot in the rifle's
## sight replaces it while aiming. The shotgun's circle is as wide as its
## pellets spread. The sword has two blade marks that turn red when a slash
## would reach an enemy, and a small ring when the grapple is ready and
## something is in range, yellow for an enemy.

const HIT_MARKER_TIME: float = 0.18
const LINE_LENGTH: float = 7.0
const HURT_TIME: float = 0.35
const IN_REACH: Color = Color(1.0, 0.36, 0.28)
## The edges of the view light up when the speed shot starts to work.
const RUSH_TIME: float = 0.5
const RUSH: Color = Color(1.0, 0.55, 0.12)
## Half of the opening between two of the shotgun's four arcs, in radians.
const ARC_GAP: float = 0.3
## One of the sword's marks from tip to tip, like a short blade. The other is
## the same turned around.
const BLADE_MARK: PackedVector2Array = [Vector2(12.5, 9.0), Vector2(17.2, 1.8), Vector2(20.5, -9.0), Vector2(15.0, -0.2)]
const BAR_SIZE: Vector2 = Vector2(90, 5)
const OUTLINE: Color = Color(0, 0, 0, 0.6)

@export var player: Player

const LAUNCHER_GAP: float = 10.0
const HOPPING: Color = Color(1.0, 0.92, 0.2)
## An Avatar's fastest speed stays readable this long after slowing down.
const BEST_TIME: float = 2.5
const LINES_FROM: float = 13.0
const LINES_FULL: float = 32.0

## Whether an Avatar sees their speed. Changed on the Avatar screen.
static var speedometer: bool = true

var _hit_time_left: float = 0.0
var _hit_color: Color = Color.WHITE
var _hit_head: bool = false
var _gap: float = 4.0
var _hurt_time_left: float = 0.0
## 0 to 1, how much the sword marks show that an enemy is in reach.
var _reach: float = 0.0
var _rush_time_left: float = 0.0
var _enemy_in_reach: bool = false
var _best_speed: float = 0.0
var _best_time_left: float = 0.0


func _ready() -> void:
	speedometer = AvatarBuild.settings().get_value("hud", "speedometer", true) == true
	var scope := ScopeOverlay.new()
	scope.player = player
	add_child(scope)
	if not player.is_node_ready():
		await player.ready
	player.weapons.fired.connect(_on_fired)
	player.weapons.volley_fired.connect(_on_volley_fired)
	player.abilities.satchel_exploded.connect(
			func(_center: Vector3, hurt: bool, killed: bool) -> void: if hurt: _mark_hit(killed))
	player.abilities.pounded.connect(
			func(_center: Vector3, hurt: bool, killed: bool) -> void: if hurt: _mark_hit(killed))
	player.weapons.melee_hit.connect(func(hit: MeleeHit) -> void: _mark_hit(hit.killed))
	player.weapons.projectile_hit.connect(func(hit: ProjectileHit) -> void:
		if hit.damage > 0.0:
			_mark_hit(hit.killed))
	player.weapons.bullet_returned.connect(_on_fired)
	player.weapons.hit_confirmed.connect(_mark_hit)
	player.abilities.speed_shot_started.connect(func() -> void: _rush_time_left = RUSH_TIME)
	player.health.damaged.connect(func(_amount: float) -> void: _hurt_time_left = HURT_TIME)


func _physics_process(_delta: float) -> void:
	if player.motor == null:
		return
	var weapons := player.weapons
	_enemy_in_reach = (weapons.data.kit == WeaponHolder.Kit.SWORD and weapons.data.swap_ticks == 0 and not weapons.is_unarmed()
			and weapons.sword.enemy_in_reach(weapons, player.input.yaw, player.input.pitch))


func _process(delta: float) -> void:
	_hit_time_left = maxf(0.0, _hit_time_left - delta)
	_hurt_time_left = maxf(0.0, _hurt_time_left - delta)
	_rush_time_left = maxf(0.0, _rush_time_left - delta)
	_follow_best_speed(delta)
	_reach = move_toward(_reach, 1.0 if _enemy_in_reach else 0.0, delta / 0.08)
	_gap = lerpf(_gap, _spread_pixels(), 1.0 - exp(-25.0 * delta))
	queue_redraw()


func _draw() -> void:
	var center := (size * 0.5).round()
	var kit := player.weapons.data.kit
	var crosshair := 1.0 - smoothstep(0.35, 0.75, player.weapons.data.aim)
	if player.weapons.is_unarmed():
		_draw_core_aim(center)
	elif crosshair <= 0.0:
		pass
	elif player.weapons.holds_shotgun():
		_draw_pellet_circle(center, crosshair)
	elif player.weapons.holds_gun() or kit == WeaponHolder.Kit.LAUNCHER:
		var gap := LAUNCHER_GAP if kit == WeaponHolder.Kit.LAUNCHER else maxf(3.0, _gap)
		for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var start := center + direction * gap
			_line(start, start + direction * LINE_LENGTH, Color(1, 1, 1, crosshair))
	else:
		draw_circle(center, 3.5, OUTLINE)
		draw_circle(center, 2.0, Color.WHITE)
		if kit == WeaponHolder.Kit.SWORD:
			_draw_blades(center)
			_draw_grapple_ring(center)
		else:
			_draw_bow_ring(center)
	if crosshair < 1.0 and player.weapons.holds_shotgun():
		# On the glass, so you see how wide the pellets go.
		draw_arc(center, _gap, 0.0, TAU, 64, Color(0.02, 0.02, 0.02, 0.85 * (1.0 - crosshair)), 1.6, true)
	if _hit_time_left > 0.0:
		for direction: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			_line(center + direction * 9.0, center + direction * (22.0 if _hit_head else 17.0), _hit_color)
	_draw_bar(center)
	if player.abilities.mobility.free_moves:
		_draw_avatar(center)
	elif player.abilities.mobility.satchels:
		var tuning := player.abilities.blast_tuning
		_draw_speed_lines(center, clampf(inverse_lerp(11.0, tuning.speed_cap(), player.motor.data.velocity.length()), 0.0, 1.0))
		_draw_satchels(center)
	elif player.abilities.speed_boost() > 1.0:
		# Running with the speed shot already shows them.
		_draw_speed_lines(center, clampf(inverse_lerp(7.0, 16.0, player.motor.data.velocity.length()), 0.0, 1.0))
	if _rush_time_left > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(RUSH, 0.35 * _rush_time_left / RUSH_TIME), false, 60.0)
	if _hurt_time_left > 0.0:
		var edge := Color(0.8, 0.1, 0.08, 0.45 * _hurt_time_left / HURT_TIME)
		draw_rect(Rect2(Vector2.ZERO, size), edge, false, 60.0)


## A circle as wide as the core, for whoever has it.
func _draw_core_aim(center: Vector2) -> void:
	draw_circle(center, 3.0, OUTLINE)
	draw_circle(center, 1.7, Color.WHITE)
	if player.weapons.has_core():
		draw_arc(center, 13.0, 0.0, TAU, 48, OUTLINE, 4.0, true)
		draw_arc(center, 13.0, 0.0, TAU, 48, RUSH, 2.0, true)


## Fills while drawing and turns yellow at full power.
func _draw_bow_ring(center: Vector2) -> void:
	var share := player.weapons.bow.draw_share(player.weapons.data)
	if share > 0.0:
		var color := Color(1.0, 0.92, 0.2) if share >= 1.0 else Color.WHITE
		draw_arc(center, 14.0, 0.0, TAU, 48, OUTLINE, 4.5, true)
		draw_arc(center, 14.0, -PI * 0.5, -PI * 0.5 + TAU * share, 48, color, 2.5, true)


## As wide as the pellets really spread, broken at the top, bottom and sides.
func _draw_pellet_circle(center: Vector2, share: float) -> void:
	var dark := Color(OUTLINE, OUTLINE.a * share)
	var light := Color(1, 1, 1, share)
	draw_circle(center, 3.0, dark)
	draw_circle(center, 1.7, light)
	for i: int in 4:
		var from := TAU * i / 4.0 + ARC_GAP
		var to := TAU * (i + 1) / 4.0 - ARC_GAP
		var step := 1.0 / maxf(_gap, 1.0)
		draw_arc(center, _gap, from - step, to + step, 24, dark, 4.5, true)
		draw_arc(center, _gap, from, to, 24, light, 2.2, true)


## Close in a little and turn red when an enemy is in reach.
func _draw_blades(center: Vector2) -> void:
	var color := Color.WHITE.lerp(IN_REACH, _reach)
	for side: float in [1.0, -1.0]:
		var points := PackedVector2Array()
		for point: Vector2 in BLADE_MARK:
			points.append(center + (point - Vector2(2.5 * _reach, 0.0)) * side)
		var edge := points.duplicate()
		edge.append(points[0])
		draw_polyline(edge, OUTLINE, 3.5, true)
		draw_colored_polygon(points, color)
		draw_polyline(edge, color, 1.0, true)


func _draw_grapple_ring(center: Vector2) -> void:
	var abilities := player.abilities
	if not abilities.can_grapple() \
			or abilities.data.grapple_cooldown_ticks > 0 or abilities.data.harpoon != AbilityData.Harpoon.STOWED:
		return
	var target := abilities.find_grapple_target(player.input.yaw, player.input.pitch)
	if target.is_empty():
		return
	draw_arc(center, 8.0, 0.0, TAU, 32, OUTLINE, 3.5, true)
	draw_arc(center, 8.0, 0.0, TAU, 32, Color(1.0, 0.92, 0.2) if target.enemy else Color.WHITE, 2.0, true)


## Stamina with the sword, hover fuel with the gun. Hidden while full.
func _draw_bar(center: Vector2) -> void:
	if not player.abilities.mobility.free_moves and player.weapons.data.kit not in [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SWORD]:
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


func _follow_best_speed(delta: float) -> void:
	if player.motor == null or not player.abilities.mobility.free_moves:
		return
	var speed := MovementMotor.flatten(player.motor.data.velocity).length()
	_best_time_left = maxf(0.0, _best_time_left - delta)
	if speed >= _best_speed or _best_time_left == 0.0:
		_best_speed = speed
	if speed >= _best_speed * 0.9:
		_best_time_left = BEST_TIME


## Speed, bunny hops in a row, and how far a high jump is charged.
func _draw_avatar(center: Vector2) -> void:
	var abilities := player.abilities
	var speed := MovementMotor.flatten(player.motor.data.velocity).length()
	_draw_speed_lines(center, clampf(inverse_lerp(LINES_FROM, LINES_FULL, player.motor.data.velocity.length()), 0.0, 1.0))
	if abilities.mobility.satchels or abilities.data.hops_left > 0:
		_draw_satchels(center)
	var zoom := size.y / 900.0
	if abilities.data.charge_ticks > 0:
		var share := clampf(float(abilities.data.charge_ticks) / maxi(1, Ticks.from_seconds(abilities.avatar_tuning.charge_jump_time)), 0.0, 1.0)
		var bar := Rect2(center + Vector2(-BAR_SIZE.x * 0.5, 46.0), BAR_SIZE)
		draw_rect(bar.grow(2.0), OUTLINE)
		bar.size.x *= share
		draw_rect(bar, HOPPING if share >= 1.0 else Color.WHITE)
	if not speedometer:
		return
	var at := center + Vector2(0.0, 150.0 * zoom)
	_number("%.1f" % speed, at, 26.0 * zoom, Color(1, 1, 1, 0.9))
	if abilities.data.hop_chain > 0:
		_number("x%d" % abilities.data.hop_chain, at + Vector2(58.0, 0.0) * zoom, 22.0 * zoom, HOPPING)
	if _best_speed > speed + 1.0:
		_number("best %.1f" % _best_speed, at + Vector2(0.0, 22.0) * zoom, 15.0 * zoom, Color(1, 1, 1, 0.7 * minf(1.0, _best_time_left)))


## Centered on at.x, with at.y on the baseline.
func _number(text: String, at: Vector2, font_size: float, color: Color) -> void:
	var font := get_theme_default_font()
	var points := maxi(8, roundi(font_size))
	var start := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x * 0.5, 0.0)
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 5, Color(OUTLINE, OUTLINE.a * color.a))
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)


## Streaks at the edge of the view that build with speed, so it reads clearly
## without having to go faster.
func _draw_speed_lines(center: Vector2, strength: float) -> void:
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
	var degrees := player.weapons.gun().spread(player.weapons.data, player.motor)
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
