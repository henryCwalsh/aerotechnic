class_name KillFeed
extends Control
## Who killed whom, at the top right, with the weapon between the names. Your
## own kills are black on white. Alone it shows the targets. Only reads the
## simulation. Without a player it is a preview.
## The silhouettes come from art/weapon_icons.gd. What has none is a line
## drawing, see LINES.

const TIME: float = 5.0
const FADE: float = 0.6
const SLIDE: float = 0.14
const MOST: int = 5
const ROW: Vector2 = Vector2(0, 27)
const GAP: float = 6.0
const MARGIN: Vector2 = Vector2(28, 26)
const LETTERS: int = 16
const ICON: Vector2 = Vector2(62, 19)
const ICONS: Dictionary[String, Texture2D] = {
	"gun": preload("res://ui/weapon_icons/gun.png"), "sword": preload("res://ui/weapon_icons/sword.png"),
	"sniper": preload("res://ui/weapon_icons/sniper.png"), "shotgun": preload("res://ui/weapon_icons/shotgun.png"),
	"deagle": preload("res://ui/weapon_icons/deagle.png"),
	"grimoire": preload("res://ui/weapon_icons/grimoire.png"),
	"railgun": preload("res://ui/weapon_icons/railgun.png"),
	"uzis": preload("res://ui/weapon_icons/uzis.png"),
	"shuriken": preload("res://ui/weapon_icons/shuriken.png"),
	"golden": preload("res://ui/weapon_icons/golden.png"),
	"bola": preload("res://ui/weapon_icons/bola.png"),
	"dagger": preload("res://ui/weapon_icons/dagger.png"),
}
## In a square from -1 to 1. Down is positive.
const LINES: Dictionary[String, Array] = {
	"satchel": AbilityBar.ICONS["Satchel"],
	"pound": AbilityBar.ICONS["Pound"],
	"bludger": [[Vector2(0.95, 0), Vector2(0.8, 0.45), Vector2(0.45, 0.7), Vector2(0.1, 0.45), Vector2(-0.05, 0), Vector2(0.1, -0.45),
		Vector2(0.45, -0.7), Vector2(0.8, -0.45), Vector2(0.95, 0)], [Vector2(-0.95, -0.4), Vector2(-0.3, -0.4)],
		[Vector2(-0.75, 0), Vector2(-0.35, 0)], [Vector2(-0.95, 0.4), Vector2(-0.3, 0.4)]],
	"bomb": [[Vector2(-0.75, -0.25), Vector2(0.75, -0.25), Vector2(0.75, 0.75), Vector2(-0.75, 0.75), Vector2(-0.75, -0.25)],
		[Vector2(-0.3, 0.25), Vector2(0.3, 0.25)], [Vector2(0.35, -0.25), Vector2(0.35, -0.9), Vector2(0.8, -0.9)]],
	"bow": [[Vector2(-0.3, -0.9), Vector2(0.3, -0.5), Vector2(0.45, 0), Vector2(0.3, 0.5), Vector2(-0.3, 0.9), Vector2(-0.3, -0.9)],
		[Vector2(-0.9, 0), Vector2(0.95, 0)], [Vector2(0.65, -0.25), Vector2(0.95, 0), Vector2(0.65, 0.25)]],
	"launcher": [[Vector2(-0.45, -0.1), Vector2(-0.2, -0.4), Vector2(0.2, -0.4), Vector2(0.45, -0.1), Vector2(0.45, 0.45), Vector2(0.2, 0.8),
		Vector2(-0.2, 0.8), Vector2(-0.45, 0.45), Vector2(-0.45, -0.1)], [Vector2(-0.15, -0.45), Vector2(-0.15, -0.75), Vector2(0.5, -0.75), Vector2(0.65, -0.35)]],
	"fall": [[Vector2(0, -0.85), Vector2(0, 0.35)], [Vector2(-0.4, -0.05), Vector2(0, 0.4), Vector2(0.4, -0.05)], [Vector2(-0.7, 0.8), Vector2(0.7, 0.8)]],
}

## A scope crossed out, in pixels around its middle. It comes after the sniper rifle.
const NO_SCOPE_RADIUS: float = 6.6
const NO_SCOPE: Array[Array] = [[Vector2(-6.6, 0), Vector2(6.6, 0)], [Vector2(0, -6.6), Vector2(0, 6.6)],
	[Vector2(-7.6, 7.6), Vector2(7.6, -7.6)]]
const NO_SCOPE_WIDE: float = 22.0

## Alone, you beat a target.
signal target_fell(target: HealthComponent)

@export var player: Player

## Newest last.
var _rows: Array[Row] = []


class Row:
	extends RefCounted
	## Empty if nobody else did it.
	var killer: String
	var victim: String
	var killer_color: Color
	var victim_color: Color
	var icon: String
	var headshot: bool
	var no_scope: bool
	## You did it, or it happened to you.
	var yours: bool
	var age: float = 0.0


func _ready() -> void:
	if player:
		Net.kill.connect(_on_kill)


func add(killer: String, victim: String, icon: String, headshot: bool, yours: bool,
		killer_color: Color = Color.WHITE, victim_color: Color = Color.WHITE, no_scope: bool = false) -> void:
	var row := Row.new()
	row.killer = killer
	row.victim = victim
	row.icon = icon if ICONS.has(icon) or LINES.has(icon) else "fall"
	row.headshot = headshot
	row.no_scope = no_scope
	row.yours = yours
	row.killer_color = killer_color
	row.victim_color = victim_color
	_rows.append(row)
	if _rows.size() > MOST:
		_rows.pop_front()


