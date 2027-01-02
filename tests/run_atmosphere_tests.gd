extends GameTest
## Checks the light and air of every map, in every weather.
## Groups: moods fairness surfaces quality weather mirror

const MAPS: Array[String] = ["arena", "twin_keeps", "spire", "foundry", "slipstream", "skyring", "thornwick", "brutal", "azulejo",
	"monolith", "paperwest", "inkwash", "afterglow", "mirage", "sunken", "neon", "neon_rain",
	"thornwick_open", "thornwick_bomb", "brutal_open", "brutal_bomb", "neon_open", "neon_open_rain", "neon_bomb", "neon_bomb_rain"]
## The ones above that are another weather of a map.
const RAINY: Array[String] = ["neon_rain", "neon_open_rain", "neon_bomb_rain"]


func _groups() -> Dictionary[String, Callable]:
	return {"moods": _moods, "fairness": _fairness, "surfaces": _surfaces, "quality": _quality, "weather": _weather, "mirror": _mirror}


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


## Real mirrors in the wet street: only in rain, not on Low, and they show nobody
## who is not in sight anyway.
func _mirror() -> void:
	var net := root.get_node(^"Net")
	for case: Array in [["neon", 1, GameSettings.Quality.HIGH, true], ["neon", 1, GameSettings.Quality.MEDIUM, true],
			["neon", 1, GameSettings.Quality.LOW, false], ["neon", 0, GameSettings.Quality.HIGH, false], ["spire", 1, GameSettings.Quality.HIGH, false]]:
		GameSettings.choose(GameSettings.QUALITY, case[2])
		net.weather = case[1]
		_clear()
		_world = (load("res://world/%s.tscn" % case[0]) as PackedScene).instantiate()
		root.add_child(_world)
		await process_frame
		_check("%s, weather %d, quality %s: %s" % [case[0], case[1], GameSettings.Quality.find_key(case[2]), "a mirror" if case[3] else "no mirror"],
				(_find_mirror() != null) == case[3], _find_mirror())
	GameSettings.choose(GameSettings.QUALITY, GameSettings.Quality.HIGH)
	net.weather = 1
	_clear()
	_world = (load("res://world/neon.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	await process_frame
	var mirror := _find_mirror()
	var eye := Camera3D.new()
	_world.add_child(eye)
	eye.look_at_from_position(Vector3(0.0, 1.7, 13.0), Vector3(0.0, 1.0, 0.0))
	eye.make_current()
	mirror.show_to(eye)
	_check("it is drawn while the street is in view", mirror.picture.render_target_update_mode == SubViewport.UPDATE_ALWAYS, mirror.picture.size)
	var copy := mirror.find_children("*", "MeshInstance3D", true, false)
	_check("only the mirror sees its copy of the map", not copy.is_empty() and copy.all(func(part: MeshInstance3D) -> bool: return part.layers & eye.cull_mask == 0), copy.size())
	var unlit := (_world.find_children("*", "SpotLight3D", true, false) + _world.find_children("*", "OmniLight3D", true, false)).filter(func(lamp: Light3D) -> bool: return lamp.light_cull_mask & FloorMirror.MODEL_LAYER != 0 and _world.get_node(^"TestRig/Atmosphere").is_ancestor_of(lamp))
	_check("and the lamps leave it alone", unlit.is_empty(), unlit.size())
	var below := FloorMirror.mirrored(eye.global_transform)
	_check("from as far below the street", below.origin.is_equal_approx(Vector3(0.0, -1.7, 13.0)) and below.basis.determinant() > 0.0, below.origin)
	eye.look_at(eye.global_position + Vector3(0.0, 2.0, -1.0))
	mirror.show_to(eye)
	_check("and not while you look up", mirror.picture.render_target_update_mode == SubViewport.UPDATE_DISABLED, "")
	eye.look_at_from_position(Vector3(0.0, 40.0, 13.0), Vector3.ZERO)
	mirror.show_to(eye)
	_check("or from high above", mirror.picture.render_target_update_mode == SubViewport.UPDATE_DISABLED, "")
	var dummy := get_first_node_in_group(&"dummies") as CharacterBody3D
	dummy.process_mode = Node.PROCESS_MODE_DISABLED
	dummy.global_position = Vector3(-4.0, 0.0, 6.0)
	for behind: bool in [false, true]:
		# A house wall is between them the second time.
		eye.look_at_from_position(Vector3(-40.0, 1.7, 6.0) if behind else Vector3(-3.0, 1.7, 11.0), dummy.global_position)
		for i: int in 12:
			await physics_frame
		var bodies := dummy.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool: return part.layers & 1 != 0)
		var shown := bodies.filter(func(part: MeshInstance3D) -> bool: return part.layers & FloorMirror.LAYER != 0)
		_check("a player %s" % ("behind a wall is not in it" if behind else "in sight is in it"), not bodies.is_empty() and shown.size() == (0 if behind else bodies.size()),
				"%d of %d parts" % [shown.size(), bodies.size()])
	var own := (_world.get_node(^"TestRig/Player") as Node).find_children("*", "MeshInstance3D", true, false)
	_check("your own body and arms are not", own.all(func(part: MeshInstance3D) -> bool: return part.layers & FloorMirror.LAYER == 0), own.size())
	net.weather = 0


func _find_mirror() -> FloorMirror:
	for child: Node in _world.get_node(^"TestRig/Atmosphere").get_children():
		if child is FloorMirror:
			return child
	return null
