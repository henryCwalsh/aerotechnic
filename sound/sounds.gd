class_name Sounds
extends RefCounted
## Which file and which mixer channel belong to each sound. The channels are in
## default_bus_layout.tres. The files come from art/world_sounds.py and the
## other sound scripts there. Free of Net.

const PLACE: String = "res://audio/%s.wav"
const EFFECTS: StringName = &"Effects"
const AMBIENCE: StringName = &"Ambience"
const INTERFACE: StringName = &"Interface"
const MOVEMENT: StringName = &"Movement"
const FEEDBACK: StringName = &"Feedback"
## Everyone but you. A little louder, because that is what can hurt you.
const ENEMIES: StringName = &"Enemies"
const WEAPONS: StringName = &"Weapons"

## By the name of the player node. Everything else counts as a weapon.
const CHANNELS: Dictionary[StringName, StringName] = {
	&"Step": MOVEMENT, &"Land": MOVEMENT, &"Slide": MOVEMENT, &"Fling": MOVEMENT, &"Hop": MOVEMENT, &"Kick": MOVEMENT,
	&"Wind": MOVEMENT, &"Climb": MOVEMENT, &"BunnyHop": MOVEMENT, &"Dash": MOVEMENT, &"Hover": MOVEMENT, &"Blink": MOVEMENT,
	&"Grapple": MOVEMENT, &"GrappleMiss": MOVEMENT, &"HarpoonHit": MOVEMENT, &"Pound": MOVEMENT, &"Charged": FEEDBACK,
	&"GrappleReady": FEEDBACK, &"Hit": FEEDBACK, &"Kill": FEEDBACK, &"Hurt": FEEDBACK, &"Healed": FEEDBACK, &"Puff": FEEDBACK,
	&"Inhale": FEEDBACK, &"Exhale": FEEDBACK, &"Flip": FEEDBACK, &"Open": FEEDBACK, &"Toss": FEEDBACK,
	&"Catch": FEEDBACK, &"Throw": WEAPONS, &"Lost": FEEDBACK,
}
## Sounds that are made of layers, by the name of the player node.
const MADE: Dictionary[StringName, StringName] = {
	&"Shot": &"rifle", &"Shotgun": &"shotgun", &"Flint": &"flint", &"LauncherShot": &"launcher", &"Hit": &"mark_hit", &"Kill": &"mark_kill",
	&"Hurt": &"hurt_light", &"Step": &"step_concrete", &"Land": &"land_light", &"Wind": &"rush",
	&"DeagleShot": &"deagle", &"GoldenShot": &"golden", &"RailgunShot": &"railgun", &"UziShot": &"uzi",
}
const SURFACES: Array[String] = ["concrete", "metal", "wood", "concrete"]

static var _kept: Dictionary[StringName, AudioStream] = {}


## All takes of a sound, played in turn with small differences, so that it does
## not feel like a machine. Null if there is no such file.
static func of(title: StringName) -> AudioStream:
	if _kept.has(title):
		return _kept[title]
	var made: AudioStream = null
	if ResourceLoader.exists(PLACE % title):
		made = load(PLACE % title)
	elif ResourceLoader.exists(PLACE % (title + "_1")):
		var takes := AudioStreamRandomizer.new()
		takes.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		takes.random_pitch = 1.03
		takes.random_volume_offset_db = 1.0
		var number := 1
		while ResourceLoader.exists(PLACE % ("%s_%d" % [title, number])):
			takes.add_stream(-1, load(PLACE % ("%s_%d" % [title, number])))
			number += 1
		made = takes
	_kept[title] = made
	return made


## One that goes on until it is stopped.
static func loop(title: StringName) -> AudioStreamWAV:
	var wave := of(title) as AudioStreamWAV
	if wave:
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_begin = 0
		wave.loop_end = roundi(wave.get_length() * wave.mix_rate)
	return wave


## Gives every sound of a player its file and its channel.
static func sort(view: Node) -> void:
	for sound: Node in view.find_children("*", "", true, false):
		if not (sound is AudioStreamPlayer or sound is AudioStreamPlayer3D):
			continue
		var is_sniper := sound.name == &"Shot" and sound.get_parent() is SniperView
		var made: StringName = &"sniper" if is_sniper else MADE.get(sound.name, &"")
		if sound.name == &"Step" and not sound.get_parent() is FootSounds:
			made = &""
		if made and of(made):
			sound.set(&"stream", loop(made) if made == &"rush" else of(made))
		sound.set(&"bus", ENEMIES if sound is AudioStreamPlayer3D else CHANNELS.get(sound.name, WEAPONS))


## Of the takes for one kind of surface, such as "step" or "hit".
static func on(title: String, kind: Surfaces.Kind) -> AudioStream:
	return of(StringName("%s_%s" % [title, SURFACES[kind]]))