func _on_kill(killer: int, victim: int, killed_with: String, headshot: bool, no_scope: bool) -> void:
	add(Net.name_of(killer) if killer else "", Net.name_of(victim), killed_with, headshot,
			killer == Net.match_.local_id, _color_of(killer), _color_of(victim), no_scope)


static func _color_of(id: int) -> Color:
	return Net.color_of(id).lightened(0.45) if id and Net.team_of(id) else Color.WHITE


func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var deaths := HealthComponent.take_deaths()
	if Net.is_online():
		return  # The host tells everyone.
	for death: Array in deaths:
		var victim: HealthComponent = death[1]
		if victim != player.health:
			var weapon := WeaponHolder.Kit.find_key(player.weapons.data.kit) as String
			add("You", "Target", victim.killed_with if victim.killed_with else StringName(weapon.to_lower()), victim.killed_by_head, true,
					Color.WHITE, Color.WHITE, victim.killed_by_no_scope)
			Net.earned_alone += AbilityShop.KILL
			target_fell.emit(victim)
		elif victim.killed_with:
			add("", "You", victim.killed_with, false, false)
		else:
			add("Target", "You", "gun", victim.killed_by_head, false)


func _process(delta: float) -> void:
	for row: Row in _rows:
		row.age += delta
	_rows = _rows.filter(func(row: Row) -> bool: return row.age < TIME)
	queue_redraw()


func _draw() -> void:
	if not GameSettings.is_on(GameSettings.KILL_FEED):
		return
	var zoom := size.y / 900.0 if player else 1.0
	var margin := Vector2(MARGIN.x, maxf(MARGIN.y, Minimap.feed_from)) if player else Vector2(14, 10)
	draw_set_transform(Vector2(size.x, 0.0), 0.0, Vector2.ONE * zoom)
	for i: int in _rows.size():
		_draw_row(_rows[i], Vector2(-margin.x, margin.y + i * (ROW.y + GAP)))


## The corner is the top right one.
func _draw_row(row: Row, corner: Vector2) -> void:
	var font := DamageStyle.clean
	var alpha := minf(1.0, (TIME - row.age) / FADE)
	var left := _width(row.killer)
	var right := _width(row.victim)
	var wide := ICON.x if ICONS.has(row.icon) else ICON.y
	if row.icon in ICONS:
		var picture := ICONS[row.icon].get_size()
		wide = minf(ICON.x, picture.x * ICON.y / picture.y)
	var head := 17.0 if row.headshot else 0.0
	var crossed := NO_SCOPE_WIDE if row.no_scope else 0.0
	var between := (12.0 if left > 0.0 else 0.0)
	var width := 14.0 + left + between + wide + crossed + head + 12.0 + right + 14.0
	corner.x += (1.0 - minf(row.age / SLIDE, 1.0)) * 40.0
	var plate := Rect2(corner - Vector2(width, 0.0), Vector2(width, ROW.y))
	draw_colored_polygon(AbilityBar.slanted(plate, 0.0, 1.0), Color(Color(0.96, 0.96, 0.97) if row.yours else HealthBar.BACK, alpha * 0.9))
	var ink := Color(HealthBar.BACK if row.yours else Color.WHITE, alpha)
	var x := plate.position.x + 14.0
	var line := corner.y + 19.0
	if left > 0.0:
		draw_string(font, Vector2(x, line), row.killer, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, ink if row.yours else Color(row.killer_color, alpha))
	x += left + between
	_draw_icon(row.icon, Rect2(x, corner.y + (ROW.y - ICON.y) * 0.5, wide, ICON.y), ink)
	x += wide
	var gold := Color(Color(0.80, 0.54, 0.05) if row.yours else DamageStyle.HEAD, alpha)
	if row.no_scope:
		_draw_no_scope(Vector2(x + 13.0, corner.y + ROW.y * 0.5), gold)
	x += crossed
	if row.headshot:
		var middle := Vector2(x + 11.0, corner.y + ROW.y * 0.5)
		draw_arc(middle, 4.6, 0.0, TAU, 24, gold, 1.6, true)
		draw_circle(middle, 1.7, gold, true, -1.0, true)
	x += head + 12.0
	draw_string(font, Vector2(x, line), row.victim, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, ink if row.yours else Color(row.victim_color, alpha))


func _draw_icon(icon: String, box: Rect2, color: Color) -> void:
	if ICONS.has(icon):
		var picture := ICONS[icon].get_size()
		var tall := box.size.x * picture.y / picture.x
		draw_texture_rect(ICONS[icon], Rect2(box.position.x, box.get_center().y - tall * 0.5, box.size.x, tall), false, color)
		return
	for strip: Array in LINES[icon]:
		var points := PackedVector2Array()
		for point: Vector2 in strip:
			points.append(box.get_center() + point * ICON.y * 0.5)
		draw_polyline(points, color, 1.8, true)


func _draw_no_scope(middle: Vector2, color: Color) -> void:
	draw_arc(middle, NO_SCOPE_RADIUS, 0.0, TAU, 24, color, 1.6, true)
	for i: int in NO_SCOPE.size():
		# The cross is fine like the one in the scope, the line through it is bold.
		draw_line(middle + NO_SCOPE[i][0], middle + NO_SCOPE[i][1], color, 1.8 if i == 2 else 0.8, true)


static func _width(text: String) -> float:
	return DamageStyle.clean.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x
