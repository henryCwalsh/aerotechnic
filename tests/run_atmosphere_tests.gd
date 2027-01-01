extends GameTest
## Checks the light and air of every map, in every weather.
## Groups: moods fairness surfaces quality weather

const MAPS: Array[String] = ["arena", "twin_keeps", "spire", "foundry", "slipstream", "skyring", "thornwick", "brutal", "neon", "neon_rain"]
## The ones above that are another weather of a map.
const RAINY: Array[String] = ["neon_rain"]


func _groups() -> Dictionary[String, Callable]:
	return {"moods": _moods, "fairness": _fairness, "surfaces": _surfaces, "quality": _quality, "weather": _weather}


func _moods() -> void:
	for map: String in MAPS:
		var mood := Atmosphere.mood_of(map)
		var path := Atmosphere.LIGHTS % map
		_check("%s has a mood and light of its own" % map, mood != Atmosphere.mood_of("neutral") and ResourceLoader.exists(path), path)
		var scene := (load("res://world/%s.tscn" % map.trim_suffix("_rain")) as PackedScene).instantiate()
		var made: int = (load(path) as MapLight).made_from
		_check("%s still looks like when its light was made. If not, run art/bake_light.gd" % map,
				made == MapLight.fingerprint(scene, mood), made)
		scene.free()


## Teams start north and south, and air must not hide anyone.
func _fairness() -> void:
	for map: String in MAPS:
		var mood := Atmosphere.mood_of(map)
		_check("%s has its sun to the side and up" % map, absf(absf(mood.sun_side) - 90.0) <= 25.0 and mood.sun_height >= 25.0,
				"%.0f, %.0f degrees" % [mood.sun_side, mood.sun_height])
		_check("%s has clear air" % map, mood.fog <= 0.2 and mood.room_haze <= 0.012 and mood.mist <= 0.004, [mood.fog, mood.room_haze, mood.mist])


## Rain is only for show. It may not show less of anybody.
func _weather() -> void:
	for map: String in MAPS:
		var mood := Atmosphere.mood_of(map)
		var rainy := map in RAINY
		_check("%s is %s" % [map, "wet" if rainy else "dry"], (mood.wetness > 0.0 and mood.rain > 0.0) if rainy else (mood.wetness == 0.0 and mood.rain == 0.0),
				[mood.wetness, mood.rain])
		if not rainy:
			_check("%s finds its other weather, if it has one" % map, Atmosphere.weather_title(map, 0) == map
					and Atmosphere.weather_title(map, 1) == (map + "_rain" if map + "_rain" in MAPS else map), Atmosphere.weather_title(map, 1))
			continue
		var dry := Atmosphere.mood_of(map.trim_suffix("_rain"))
		_check("%s lets you see as far as the dry one" % map, mood.fog == dry.fog, [mood.fog, dry.fog])
		if not ResourceLoader.exists(Atmosphere.LIGHTS % map):
			_check("%s has its light" % map, false, "missing")
			continue
		var light := load(Atmosphere.LIGHTS % map) as MapLight
		_check("%s knows where rain lands" % map, light.heights.size() == light.heights_count.x * light.heights_count.y * 2 and light.heights_count.x > 50,
				light.heights_count)
		_check("and where it drips" , light.drips.size() == light.drip_falls.size() and light.drips.size() <= 700, light.drips.size())
		_check("a room is dry and the sky is not", light.rooms.any(func(room: AABB) -> bool: return light.is_covered(room.get_center()))
				and not light.is_covered(light.origin + light.size), light.rooms.size())


func _surfaces() -> void:
	var kinds := {
		Color(0.62, 0.63, 0.65): Surfaces.Kind.CONCRETE, Color(0.78, 0.7, 0.42): Surfaces.Kind.MARKER,
		Color(0.8, 0.71, 0.4): Surfaces.Kind.MARKER, Color(0.45, 0.6, 0.7): Surfaces.Kind.METAL,
		Color(0.72, 0.62, 0.48): Surfaces.Kind.WOOD, Color(0.62, 0.54, 0.44): Surfaces.Kind.WOOD,
		Color(0.68, 0.45, 0.41): Surfaces.Kind.CONCRETE, Color(0.42, 0.52, 0.68): Surfaces.Kind.CONCRETE}
	for color: Color in kinds:
		_check("%s is the right stuff" % color, Surfaces.kind_of(color) == kinds[color], Surfaces.Kind.find_key(Surfaces.kind_of(color)))
	# Fog would fill the whole square of a glow, also where nothing is drawn.
	var foggy: Array[String] = []
	for file: String in DirAccess.get_files_at("res://models"):
		if file.ends_with(".gdshader"):
			var code := FileAccess.get_file_as_string("res://models/" + file)
			if "blend_premul_alpha" in code and "fog_disabled" not in code:
				foggy.append(file)
	_check("fog leaves the glowing effects alone", foggy.is_empty(), foggy)


## Every setting shows equally much.
func _quality() -> void:
	var seen: Array[Array] = []
	for quality: int in GameSettings.Quality.values():
		GameSettings.choose(GameSettings.QUALITY, quality)
		_clear()
		_world = (load("res://world/spire.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		await process_frame
		var look := (_world.get_node(^"TestRig/WorldEnvironment") as WorldEnvironment).environment
		seen.append([look.fog_density, look.fog_light_color, look.tonemap_exposure, look.adjustment_contrast, look.volumetric_fog_density])
	GameSettings.choose(GameSettings.QUALITY, GameSettings.Quality.HIGH)
	_check("fog and brightness are the same on every quality", seen.all(func(one: Array) -> bool: return one == seen[0]), seen[0])
