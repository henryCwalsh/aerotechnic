class_name LoadoutScreen
extends Control
## Pick two weapons. Opens before the first game, then with its key, where it also
## shows the scores in a game with others. Scrolls
## through 3D models that tilt a little with the mouse. What can be picked is
## listed in Loadouts.

## The screen is laid out for a window this big, and shrinks in smaller ones.
const LAYOUT: Vector2 = Vector2(1600, 900)
const DIM: Color = Color(0.02, 0.02, 0.025, 0.93)
const STAGE: Vector2 = Vector2(1000, 400)
## How far a model turns towards the mouse, in degrees. Never all the way round.
const MOST_TURN: float = 16.0
const MOST_NOD: float = 9.0
## The model slides in from the side it was scrolled from.
const SLIDE_TIME: float = 0.28
const SLIDE_FROM: float = 0.55
const CAMERA_AWAY: float = 3.0
const CAMERA_VIEW: float = 20.0

@export var player: Player
@export var menu: MultiplayerMenu
@export var abilities: AvatarScreen

var picks: Array[int] = []
## Which of the two is being chosen now.
var slot: int = 0

var _page: Control
var _back: Button
var _play: Button
var _hint: Label
var _scores: GridContainer
## What the start screen wants done after the first choice.
var _then: Callable
var _name: Label
var _about: Label
var _facts: HBoxContainer
var _slots: Array[Button] = []
var _marks: HBoxContainer
var _stage: SubViewport
var _picture: TextureRect
var _pivot: Node3D
var _models: Dictionary[int, Node3D] = {}
## Where the mouse is on the screen, from -1 to 1. Smoothed.
var _look: Vector2 = Vector2.ZERO
var _slide: float = 1.0
var _way: int = 1
var _glow: GradientTexture2D = _new_glow()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	resized.connect(_fit)
	_fit()
	Net.roster_changed.connect(_list_scores)
	hide()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DIM)
	# A soft light behind the weapon, so dark steel stands out.
	var glow := Vector2(STAGE.x * 1.25, STAGE.y * 1.35) * _page.scale
	draw_texture_rect(_glow, Rect2(_page.position + Vector2(LAYOUT.x * 0.5, 384.0) * _page.scale - glow * 0.5, glow), false)


func open_before(action: Callable) -> void:
	_then = action
	open()


func open() -> void:
	menu.hide_panel()
	if abilities.visible:
		abilities.put_away()
	picks = Loadouts.saved()
	slot = 0
	_back.text = "Cancel" if Net.started else "Back"
	_play.text = "Done" if Net.started else "Play"
	_hint.text = "Scroll or use the arrow keys to change the weapon.  1 and 2 switch slots.  %s" % (
			"%s saves, Esc cancels." % AbilityBar.key_name(&"open_weapons") if Net.started else "Enter plays.")
	_list_scores()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()
	_way = 1
	_show_weapon()


func confirm() -> void:
	Loadouts.save(picks)
	Classes.picked = true
	var build := player.build.copy()
	build.kits = picks.duplicate()
	player.use_build(build)
	_leave()
	AvatarScreen.offer()
	if _then.is_valid():
		var action := _then
		_then = Callable()
		action.call()
	else:
		player.input.capture_mouse()


func go_back() -> void:
	_leave()
	if Net.started:
		player.input.capture_mouse()
	else:
		menu.open()  # Back to the start screen without choosing.


func show_abilities() -> void:
	confirm()
	abilities.open()


## To the next weapon or the one before. The one in the other slot is taken.
func scroll(way: int) -> void:
	var here := _place()
	var count := Loadouts.WEAPONS.size()
	for i: int in count:
		here = posmod(here + way, count)
		if not picks.has(Loadouts.WEAPONS[here].kit):
			break
	_pick(Loadouts.WEAPONS[here].kit, way)


func choose_slot(index: int) -> void:
	if index != slot:
		_way = 1 if index > slot else -1
		slot = index
		_show_weapon()


func _pick(kit: int, way: int) -> void:
	if picks.has(kit):
		return
	picks[slot] = kit
	_way = way
	_show_weapon()


func _leave() -> void:
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()


