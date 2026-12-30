class_name RemotePlayer
## Turns the first-person player scene into one that others can look at: the
## same weapons, arms and animations, plus a body, a name and sounds with a place.

const COLORS: Array[Color] = [
	Color(0.80, 0.33, 0.27), Color(0.27, 0.52, 0.80), Color(0.36, 0.66, 0.38), Color(0.86, 0.66, 0.24),
	Color(0.60, 0.40, 0.75), Color(0.25, 0.68, 0.70), Color(0.85, 0.50, 0.65), Color(0.55, 0.55, 0.58)]
## Sounds that only tell the shooter something.
const PRIVATE_SOUNDS: Array[String] = ["Hit", "Kill", "GrappleReady"]


## Call before the player enters the tree.
static func dress(player: Player, id: int) -> void:
	var view := player.get_node(^"PlayerView") as PlayerView
	view.is_remote = true
	(view.get_node(^"Camera3D") as Camera3D).current = false
	view.get_node(^"Camera3D/ViewModelLight").free()
	WorldLook.apply(view)
	for sound: AudioStreamPlayer in view.find_children("*", "AudioStreamPlayer", true, false):
		_give_place(sound)
	var body := RemoteBody.new()
	body.name = "Body"
	if Net.roster.has(id):
		body.color = COLORS[int(Net.roster[id].color) % COLORS.size()]
	body.id = id
	player.add_child(body)


static func _give_place(sound: AudioStreamPlayer) -> void:
	var placed := AudioStreamPlayer3D.new()
	placed.stream = sound.stream
	placed.volume_db = sound.volume_db + 6.0 if sound.name not in PRIVATE_SOUNDS else -80.0
	placed.max_polyphony = sound.max_polyphony
	placed.unit_size = 10.0
	var parent := sound.get_parent()
	var title := sound.name
	parent.remove_child(sound)
	sound.free()
	placed.name = title
	parent.add_child(placed)
