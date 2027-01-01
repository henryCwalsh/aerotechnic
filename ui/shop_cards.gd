class_name ShopCards
extends VBoxContainer
## What can be bought, as cards: the abilities and the two wall moves. Owned ones
## are white. Used wide on the abilities screen, and narrow beside the replay of
## a death. Only shows; whoever uses it does the buying.

signal wanted(what: StringName)

## An ability drawn like on the bar in play.
class Icon:
	extends Control
	var _name: String = ""
	var _color: Color = Color.WHITE

	func show_icon(icon: String, color: Color) -> void:
		_name = icon
		_color = color
		queue_redraw()

	func _draw() -> void:
		if _name:
			var half := minf(size.x, size.y) * 0.42
			AbilityBar.draw_icon(self, _name, size * 0.5, half, _color, maxf(2.0, half * 0.12))


## Beside a replay, so narrow and without explanations.
var narrow: bool = false
var cards: Dictionary[StringName, Button] = {}

var _points: Label


func _init(is_narrow: bool = false) -> void:
	narrow = is_narrow


func _ready() -> void:
	add_theme_constant_override(&"separation", 6 if narrow else 12)
	var head := HBoxContainer.new()
	add_child(head)
	MenuStyle.text(head, "Abilities", 20 if narrow else 22).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points = MenuStyle.text(head, "", 20 if narrow else 22)
	_points.add_theme_font_override(&"font", MenuStyle.BOLD)
	_add_group(AbilityShop.ABILITIES)
	if not narrow:
		MenuStyle.text(self, "Up to three. Your first is free, each one after that is %d points. A kill is %d, a goal %d." % [
				AbilityShop.PRICE, AbilityShop.KILL, AbilityShop.GOAL], 16, MenuStyle.QUIET)
	MenuStyle.text(self, "Walls", 16 if narrow else 22, MenuStyle.QUIET if narrow else 1.0)
	_add_group(AbilityShop.WALLS)
	if not narrow:
		MenuStyle.text(self, "One of the two, for free. Click anything you own to give it back.", 16, MenuStyle.QUIET)


func _add_group(list: Array[StringName]) -> void:
	var box: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 5 if narrow else 12)
	if narrow:
		add_child(box)
	else:
		# Room at both sides for the slanted ends.
		var room := MarginContainer.new()
		for side: StringName in [&"margin_left", &"margin_right"]:
			room.add_theme_constant_override(side, 24)
		add_child(room)
		room.add_child(box)
	for what: StringName in list:
		cards[what] = _new_line(box, what) if narrow else _new_card(box, what, 176.0 if what in AbilityShop.ABILITIES else 124.0)


## The contents let clicks through to the card.
func _inside(card: Button, contents: BoxContainer, room: float) -> void:
	contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(contents)
	contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	contents.offset_left = room
	contents.offset_right = -room


func _add_icon(card: Button, parent: Control, tall: float) -> void:
	var icon := Icon.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(tall, tall)
	parent.add_child(icon)
	card.set_meta(&"icon", icon)


func _new_button(parent: Control, what: StringName, tall: float) -> Button:
	var card := MenuStyle.button(parent, "", func() -> void: wanted.emit(what))
	card.custom_minimum_size.y = tall
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


func _new_card(parent: Control, what: StringName, tall: float) -> Button:
	var card := _new_button(parent, what, tall)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 3)
	_inside(card, rows, tall * MenuStyle.SLANT * 0.5 + 4.0)
	_add_icon(card, rows, 52.0 if what in AbilityShop.ABILITIES else 38.0)
	MenuStyle.text(rows, AbilityShop.ABOUT[what][0], 19)
	var about := MenuStyle.text(rows, AbilityShop.ABOUT[what][1], 14, 0.7)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.set_meta(&"state", MenuStyle.text(rows, "", 15))
	for label: Node in rows.get_children():
		if label is Label:
			(label as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return card


func _new_line(parent: Control, what: StringName) -> Button:
	var card := _new_button(parent, what, 46.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	_inside(card, row, 18.0)
	_add_icon(card, row, 30.0)
	var title := MenuStyle.text(row, AbilityShop.ABOUT[what][0], 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta(&"state", MenuStyle.text(row, "", 15))
	return card


## Brings every card up to date.
func show_build(build: AvatarBuild, earned: int) -> void:
	_points.text = "%d points" % AbilityShop.left(build, earned)
	for what: StringName in cards:
		var card := cards[what]
		var has := AbilityShop.has(build, what)
		var usable := has or AbilityShop.refusal(build, what, earned).is_empty()
		MenuStyle.fill(card, has)
		card.modulate.a = 1.0 if usable else 0.45
		var ink := Color.BLACK if has else Color.WHITE
		for label: Node in card.find_children("*", "Label", true, false):
			(label as Label).add_theme_color_override(&"font_color", ink)
		(card.get_meta(&"icon") as Icon).show_icon(AbilityShop.ABOUT[what][2], ink)
		(card.get_meta(&"state") as Label).text = _state(build, what, has)


func _state(build: AvatarBuild, what: StringName, has: bool) -> String:
	if has:
		var slot := AbilityShop.ABILITIES.find(what)
		return AbilityBar.key_name(AvatarKeys.of_slot(slot)) if slot >= 0 else "Yours"
	var cost := AbilityShop.price(build, what)
	return "%d points" % cost if cost else "Free"
