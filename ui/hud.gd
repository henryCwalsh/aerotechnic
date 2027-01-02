class_name Hud
extends Control
## Crosshair, hit marker, stamina or fuel bar, and a red edge flash when hurt.
## How the crosshair and the hit marker look is picked in the settings, see
## Crosshair and HitMarker. The crosshair gap shows the rifle's real spread, and
## the dot in the rifle's sight replaces it while aiming. The sword's crosshair
## turns red when a slash would reach an enemy. It has a small ring when the
## grapple is ready and something is in range, yellow for an enemy.

const HURT_TIME: float = 0.35
const IN_REACH: Color = Color(1.0, 0.36, 0.28)
## The edges of the view light up when the cigarette heals.
const HEAL_TIME: float = 0.5
const HEALED: Color = Color(0.45, 1.0, 0.55)
## The core in hand.
const RUSH: Color = Color(1.0, 0.86, 0.5)
const BAR_SIZE: Vector2 = Vector2(90, 5)
const OUTLINE: Color = Color(0, 0, 0, 0.6)

@export var player: Player

const HOPPING: Color = Color(1.0, 0.92, 0.2)
## How long "New best" stays, and the least speed that is worth it.
const BEST_TIME: float = 2.0
const BEST_FROM: float = 10.0
## The baseline of the speed, from the top left corner. Below the frames per
## second when those are on.
const SPEED_PLACE: Vector2 = Vector2(28, 50)
const BELOW_FPS: float = 26.0
const SATCHEL: Color = Color(1.0, 0.56, 0.10)
const SATCHEL_DARK: Color = Color(0.80, 0.30, 0.02)
## The Flint-Knock: how long it lights up once it is ready, and half of its arc.
const FLINT_TIME: float = 0.45
const FLINT_ARC: float = 0.75
const LINES_FROM: float = 13.0
const LINES_FULL: float = 32.0

## Whether an Avatar sees their speed. Changed in the settings.
static var speedometer: bool = true

var _hit_time_left: float = 0.0
var _hit_time: float = HitMarker.TIME
var _hit_color: Color = Color.WHITE
var _hit_head: bool = false
var _gap: float = 4.0
var _hurt_time_left: float = 0.0
## 0 to 1, how much the sword marks show that an enemy is in reach.
var _reach: float = 0.0
var _heal_time_left: float = 0.0
var _flint_time_left: float = 0.0
var _flint_waited: bool = false
## False for the replay of a death, which shows someone else's.
var shows_speed: bool = true
var _enemy_in_reach: bool = false
## Of this match: every match loads this again.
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
			_mark_hit(hit.killed, hit.headshot))
	player.weapons.bullet_returned.connect(_on_fired)
	player.weapons.bolt_cast.connect(_on_fired)
	player.weapons.bola_caught.connect(_mark_hit.bind(false))
	player.weapons.hit_confirmed.connect(_mark_hit)
	player.abilities.healed.connect(func() -> void: _heal_time_left = HEAL_TIME)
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
	_heal_time_left = maxf(0.0, _heal_time_left - delta)
	_flint_time_left = maxf(0.0, _flint_time_left - delta)
	var waits := player.weapons.holds_shotgun() and player.weapons.cooling(WeaponHolder.Kit.SHOTGUN) > 0
	if _flint_waited and not waits and player.weapons.holds_shotgun():
		_flint_time_left = FLINT_TIME
	_flint_waited = waits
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
	else:
		var color := Crosshair.picked_color()
		if kit == WeaponHolder.Kit.SWORD:
			color = color.lerp(IN_REACH, _reach)
		Crosshair.draw(self, kit, center, _gap, Color(color, crosshair), _reach)
		if kit == WeaponHolder.Kit.SWORD:
			_draw_grapple_ring(center)
		elif kit == WeaponHolder.Kit.BOW:
			_draw_ring(center, player.weapons.bow.draw_share(player.weapons.data))
	if kit == WeaponHolder.Kit.RAILGUN and not player.weapons.is_unarmed():  # Also while aiming.
		_draw_ring(center, player.weapons.railgun.charge_share(player.weapons.data))
	_draw_core_in_reach(center)
	if player.weapons.holds_shotgun() and not player.weapons.is_unarmed():
		_draw_flint(center)
	if _hit_time_left > 0.0:
		HitMarker.draw(self, center, _hit_color, _hit_head, _hit_time_left / _hit_time)
	_draw_bar(center)
	if player.abilities.mobility.free_moves:
		_draw_avatar(center)
	elif player.abilities.mobility.satchels:
		var tuning := player.abilities.blast_tuning
		_draw_speed_lines(center, clampf(inverse_lerp(11.0, tuning.speed_cap(), player.motor.data.velocity.length()), 0.0, 1.0))
		_draw_satchels(center)
	else:
		# Surfing, ramps and long hops.
		_draw_speed_lines(center, clampf(inverse_lerp(LINES_FROM, LINES_FULL, player.motor.data.velocity.length()), 0.0, 1.0))
	if _heal_time_left > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(HEALED, 0.3 * _heal_time_left / HEAL_TIME), false, 60.0)
	if _hurt_time_left > 0.0 and GameSettings.is_on(GameSettings.HURT_FLASH):
		var edge := Color(0.8, 0.1, 0.08, 0.45 * _hurt_time_left / HURT_TIME)
		draw_rect(Rect2(Vector2.ZERO, size), edge, false, 60.0)


