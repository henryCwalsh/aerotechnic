extends GameTest
## Checks the sound files, the mixer channels and what WorldSounds does.
## Groups: files channels walls volume you roof


func _groups() -> Dictionary[String, Callable]:
	return {"files": _files, "channels": _channels, "walls": _walls, "volume": _volume, "you": _you, "roof": _roof}


func _samples(wave: AudioStreamWAV) -> PackedInt32Array:
	var list: PackedInt32Array = []
	if wave.format == AudioStreamWAV.FORMAT_16_BITS:
		for i: int in range(0, wave.data.size() - 1, 2):
			list.append(wave.data.decode_s16(i))
	return list


func _world_sounds() -> WorldSounds:
	var sounds := WorldSounds.new()
	sounds.player = _player
	_player.get_parent().add_child(sounds)
	return sounds


func _files() -> void:
	for title: String in ["rifle", "shotgun", "flint", "sniper", "rifle_far", "shotgun_far", "flint_far", "sniper_far", "deagle", "golden", "railgun", "uzi",
			"deagle_far", "golden_far", "railgun_far", "uzi_far", "railgun_charge", "railgun_down", "launcher", "mark_hit", "mark_head",
			"mark_kill", "hurt_light", "hurt_heavy", "heart", "empty_click", "low_ammo", "casing", "whiz", "land_light", "land_heavy",
			"news", "last_minute", "rope", "rush", "hit_concrete", "hit_metal", "hit_wood", "step_concrete", "step_metal", "step_wood",
			"page_turn", "book_shut", "fire_cast", "fire_land", "burning", "star_throw", "star_stick", "star_hit", "bola_whirl", "bola_throw", "bola_wrap", "bola_free"]:
		if Sounds.of(title) == null:
			_check("there is a sound " + title, false, "missing")
	var loud: Array[String] = []
	var read := 0
	for file: String in DirAccess.get_files_at("res://audio"):
		if file.ends_with(".wav"):
			var list := _samples(AudioStreamWAV.load_from_file("res://audio/" + file))
			read += 1 if list.size() else 0
			var burnt := 0
			for one: int in list:
				burnt += 1 if absi(one) >= 32767 else 0
			if burnt > 3:
				loud.append("%s %d" % [file, burnt])
	_check("no sound is cut off at the top", loud.is_empty() and read > 40, "%d read, %s" % [read, loud])
	for title: String in ["arena", "twin_keeps", "spire", "foundry", "slipstream", "skyring", "neon", "neon_rain"]:
		var mood := load(Atmosphere.MOODS % title) as MapMood
		var air := Sounds.loop(StringName("ambience/" + mood.ambience))
		_check("%s has its own air" % title, air != null and air.loop_end > 0 and air.loop_mode == AudioStreamWAV.LOOP_FORWARD, mood.ambience)


