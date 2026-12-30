class_name AmmoCounter
extends Control
## Rounds left in the gun, bottom right. Shells for the shotgun, a number for
## the rifle, and a bar while reloading. Only reads the simulation.

const LOW: Color = Color(0.95, 0.4, 0.3)
const SPENT: Color = Color(1, 1, 1, 0.22)
const SHELL: Color = Color(0.85, 0.24, 0.18)
const BRASS: Color = Color(0.9, 0.72, 0.35)
const OUTLINE: Color = Color(0, 0, 0, 0.75)
const SHELL_SIZE: Vector2 = Vector2(13, 32)

@export var player: Player


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if player.weapons.data == null or player.weapons.data.kit != WeaponHolder.Kit.GUN:
		return
	var data := player.weapons.data
	var tuning := player.weapons.rifle.tuning
	# The same size on screen at every resolution, measured from the corner.
	draw_set_transform(size, 0.0, Vector2.ONE * size.y / 900.0)
	var low := data.ammo <= tuning.magazine_size / 4
	_text("%d / %d" % [data.ammo, tuning.magazine_size], Vector2(-34, -40), 34, LOW if low else Color.WHITE)
	if player.weapons.rifle is Shotgun:
		for i: int in tuning.magazine_size:
			var corner := Vector2(-34 - (tuning.magazine_size - i) * (SHELL_SIZE.x + 6.0) + 6.0, -116)
			_draw_shell(corner, i < data.ammo)
	if data.reload_ticks > 0:
		var share := 1.0 - float(data.reload_ticks) / maxi(1, Ticks.from_seconds(tuning.reload_time))
		var bar := Rect2(-154, -28, 120, 6)
		draw_rect(bar.grow(2.0), OUTLINE)
		bar.size.x *= share
		draw_rect(bar, Color.WHITE)
		_text("Reloading", Vector2(-166, -20), 16, Color.WHITE)


func _draw_shell(corner: Vector2, loaded: bool) -> void:
	var shell := Rect2(corner, SHELL_SIZE)
	draw_rect(shell.grow(2.0), Color(OUTLINE, OUTLINE.a if loaded else 0.35))
	draw_rect(shell, SHELL if loaded else SPENT)
	if loaded:
		draw_rect(Rect2(corner + Vector2(0, SHELL_SIZE.y * 0.72), Vector2(SHELL_SIZE.x, SHELL_SIZE.y * 0.28)), BRASS)


## Ends at at.x, with at.y on the baseline.
func _text(text: String, at: Vector2, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	var start := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, 0)
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, OUTLINE)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