## A circle as wide as the core, for whoever has it.
func _draw_core_aim(center: Vector2) -> void:
	draw_circle(center, 3.0, OUTLINE)
	draw_circle(center, 1.7, Color.WHITE)
	if player.weapons.has_core():
		draw_arc(center, 13.0, 0.0, TAU, 48, OUTLINE, 3.5, true)
		draw_arc(center, 13.0, 0.0, TAU, 48, RUSH, 2.0, true)


## Fills while the bow is drawn or the railgun charges, and turns yellow at full
## power.
func _draw_ring(center: Vector2, share: float) -> void:
	if share > 0.0:
		var color := Color(1.0, 0.92, 0.2) if share >= 1.0 else Color.WHITE
		draw_arc(center, 14.0, 0.0, TAU, 48, OUTLINE, 4.5, true)
		draw_arc(center, 14.0, -PI * 0.5, -PI * 0.5 + TAU * share, 48, color, 2.5, true)


## An arc below the crosshair that fills until the next Flint-Knock, and lights
## up for a moment when it is ready.
func _draw_flint(center: Vector2) -> void:
	var waits := player.weapons.cooling(WeaponHolder.Kit.SHOTGUN)
	if waits == 0 and _flint_time_left <= 0.0:
		return
	var share := 1.0 - float(waits) / maxi(1, Ticks.from_seconds(player.weapons.shotgun_tuning.flint_cooldown))
	var shown := 1.0 if waits else _flint_time_left / FLINT_TIME
	var from := PI * 0.5 + FLINT_ARC
	var radius := _gap + 11.0
	draw_arc(center, radius, from + 0.03, from - FLINT_ARC * 2.0 - 0.03, 32, Color(OUTLINE, OUTLINE.a * shown), 6.0, true)
	draw_arc(center, radius, from, from - FLINT_ARC * 2.0, 32, Color(1, 1, 1, 0.25 * shown), 3.0, true)
	if share > 0.01:
		draw_arc(center, radius, from, from - FLINT_ARC * 2.0 * share, 32, Color(Color.WHITE if waits else AmmoCounter.FLINT, shown), 3.0, true)


func _draw_grapple_ring(center: Vector2) -> void:
	var abilities := player.abilities
	if not abilities.can_grapple() \
			or abilities.data.grapple_cooldown_ticks > 0 or abilities.data.harpoon != AbilityData.Harpoon.STOWED:
		return
	var target := abilities.find_grapple_target(player.input.yaw, player.input.pitch)
	if target.is_empty() or target.has("core"):
		return
	draw_arc(center, 8.0, 0.0, TAU, 32, OUTLINE, 3.5, true)
	draw_arc(center, 8.0, 0.0, TAU, 32, Color(1.0, 0.92, 0.2) if target.enemy else Color.WHITE, 2.0, true)


## The grapple would bring the core, whatever weapon is in hand.
func _draw_core_in_reach(center: Vector2) -> void:
	var abilities := player.abilities
	if AbilityHolder.ball_range > 0.0:
		return  # The ball has brackets instead, see MatchHud.
	if (abilities.core_at.is_finite() and abilities.can_grapple() and abilities.data.grapple_cooldown_ticks == 0
			and abilities.data.harpoon == AbilityData.Harpoon.STOWED
			and abilities.find_grapple_target(player.input.yaw, player.input.pitch).has("core")):
		draw_arc(center, 13.0, 0.0, TAU, 48, OUTLINE, 3.5, true)
		draw_arc(center, 13.0, 0.0, TAU, 48, RUSH, 2.0, true)


## Stamina with the sword, hover fuel with the gun. Hidden while full.
func _draw_bar(center: Vector2) -> void:
	if not player.abilities.moves_with_any_weapon() and player.weapons.data.kit not in [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SWORD]:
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
	_draw_share(bar, share, HealthBar.LOW if low else Color.WHITE)


## A slanted bar like the health bar.
func _draw_share(bar: Rect2, share: float, color: Color) -> void:
	draw_colored_polygon(AbilityBar.slanted(bar, 0.0, 1.0, 2.0), HealthBar.BACK)
	if share > 0.01:
		draw_colored_polygon(AbilityBar.slanted(bar, 0.0, share), color)