func _channels() -> void:
	await _flat_world()
	var layout := AudioServer.bus_count
	_check("the mixer is there", layout == 8, layout)
	for title: StringName in [Sounds.AMBIENCE, Sounds.MOVEMENT]:
		var bus := AudioServer.get_bus_index(title)
		var duck := AudioServer.get_bus_effect(bus, 0) as AudioEffectCompressor
		_check("%s makes room for guns" % title, duck and duck.sidechain == Sounds.WEAPONS and AudioServer.get_bus_index(Sounds.WEAPONS) > bus, duck)
	var lost: Array[String] = []
	for sound: Node in _player.find_children("*", "AudioStreamPlayer", true, false):
		if sound.bus == &"Master" or sound.stream == null:
			lost.append(sound.name)
	_check("every sound of yours has a channel and a file", lost.is_empty(), lost)
	var view := _player.get_node(^"PlayerView")
	_check("the sniper is not the rifle", view.get_node(^"Camera3D/WeaponView/Sniper/Shot").stream == Sounds.of(&"sniper")
			and view.get_node(^"Camera3D/WeaponView/Shot").stream == Sounds.of(&"rifle"), "same")
	var new_guns := view.get_node(^"Camera3D/WeaponView/NewGuns")
	for gun: Array in [[^"DeagleShot", &"deagle"], [^"GoldenShot", &"golden"], [^"RailgunShot", &"railgun"], [^"UziShot", &"uzi"]]:
		_check("the %s has its own shot" % gun[1], new_guns.get_node(gun[0]).stream == Sounds.of(gun[1]), new_guns.get_node(gun[0]).stream)
	_check("fifteen shots a second do not pile up", _pile_up(new_guns.get_node(^"UziShot")) < 1.0, _pile_up(new_guns.get_node(^"UziShot")))
	var weapon := view.get_node(^"Camera3D/WeaponView")
	var bow: AudioStream = weapon.get_node(^"BowShoot").stream
	_check("nothing thrown or cast borrows the bow", [^"Grimoire/Cast", ^"Thrown/StarThrow", ^"Thrown/BolaThrow"].all(
			func(place: NodePath) -> bool: return weapon.get_node(place).stream != bow), "same")
	_check("fire goes on and on", Sounds.loop(&"burning").loop_mode == AudioStreamWAV.LOOP_FORWARD, "no loop")
	_check("the wind still goes on", (view.get_node(^"Camera3D/DemolitionView/Wind").stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "no loop")


## The loudest moment of a second of fire, where 1 is as loud as a file can be.
func _pile_up(shot: AudioStreamPlayer) -> float:
	var takes := shot.stream as AudioStreamRandomizer
	var sum: PackedFloat32Array = []
	sum.resize(48000 * 2)
	for i: int in 15:
		var wave := takes.get_stream(i % takes.streams_count) as AudioStreamWAV
		var list := _samples(wave)
		var step := 2 if wave.stereo else 1
		var start := i * wave.mix_rate / 15
		# The oldest one stops when there are too many.
		var ends := mini(list.size() / step, shot.max_polyphony * wave.mix_rate / 15)
		for k: int in ends:
			sum[start + k] += list[k * step] / 32768.0
	var most := 0.0
	for one: float in sum:
		most = maxf(most, absf(one))
	return most * db_to_linear(shot.volume_db)


func _walls() -> void:
	await _flat_world()
	var sounds := _world_sounds()
	var wall := _box(Vector3(0, 0, -5), Vector3(6, 4, 0.5))
	_player.get_parent().add_child(wall)
	await physics_frame
	await physics_frame
	var ear := Vector3(0, 1.6, 0)
	_check("you can be behind a wall", sounds.is_behind(ear, Vector3(0, 0, -10)), "heard")
	_check("and in the open", not sounds.is_behind(ear, Vector3(9, 0, -10)), "muffled")
	var holder := Node3D.new()
	var voice := AudioStreamPlayer3D.new()
	holder.add_child(voice)
	WorldSounds._muffle(holder, 1.0)
	var dull := voice.attenuation_filter_cutoff_hz
	WorldSounds._muffle(holder, 0.0)
	_check("a wall makes it duller", dull <= 1200.0 and voice.attenuation_filter_cutoff_hz >= 5000.0, dull)
	holder.free()
	for i: int in 60:
		WorldSounds.at(Sounds.of(&"hit_metal"), Vector3(i, 0, 0), 0.0)
	_check("never too many at once", sounds.get_children().filter(func(one: Node) -> bool: return one is AudioStreamPlayer3D).size() == WorldSounds.VOICES, sounds.get_child_count())


## Rain is duller and quieter in a room, half of that beside an edge, and other
## maps do not change.
func _roof() -> void:
	await _flat_world()
	var bus := AudioServer.get_bus_index(Sounds.AMBIENCE)
	var filter := AudioServer.get_bus_effect(bus, 1) as AudioEffectLowPassFilter
	var air := Atmosphere.new()
	air.light = MapLight.new()
	air.light.origin = Vector3(-10, -1, -10)
	air.light.size = Vector3(20, 10, 20)
	air.light.heights_count = Vector2i(2, 1)
	air.light.heights = PackedByteArray([0, 0, 0, 0])
	var heard := {}
	for title: String in ["neon", "neon_rain"]:
		air.mood = Atmosphere.mood_of(title)
		for place: String in ["open", "edge", "room"]:
			air.light.heights.encode_half(0, 0.0 if place == "open" else 6.0)
			air.light.heights.encode_half(2, 0.0 if place == "open" else 6.0)
			air.light.rooms.assign([AABB(Vector3(-5, 0, -5), Vector3(10, 4, 10))] if place == "room" else [])
			var sounds := WorldSounds.new()
			sounds.player = _player
			sounds.atmosphere = air
			_player.get_parent().add_child(sounds)
			for i: int in 120:
				sounds._hear_space(1.0 / 60.0)
			heard[title + " " + place] = [AudioServer.is_bus_effect_enabled(bus, 1), filter.cutoff_hz, sounds._air.volume_db - air.mood.ambience_volume]
			sounds.free()
	_check("a dry map has no filter", ["open", "edge", "room"].all(func(place: String) -> bool:
			return not heard["neon " + place][0] and heard["neon " + place][2] == 0.0), heard)
	_check("rain is clear outside", heard["neon_rain open"][0] and heard["neon_rain open"][1] > 15000.0 and heard["neon_rain open"][2] > -0.1, heard["neon_rain open"])
	_check("and dull in a room", heard["neon_rain room"][1] < 1000.0 and heard["neon_rain room"][2] < -6.0, heard["neon_rain room"])
	_check("halfway beside an edge", heard["neon_rain edge"][1] > 2000.0 and heard["neon_rain edge"][1] < 8000.0, heard["neon_rain edge"])
	AudioServer.set_bus_effect_enabled(bus, 1, false)
	air.free()


func _volume() -> void:
	await _flat_world()
	var sounds := _world_sounds()
	for line: Array in [[&"Master", GameSettings.VOLUME], [&"Effects", GameSettings.EFFECTS_VOLUME], [&"Ambience", GameSettings.AMBIENCE_VOLUME]]:
		var bus := AudioServer.get_bus_index(line[0])
		var before := GameSettings.value(line[1])
		GameSettings.slide(line[1], 50.0)
		sounds._follow_volume()
		var half := AudioServer.get_bus_volume_db(bus)
		GameSettings.slide(line[1], 0.0)
		sounds._follow_volume()
		var silent := AudioServer.is_bus_mute(bus)
		GameSettings.slide(line[1], 100.0)
		sounds._follow_volume()
		_check("the slider sets %s" % line[0], absf(half + 12.0) < 0.2 and silent and absf(AudioServer.get_bus_volume_db(bus)) < 0.01, half)
		GameSettings.slide(line[1], before)


func _you() -> void:
	await _flat_world()
	var sounds := _world_sounds()
	_player.health.reset(5.0)
	sounds._hear_heart(0.1)
	var quiet := sounds._told.all(func(one: AudioStreamPlayer) -> bool: return not one.playing)
	_player.health.current = 1.0
	sounds._hear_heart(0.1)
	_check("your heart is heard when one tick is left", quiet and sounds._told.any(func(one: AudioStreamPlayer) -> bool: return one.stream == Sounds.of(&"heart")), quiet)
	var hurt := _player.get_node(^"PlayerView/Camera3D/WeaponView/Hurt") as AudioStreamPlayer
	_player.health.damaged.emit(0.5)
	var light := hurt.stream
	_player.health.damaged.emit(3.0)
	_check("a heavy hit sounds different", light != hurt.stream and hurt.stream == Sounds.of(&"hurt_heavy"), "same")
	var weapon := _player.get_node(^"PlayerView/Camera3D/WeaponView") as WeaponView
	weapon.play_hit(false, true)
	var head: AudioStream = weapon.get_node(^"Hit").stream
	weapon.play_hit(false, false)
	_check("so does a hit to the head", head != weapon.get_node(^"Hit").stream, "same")
	sounds.queue_free()
	await process_frame
	WorldSounds.tell(&"heart", 0.0)  # Nothing may happen without a map.
	WorldSounds.at(Sounds.of(&"whiz"), Vector3.ZERO, 0.0)
