class_name DebugOverlay
extends CanvasLayer
## Live player values for testing, off until the settings tab or its key turns
## it on. Only reads the simulation.
## To add a row, call _show() with a new name in _refresh().

const EMPTY_COLOR: Color = Color(1, 1, 1, 0.35)

@export var player: Player

var _values: Dictionary[String, Label] = {}
var _top_speed: float = 0.0

## Off the screen during the final kill.
var covered: bool = false

@onready var _rows: GridContainer = %Rows


func _ready() -> void:
	visible = GameSettings.is_on(GameSettings.DEBUG_MENU)


func _process(_delta: float) -> void:
	visible = GameSettings.is_on(GameSettings.DEBUG_MENU) and not covered
	if visible:
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug"):
		GameSettings.turn(GameSettings.DEBUG_MENU, not GameSettings.is_on(GameSettings.DEBUG_MENU))
	elif event.is_action_pressed(&"respawn"):
		_top_speed = 0.0


func _refresh() -> void:
	var motor := player.motor
	var data := motor.data
	var speed := MovementMotor.flatten(data.velocity).length()
	_top_speed = maxf(_top_speed, speed)

	_show("Speed", "%.1f m/s" % speed)
	_show("Top speed", "%.1f m/s" % _top_speed)
	_show("Vertical", "%.1f m/s" % data.velocity.y)
	_show("State", motor.state_name())
	_show("Height", "%.1f m" % data.position.y)
	_show("Class", player.abilities.mobility.display_name)
	_show("Kit", player.weapons.kit_name())
	_show("Health", "%s / %s ticks" % [DamageStyle.in_words(player.health.current), DamageStyle.in_words(player.health.maximum)])
	_show("Stamina", "%d / %d" % [ceili(player.stamina.current), roundi(player.stamina.maximum())])
	_show("Block", _block())
	_show("Ammo", _ammo())
	_show("Spread", "%.2f°" % player.weapons.gun().spread(player.weapons.data, motor))
	_show("Fuel", "%.1f / %.1f s" % [player.abilities.data.fuel, player.abilities.gun_tuning.fuel_time]
			if player.abilities.mobility.hover else "")
	_show("Slide boost", _cooldown(data.slide_boost_cooldown_ticks))
	_show("Dash", _cooldown(player.abilities.data.dash_cooldown_ticks))
	_show("Grapple", _cooldown(player.abilities.data.grapple_cooldown_ticks) if player.abilities.mobility.grapple else "")
	_show("Speed shot", _cooldown(player.abilities.data.speed_shot_cooldown_ticks) if player.abilities.mobility.speed_shot else "")
	_show("Updraft", _cooldown(player.abilities.data.updraft_cooldown_ticks) if player.abilities.mobility.updraft else "")
	_show("Blink", _cooldown(player.abilities.data.blink_cooldown_ticks) if player.abilities.mobility.blink else "")
	_show("Satchels", _satchels())
	_show("Speed feel", (BlastMovementTuning.SpeedFeel.find_key(player.abilities.blast_tuning.speed_feel) as String).capitalize()
			if player.abilities.mobility.satchels else "")
	_show("Hops left", str(player.abilities.data.hops_left) if player.abilities.mobility.satchels or player.abilities.mobility.fast_harpoon else "")
	_show("FPS", "%d" % Engine.get_frames_per_second())


func _ammo() -> String:
	var data := player.weapons.data
	if data.reload_ticks > 0:
		return "reload %.1f s" % (data.reload_ticks * Ticks.DELTA)
	if data.kit == WeaponHolder.Kit.BOW:
		return "no limit"
	if data.kit == WeaponHolder.Kit.LAUNCHER:
		return "%d / %d" % [data.grenades, player.weapons.launcher.tuning.magazine_size]
	return "%d / %d" % [data.ammo, player.weapons.gun().tuning.magazine_size]


func _block() -> String:
	if player.weapons.data.kit != WeaponHolder.Kit.SWORD:
		return ""
	if player.weapons.data.blocking:
		return "up"
	return "ready" if player.stamina.current >= player.weapons.sword.tuning.stamina_to_raise else "too tired"


func _satchels() -> String:
	var data := player.abilities.data
	if not player.abilities.mobility.satchels:
		return ""
	if data.satchel_stage != Satchel.Stage.NONE:
		return "%d + 1 out" % data.satchel_charges
	return "%d / %d" % [data.satchel_charges, player.abilities.blast_tuning.satchel_charges]


func _cooldown(ticks: int) -> String:
	return "ready" if ticks == 0 else "%.1f s" % (ticks * Ticks.DELTA)


## An empty value shows a dim dash.
func _show(title: String, value: String) -> void:
	if not _values.has(title):
		var name_label := Label.new()
		name_label.text = title
		_rows.add_child(name_label)
		var value_label := Label.new()
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.custom_minimum_size.x = 110.0
		_rows.add_child(value_label)
		_values[title] = value_label
	_values[title].text = value if value else "–"
	_values[title].modulate = Color.WHITE if value else EMPTY_COLOR