func _follow_best_speed(delta: float) -> void:
	if player.motor == null or not player.abilities.mobility.free_moves:
		return
	var speed := MovementMotor.flatten(player.motor.data.velocity).length()
	_best_time_left = maxf(0.0, _best_time_left - delta)
	if speed > _best_speed + 0.05:
		_best_speed = speed
		if speed >= BEST_FROM:
			_best_time_left = BEST_TIME


## The speed in the top left corner, and how far a high jump is charged.
func _draw_avatar(center: Vector2) -> void:
	var abilities := player.abilities
	_draw_speed_lines(center, clampf(inverse_lerp(LINES_FROM, LINES_FULL, player.motor.data.velocity.length()), 0.0, 1.0))
	if abilities.mobility.satchels or abilities.data.hops_left > 0:
		_draw_satchels(center)
	var zoom := size.y / 900.0
	if abilities.data.charge_ticks > 0:
		var share := clampf(float(abilities.data.charge_ticks) / maxi(1, Ticks.from_seconds(abilities.avatar_tuning.charge_jump_time)), 0.0, 1.0)
		var bar := Rect2(center + Vector2(-BAR_SIZE.x * 0.5, 46.0), BAR_SIZE)
		_draw_share(bar, share, HOPPING if share >= 1.0 else Color.WHITE)
	# The debug menu is in the same corner and has the speed too.
	if not speedometer or not shows_speed or GameSettings.is_on(GameSettings.DEBUG_MENU):
		return
	var at := SPEED_PLACE * zoom
	if GameSettings.is_on(GameSettings.SHOW_FPS):
		at.y += BELOW_FPS
	_number("%.1f" % MovementMotor.flatten(player.motor.data.velocity).length(), at, 32.0 * zoom, Color(1, 1, 1, 0.95))
	if _best_time_left > 0.0:
		_number("New best", at + Vector2(72.0, 0.0) * zoom, 18.0 * zoom, Color(HOPPING, minf(1.0, _best_time_left * 2.0)))


## Starts at at.x, with at.y on the baseline.
func _number(text: String, start: Vector2, font_size: float, color: Color) -> void:
	var font := MenuStyle.BOLD
	var points := maxi(8, roundi(font_size))
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 3, Color(0, 0, 0, 0.4 * color.a))
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)


## Streaks at the edge of the view that build with speed, so it reads clearly
## without having to go faster.
func _draw_speed_lines(center: Vector2, strength: float) -> void:
	if strength <= 0.0 or not GameSettings.is_on(GameSettings.SPEED_LINES):
		return
	var step := int(Time.get_ticks_msec() / 45.0)
	for i: int in 26:
		var seed_value := hash(Vector2i(step + i * 7, i))
		var angle := TAU * (i + (seed_value % 100) / 100.0) / 26.0
		var direction := Vector2.from_angle(angle)
		var from := size.length() * (0.30 + 0.12 * ((seed_value / 100) % 100) / 100.0)
		draw_line(center + direction * from, center + direction * (from + size.length() * 0.12 * strength),
				Color(1, 1, 1, 0.38 * strength), 2.0, true)


## The orange button means a satchel is out and waiting to be set off. The marks below
## are the bunny hops left. AbilityBar shows how many satchels there are.
func _draw_satchels(center: Vector2) -> void:
	var data := player.abilities.data
	# Below the crosshair, which grows with the screen.
	var below := size.y * 0.1
	if data.satchel_stage != Satchel.Stage.NONE:
		_draw_button(center + Vector2(0.0, below), size.y / 900.0)
	for i: int in data.hops_left:
		var at := center + Vector2((i - (data.hops_left - 1) * 0.5) * 18.0, below + 18.0)
		Crosshair.line(self, at + Vector2(-5, 3), at + Vector2(0, -3), Color.WHITE)
		Crosshair.line(self, at + Vector2(0, -3), at + Vector2(5, 3), Color.WHITE)


## A glossy round button: lighter towards the top, with a soft shine on it.
func _draw_button(at: Vector2, zoom: float) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * zoom)
	draw_circle(Vector2.ZERO, 9.6, Color(0, 0, 0, 0.45), true, -1.0, true)
	for i: int in 7:
		var share := i / 6.0
		draw_circle(Vector2(0.0, -1.1 * share), 8.0 - 2.6 * share, SATCHEL_DARK.lerp(SATCHEL, sqrt(share)), true, -1.0, true)
	draw_set_transform(at + Vector2(0.0, -3.7) * zoom, 0.0, Vector2(1.0, 0.5) * zoom)
	draw_circle(Vector2.ZERO, 4.4, Color(1.0, 0.93, 0.82, 0.38), true, -1.0, true)
	draw_circle(Vector2(0.0, -0.8), 3.0, Color(1.0, 0.98, 0.94, 0.5), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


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
	_hit_time = HitMarker.KILL_TIME if killed else HitMarker.TIME
	_hit_time_left = _hit_time
	_hit_head = headshot
	_hit_color = HitMarker.color_of(killed, headshot)