func _place() -> int:
	return Loadouts.WEAPONS.find(Loadouts.info_of(picks[slot]))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		if event.is_action_pressed(&"open_weapons") and Net.started:
			open()
			get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null:
		return
	if key.physical_keycode >= KEY_F1 and key.physical_keycode <= KEY_F12:
		return
	if Net.started and key.pressed and not key.echo:
		if key.is_action_pressed(&"open_menu"):
			_leave()  # The menu opens instead.
			return
		if key.is_action_pressed(&"avatar_builder"):
			show_abilities()
			get_viewport().set_input_as_handled()
			return
		if key.is_action_pressed(&"open_weapons"):
			confirm()
			get_viewport().set_input_as_handled()
			return
	if key.pressed:
		match key.physical_keycode:
			KEY_LEFT, KEY_A: scroll(-1)
			KEY_RIGHT, KEY_D: scroll(1)
			KEY_1: choose_slot(0)
			KEY_2: choose_slot(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if not key.echo:
					confirm()
			KEY_ESCAPE:
				if not key.echo:
					go_back()
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		scroll(1)
	elif button.button_index == MOUSE_BUTTON_WHEEL_UP:
		scroll(-1)
	accept_event()


func _process(delta: float) -> void:
	if not visible or picks.is_empty():
		return
	var middle := size * 0.5
	var wanted := ((get_local_mouse_position() - middle) / middle).clamp(-Vector2.ONE, Vector2.ONE)
	_look = _look.lerp(wanted, 1.0 - exp(-7.0 * delta))
	_slide = minf(1.0, _slide + delta / SLIDE_TIME)
	var left := pow(1.0 - _slide, 3.0)
	_pivot.rotation_degrees = Vector3(MOST_NOD * _look.y, MOST_TURN * _look.x, 0.0)
	_pivot.position.x = SLIDE_FROM * left * _way
	_picture.modulate.a = 1.0 - left


func _show_weapon() -> void:
	var weapon := Loadouts.info_of(picks[slot])
	for kit: int in _models:
		_models[kit].visible = kit == picks[slot]
	_slide = 0.0
	_name.text = weapon.name
	_about.text = weapon.about
	for old: Node in _facts.get_children():
		old.free()
	for line: Array in weapon.facts:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 130
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_facts.add_child(column)
		_text(column, Loadouts.fact(weapon, line), 26)
		_text(column, line[0], 14).modulate.a = 0.55
	for i: int in _slots.size():
		var on := i == slot
		_slots[i].text = "%d   %s" % [i + 1, Loadouts.info_of(picks[i]).name]
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			_slots[i].add_theme_stylebox_override(state, _plate(on, state == &"hover"))
		for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
			_slots[i].add_theme_color_override(state, Color.BLACK if on else Color.WHITE)
	for i: int in _marks.get_child_count():
		var kit: int = Loadouts.WEAPONS[i].kit
		(_marks.get_child(i) as ColorRect).color = Color(1, 1, 1, 1.0 if kit == picks[slot] else 0.12 if picks.has(kit) else 0.35)


# --- Building the screen ---

func _build() -> void:
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.size = LAYOUT
	add_child(_page)
	_place_text("Pick your weapons", 34, 56.0)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override(&"separation", 14)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(line, Rect2(0, 128, LAYOUT.x, 50))
	for i: int in Loadouts.COUNT:
		var button := _button(line, "", Vector2(300, 50))
		button.pressed.connect(choose_slot.bind(i))
		_slots.append(button)

	_build_stage()
	for way: int in [-1, 1]:
		var arrow := Arrow.new()
		arrow.way = way
		arrow.pressed.connect(scroll.bind(way))
		_put(arrow, Rect2(LAYOUT.x * 0.5 + way * 590.0 - 40.0, 350, 80, 90))
	_name = _place_text("", 46, 602.0)
	_about = _place_text("", 18, 664.0)
	_about.modulate.a = 0.7
	_facts = HBoxContainer.new()
	_facts.alignment = BoxContainer.ALIGNMENT_CENTER
	_facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(_facts, Rect2(0, 706, LAYOUT.x, 64))
	_marks = HBoxContainer.new()
	_marks.alignment = BoxContainer.ALIGNMENT_CENTER
	_marks.add_theme_constant_override(&"separation", 8)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(_marks, Rect2(0, 586, LAYOUT.x, 4))
	for weapon: Dictionary in Loadouts.WEAPONS:
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(44, 4)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_marks.add_child(mark)
	var ends := HBoxContainer.new()
	ends.alignment = BoxContainer.ALIGNMENT_CENTER
	ends.add_theme_constant_override(&"separation", 14)
	ends.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(ends, Rect2(0, 796, LAYOUT.x, 48))
	_back = _button(ends, "Back", Vector2(150, 48))
	_back.pressed.connect(go_back)
	_play = _button(ends, "Play", Vector2(260, 48))
	var play := _play
	play.pressed.connect(confirm)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		play.add_theme_stylebox_override(state, _plate(true, state == &"hover"))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		play.add_theme_color_override(state, Color.BLACK)
	_hint = _place_text("", 14, 858.0)
	_hint.modulate.a = 0.45
	_scores = GridContainer.new()
	_scores.columns = 4
	_scores.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scores.add_theme_constant_override(&"h_separation", 22)
	_put(_scores, Rect2(48, 610, 300, 0))


func _list_scores() -> void:
	for old: Node in _scores.get_children():
		old.free()
	if not Net.is_online():
		return
	for title: String in ["Player", "Score", "Kills", "Deaths"]:
		_text(_scores, title, 13).modulate.a = 0.55
	var teams: bool = MatchRules.MODES[Net.game_mode].teams
	var entries: Array = Net.roster.values()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if teams and a.team != b.team:
			return a.team < b.team
		if a.score != b.score:
			return a.score > b.score
		return a.kills > b.kills if a.kills != b.kills else a.deaths < b.deaths)
	for entry: Dictionary in entries:
		var title := _text(_scores, entry.name, 16)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		if teams:
			title.modulate = MatchRules.TEAM_COLORS[entry.team].lightened(0.35)
		for value: int in [entry.score, entry.kills, entry.deaths]:
			_text(_scores, str(value), 16)


