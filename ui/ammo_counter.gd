class_name AmmoCounter
extends Control
## Rounds left in the gun, bottom right. Shells for the shotgun, a number for
## the others, rounds for the sniper rifle, and a bar while reloading or until
## the next bola. The spark beside the shells is the Flint-Knock. Only reads
## the simulation.

const LOW: Color = Color(0.95, 0.4, 0.3)
const SPENT: Color = Color(1, 1, 1, 0.22)
const SHELL: Color = Color(0.85, 0.24, 0.18)
const BRASS: Color = Color(0.9, 0.72, 0.35)
const COPPER: Color = Color(0.80, 0.45, 0.28)
const FLINT: Color = Color(1.0, 0.62, 0.18)
const OUTLINE: Color = Color(0, 0, 0, 0.75)
const SHELL_SIZE: Vector2 = Vector2(13, 32)

@export var player: Player


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if player.weapons.data == null or player.weapons.has_core() or WeaponHolder.nobody_armed:
		return
	if player.weapons.data.kit == WeaponHolder.Kit.BOLA:
		draw_set_transform(size, 0.0, Vector2.ONE * size.y / 900.0)
		_draw_bola()
	if not player.weapons.holds_gun():
		return
	var data := player.weapons.data
	var tuning := player.weapons.gun().tuning
	# The same size on screen at every resolution, measured from the corner.
	draw_set_transform(size, 0.0, Vector2.ONE * size.y / 900.0)
	var low := data.ammo <= tuning.magazine_size / 4
	var most := " / %d" % tuning.magazine_size
	_text(most, Vector2(-34, -40), 20, Color(1, 1, 1, 0.55), MenuStyle.PLAIN)
	_text(str(data.ammo), Vector2(-34 - MenuStyle.PLAIN.get_string_size(most, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, -40), 42, LOW if low else Color.WHITE)
	if data.kit == WeaponHolder.Kit.SNIPER:
		for i: int in tuning.magazine_size:
			_draw_round(Vector2(-34 - (tuning.magazine_size - i) * 19.0 + 6.0, -126), i < data.ammo)
	elif player.weapons.holds_shotgun():
		for i: int in tuning.magazine_size:
			var corner := Vector2(-34 - (tuning.magazine_size - i) * (SHELL_SIZE.x + 6.0) + 6.0, -116)
			_draw_shell(corner, i < data.ammo)
		_draw_flint(Vector2(-34 - tuning.magazine_size * (SHELL_SIZE.x + 6.0) - 18.0, -100))
	_draw_wait(data.reload_ticks, tuning.reload_time)


## The bola, or the seconds until there is another one.
func _draw_bola() -> void:
	var waits := player.weapons.cooling(WeaponHolder.Kit.BOLA)
	var middle := Vector2(-60.0, -66.0)
	TiedSign.draw_bola(self, middle + Vector2(1.0, 1.5), 19.0, OUTLINE if waits == 0 else Color(OUTLINE, 0.3), OUTLINE if waits == 0 else Color(OUTLINE, 0.3))
	TiedSign.draw_bola(self, middle, 19.0, SPENT if waits else Color.WHITE, SPENT if waits else TiedSign.LEATHER)
	if waits:
		_text(str(ceili(waits * Ticks.DELTA)), Vector2(-100.0, -50.0), 42, Color.WHITE)
	_draw_wait(waits, player.weapons.bola.tuning.cooldown)


## A spark that is lit while the Flint-Knock is ready, or the seconds until then.
func _draw_flint(middle: Vector2) -> void:
	var waits := player.weapons.cooling(WeaponHolder.Kit.SHOTGUN)
	if waits:
		_text(str(ceili(waits * Ticks.DELTA)), middle + Vector2(-20, 9), 26, Color.WHITE)
	for part: Array in [[3.0, Color(OUTLINE, 0.35 if waits else OUTLINE.a)], [0.0, SPENT if waits else FLINT]]:
		var star := PackedVector2Array()
		for i: int in 16:
			var far: float = (5.5 if i % 2 else 15.0 if i % 4 == 0 else 10.0) + part[0]
			star.append(middle + Vector2.UP.rotated(TAU * i / 16.0) * far)
		draw_colored_polygon(star, part[1])


## A bar that fills until it is ready.
func _draw_wait(ticks_left: int, seconds: float) -> void:
	if ticks_left == 0:
		return
	var share := 1.0 - float(ticks_left) / maxi(1, Ticks.from_seconds(seconds))
	var bar := Rect2(-154, -28, 120, 6)
	draw_colored_polygon(AbilityBar.slanted(bar, 0.0, 1.0, 2.0), HealthBar.BACK)
	if share > 0.01:
		draw_colored_polygon(AbilityBar.slanted(bar, 0.0, share), Color.WHITE)


func _draw_shell(corner: Vector2, loaded: bool) -> void:
	var shell := Rect2(corner, SHELL_SIZE)
	draw_rect(shell.grow(2.0), Color(OUTLINE, OUTLINE.a if loaded else 0.35))
	draw_rect(shell, SHELL if loaded else SPENT)
	if loaded:
		draw_rect(Rect2(corner + Vector2(0, SHELL_SIZE.y * 0.72), Vector2(SHELL_SIZE.x, SHELL_SIZE.y * 0.28)), BRASS)


## A long case with a pointed bullet.
func _draw_round(corner: Vector2, loaded: bool) -> void:
	var case := PackedVector2Array([Vector2(0, 42), Vector2(0, 17), Vector2(2.5, 13), Vector2(2.5, 9),
			Vector2(8.5, 9), Vector2(8.5, 13), Vector2(11, 17), Vector2(11, 42)])
	var tip := PackedVector2Array([Vector2(2.5, 9), Vector2(3.4, 4), Vector2(5.5, 0), Vector2(7.6, 4), Vector2(8.5, 9)])
	var edge := PackedVector2Array(case.slice(0, 4) + tip.slice(1, 4) + case.slice(4) + case.slice(0, 1))
	draw_set_transform(size + corner * size.y / 900.0, 0.0, Vector2.ONE * size.y / 900.0)
	draw_polyline(edge, Color(OUTLINE, OUTLINE.a if loaded else 0.35), 4.0)
	draw_colored_polygon(case, BRASS if loaded else SPENT)
	draw_colored_polygon(tip, COPPER if loaded else SPENT)
	draw_set_transform(size, 0.0, Vector2.ONE * size.y / 900.0)


## Ends at at.x, with at.y on the baseline.
func _text(text: String, at: Vector2, font_size: int, color: Color, font: Font = MenuStyle.BOLD) -> void:
	var start := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, 0)
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.4))
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