## The models are in a small world of their own, with their own light.
func _build_stage() -> void:
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_stage)
	_picture = TextureRect.new()
	_picture.texture = _stage.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(_picture, Rect2((LAYOUT.x - STAGE.x) * 0.5, 184, STAGE.x, STAGE.y))
	_pivot = Node3D.new()
	_stage.add_child(_pivot)
	for weapon: Dictionary in Loadouts.WEAPONS:
		_models[weapon.kit] = _new_model(weapon)
	var camera := Camera3D.new()
	camera.fov = CAMERA_VIEW
	camera.position.z = CAMERA_AWAY
	camera.environment = _surroundings()
	_stage.add_child(camera)
	for one: Array in [[Vector3(-45, 35, 0), 1.0], [Vector3(-8, -55, 0), 0.7], [Vector3(35, 160, 0), 0.5]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = one[0]
		light.light_energy = one[1]
		_stage.add_child(light)


## Lying on its side with its middle where it turns, and about as wide as the
## others.
func _new_model(weapon: Dictionary) -> Node3D:
	var model := (load(weapon.model) as PackedScene).instantiate() as Node3D
	for empty: NodePath in [^"Shell", ^"Case"]:  # The empty one that flies out.
		if model.has_node(empty):
			model.get_node(empty).free()
	Loadouts.fit(model, weapon.kit)
	var holder := Node3D.new()
	_pivot.add_child(holder)
	holder.add_child(model)
	model.basis = Basis(Vector3.BACK, deg_to_rad(weapon.roll)) * Basis(Vector3.UP, PI / 2) * model.basis
	var box := AABB()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var bounds := _pivot.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		box = bounds if box.size == Vector3.ZERO else box.merge(bounds)
	model.position -= box.get_center()
	var wide := 2.0 * CAMERA_AWAY * tan(deg_to_rad(CAMERA_VIEW) * 0.5) * STAGE.x / STAGE.y
	holder.scale = Vector3.ONE * minf(wide * 0.78 / box.size.x, wide * 0.3 / box.size.y)
	return holder


func _surroundings() -> Environment:
	var around := Environment.new()
	around.background_mode = Environment.BG_COLOR
	around.background_color = Color(0, 0, 0, 0)
	around.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.ambient_light_color = Color(0.82, 0.86, 0.95)
	around.ambient_light_energy = 0.9
	# Something bright for the steel to reflect.
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.95, 0.97, 1.0)
	sky.sky_horizon_color = Color(0.5, 0.52, 0.56)
	sky.ground_horizon_color = Color(0.4, 0.41, 0.44)
	sky.ground_bottom_color = Color(0.16, 0.16, 0.18)
	around.sky = Sky.new()
	around.sky.sky_material = sky
	around.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	around.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return around


static func _new_glow() -> GradientTexture2D:
	var made := GradientTexture2D.new()
	made.gradient = Gradient.new()
	made.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	made.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0)])
	made.fill = GradientTexture2D.FILL_RADIAL
	made.fill_from = Vector2(0.5, 0.5)
	made.fill_to = Vector2(1.0, 0.5)
	made.width = 256
	made.height = 256
	return made


func _fit() -> void:
	var share := minf(size.x / LAYOUT.x, size.y / LAYOUT.y)
	_page.scale = Vector2.ONE * share
	_page.position = (size - LAYOUT * share) * 0.5
	_stage.size = Vector2i((STAGE * maxf(share, 0.1)).ceil())


func _put(what: Control, where: Rect2) -> void:
	_page.add_child(what)
	what.position = where.position
	what.size = where.size


func _place_text(text: String, font_size: int, y: float) -> Label:
	var label := _text(_page, text, font_size)
	label.position = Vector2(0, y)
	label.size = Vector2(LAYOUT.x, 0)
	return label


func _text(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, least: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = least
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # The wheel scrolls here too.
	button.add_theme_font_size_override(&"font_size", 20)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		button.add_theme_stylebox_override(state, _plate(false, state == &"hover"))
	parent.add_child(button)
	return button


## Sharp and slanted, like the health bar.
static func _plate(filled: bool, lit: bool) -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.skew = Vector2(0.28, 0)
	plate.bg_color = Color(1, 1, 1, 1.0 if lit else 0.92) if filled else Color(1, 1, 1, 0.14 if lit else 0.05)
	plate.border_color = Color(1, 1, 1, 0.9 if filled or lit else 0.3)
	plate.set_border_width_all(1)
	return plate


class Arrow:
	extends BaseButton

	var way: int = 1

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var middle := size * 0.5
		var points := PackedVector2Array([middle + Vector2(-12 * way, -30), middle + Vector2(12 * way, 0), middle + Vector2(-12 * way, 30)])
		draw_polyline(points, Color(1, 1, 1, 1.0 if is_hovered() else 0.55), 3.0, true)
