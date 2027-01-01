class_name Atmosphere
extends Node3D
## Gives the map it is in its own light, sky and air, from the mood with the
## same name in world/moods. A map without one gets the neutral mood, and one
## with a choice of weathers has a mood for each. Only for show: it changes
## nothing about the match.

const MOODS: String = "res://world/moods/%s.tres"
const LIGHTS: String = "res://world/moods/%s_light.res"
const SKY: Shader = preload("res://world/atmosphere/sky.gdshader")
## Repeats of the cloud texture per second.
const DRIFT: float = 0.0035
## Added to the name of the map, by the number of the weather. See Maps.
const WEATHERS: Array[String] = ["", "_rain"]
const LAMP: Vector3 = Vector3(1.5, 0.07, 0.14)
## No light of the sun or the lamps is drawn sharper than this far away.
const MOST_SHADOW: float = 130.0
## Render layer of your own arms and weapon.
const OWN_LAYER: int = 2
## Points around the eye from where it looks for the sun.
const EYES: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.3, -0.25, 0.0), Vector3(-0.3, -0.25, 0.0), Vector3(0.1, -0.2, -0.6)]
## The strongest signs also shine on players and guns. At most this many, this
## many metres apart.
const MOST_GLOWS: int = 28
const GLOW_GAP: float = 4.5

@export var world: WorldEnvironment
@export var sun: DirectionalLight3D

var mood: MapMood
var light: MapLight

var _drift: float = 0.0
var _quality: int = -1
var _fogs: Array[FogVolume] = []
var _lamp_lights: Array[SpotLight3D] = []
var _glow_lights: Array[OmniLight3D] = []
var _motes: Motes
## The sun on your own arms and weapon. It has no shadows, or your own would lie
## on them. It is dimmed where the map keeps the sun from you.
var _own_sun: DirectionalLight3D = DirectionalLight3D.new()
var _own_share: float = 1.0
var _mirror: FloorMirror


func _ready() -> void:
	var map := owner.get_parent() if owner else get_parent()
	# Not by its name: tests read this script before "Net" exists.
	var net := get_node_or_null(^"/root/Net")
	var title := weather_title(map_title(map), net.weather if net else 0)
	mood = mood_of(title)
	var path := LIGHTS % title
	light = load(path) if ResourceLoader.exists(path) else null
	_set_sky()
	_set_sun()
	_set_picture()
	_set_light()
	_add_lamps()
	_add_glows(MapGlows.of(map))
	_add_haze()
	if light and mood.beams > 0.0:
		add_child(Beams.make(mood, light, MapGlows.of(map)))
	_add_drums()
	_add_ramp_lights()
	_motes = Motes.new()
	_motes.set_up(mood)
	add_child(_motes)
	if mood.rain > 0.0 and light and light.heights:
		var rain := Rain.new()
		rain.set_up(mood, light)
		add_child(rain)
	_follow_quality()


func _process(delta: float) -> void:
	_drift = fposmod(_drift + DRIFT * delta, 100.0)
	RenderingServer.global_shader_parameter_set(&"cloud_drift", _drift)
	if GameSettings.choice(GameSettings.QUALITY) != _quality:
		_follow_quality()
	_dim_own_sun(delta)


static func map_title(map: Node) -> String:
	return map.scene_file_path.get_file().get_basename() if map else ""


## The name of the mood and light for a map in a weather. Without a mood for
## that weather it is the one of the map.
static func weather_title(title: String, weather: int) -> String:
	var wanted := title + WEATHERS[clampi(weather, 0, WEATHERS.size() - 1)]
	return wanted if ResourceLoader.exists(MOODS % wanted) else title


static func mood_of(title: String) -> MapMood:
	var path := MOODS % title
	return load(path if ResourceLoader.exists(path) else MOODS % "neutral") as MapMood


# --- What the mood sets ---

func _set_sky() -> void:
	var material := ShaderMaterial.new()
	material.shader = SKY
	for value: StringName in [&"zenith", &"horizon", &"below", &"haze", &"clouds", &"cloud_color", &"sun_glow",
			&"sun_glow_strength", &"sun_size", &"sun_color", &"sun_energy", &"sky_light", &"cloud_sea",
			&"city_glow", &"city_glow_strength", &"city_glow_height"]:
		material.set_shader_parameter(value, mood.get(value))
	material.set_shader_parameter(&"sun_way", mood.sun_way())
	material.set_shader_parameter(&"grain", Surfaces.GRAIN)
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	world.environment.sky = sky


func _set_sun() -> void:
	sun.visible = mood.sun_energy > 0.0
	sun.light_color = mood.sun_color
	sun.light_energy = mood.sun_energy
	sun.look_at_from_position(sun.global_position, sun.global_position - mood.sun_way())
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = clampf(light.size.length() if light else 90.0, 60.0, MOST_SHADOW)
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.48
	sun.directional_shadow_fade_start = 0.9
	sun.light_volumetric_fog_energy = 4.0
	sun.light_cull_mask = 0xFFFFF & ~OWN_LAYER
	_own_sun.visible = sun.visible
	_own_sun.light_cull_mask = OWN_LAYER
	_own_sun.light_color = mood.sun_color
	_own_sun.light_energy = mood.sun_energy
	_own_sun.light_volumetric_fog_energy = 0.0
	_own_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_own_sun.top_level = true
	add_child(_own_sun)
	_own_sun.global_basis = sun.global_basis


func _dim_own_sun(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not sun.visible:
		return
	var space := get_world_3d().direct_space_state
	var free := 0.0
	for place: Vector3 in EYES:
		var from := camera.global_transform * place
		var ray := PhysicsRayQueryParameters3D.create(from, from + mood.sun_way() * MOST_SHADOW, MovementMotor.WORLD_MASK)
		if space.intersect_ray(ray).is_empty():
			free += 1.0 / EYES.size()
	_own_share = lerpf(_own_share, free, 1.0 - exp(-14.0 * delta))
	_own_sun.light_energy = mood.sun_energy * _own_share


func _set_picture() -> void:
	var look := world.environment
	look.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	look.tonemap_mode = Environment.TONE_MAPPER_AGX
	look.tonemap_exposure = mood.exposure
	look.fog_enabled = mood.fog > 0.0
	look.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	look.fog_density = -log(1.0 - mood.fog) / 100.0
	look.fog_light_color = mood.fog_color
	look.fog_light_energy = 1.0
	look.fog_sun_scatter = mood.sun_scatter
	look.fog_aerial_perspective = 0.0
	look.fog_sky_affect = 0.0
	look.adjustment_enabled = true
	look.adjustment_contrast = mood.contrast
	look.adjustment_saturation = mood.saturation
	look.adjustment_color_correction = _grade()
	RenderingServer.global_shader_parameter_set(&"wetness", mood.wetness)
	RenderingServer.global_shader_parameter_set(&"player_light_scale", Vector2(mood.player_light, mood.player_rim))


## A curve for each colour, that tints the dark and the bright parts.
func _grade() -> GradientTexture1D:
	var curve := Gradient.new()
	var dark := Color(0.25, 0.25, 0.25) + (mood.shadow_tint - Color(0.5, 0.5, 0.5)) * 0.25
	var bright := Color(0.75, 0.75, 0.75) + (mood.bright_tint - Color(0.5, 0.5, 0.5)) * 0.25
	dark.a = 1.0
	bright.a = 1.0
	curve.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	curve.offsets = [0.0, 0.25, 0.75, 1.0]
	curve.colors = [Color.BLACK, dark, bright, Color.WHITE]
	var picture := GradientTexture1D.new()
	picture.gradient = curve
	picture.use_hdr = true
	return picture


func _set_light() -> void:
	RenderingServer.global_shader_parameter_set(&"light_volume_on", 1.0 if light else 0.0)
	if light == null:
		return
	RenderingServer.global_shader_parameter_set(&"light_volume_origin", light.origin)
	RenderingServer.global_shader_parameter_set(&"light_volume_size", light.size)
	RenderingServer.global_shader_parameter_set(&"light_volume_color", light.color_picture())
	RenderingServer.global_shader_parameter_set(&"light_volume_side", light.side_picture())


# --- What stands in the map ---

## Slim bars under the roofs. Their light on the walls is in the light volume,
## so the real lights here only have to reach players and guns.
func _add_lamps() -> void:
	if light == null or mood.lamp_energy <= 0.0 or light.lamps.is_empty():
		return
	if mood.lamp_bars:
		var glow := _shining(mood.lamp_color, 2.6)
		var frame := StandardMaterial3D.new()
		frame.albedo_color = Color(0.05, 0.05, 0.055)
		frame.roughness = 0.5
		frame.metallic = 0.6
		_bars(light.lamps, LAMP, Vector3.DOWN * LAMP.y * 0.5, frame)
		_bars(light.lamps, Vector3(LAMP.x - 0.06, 0.02, LAMP.z - 0.05), Vector3.DOWN * (LAMP.y + 0.005), glow)
	for spot: Vector3 in light.lamps:
		var lamp := SpotLight3D.new()
		lamp.light_color = mood.lamp_color
		lamp.light_energy = mood.lamp_energy * 0.8
		lamp.spot_range = 6.5
		lamp.spot_angle = 68.0
		lamp.spot_angle_attenuation = 0.8
		lamp.light_cull_mask = 0xFFFFF & ~(GrayboxBlock.LAYER | MapModel.CLUTTER_LAYER | FloorMirror.MODEL_LAYER)
		lamp.light_volumetric_fog_energy = 2.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 30.0
		lamp.distance_fade_length = 10.0
		add_child(lamp)
		lamp.global_position = spot + Vector3.DOWN * 0.12
		lamp.global_rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		_lamp_lights.append(lamp)


## The light of the signs on the walls is in the light volume too. These only
## tint players and guns, strongest first.
func _add_glows(glows: MapGlows) -> void:
	if light == null or glows == null or mood.glow_energy <= 0.0:
		return
	var order: Array = range(glows.spots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return glows.colors[a].a > glows.colors[b].a or (glows.colors[a].a == glows.colors[b].a and a < b))
	var taken: Array[Vector3] = []
	for i: int in order:
		var spot := glows.to_global(glows.spots[i])
		if taken.size() >= MOST_GLOWS:
			break
		if taken.any(func(other: Vector3) -> bool: return other.distance_to(spot) < GLOW_GAP):
			continue
		taken.append(spot)
		var color := glows.colors[i]
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(color, 1.0)
		lamp.light_energy = mood.glow_energy * color.a * 0.8
		lamp.light_specular = 0.6
		lamp.omni_range = minf(MapGlows.reach(color.a), 9.0)
		lamp.omni_attenuation = 1.0
		lamp.light_cull_mask = 0xFFFFF & ~(GrayboxBlock.LAYER | MapModel.CLUTTER_LAYER | FloorMirror.MODEL_LAYER)
		lamp.light_volumetric_fog_energy = 1.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 26.0
		lamp.distance_fade_length = 8.0
		add_child(lamp)
		lamp.global_position = spot
		_glow_lights.append(lamp)


func _bars(spots: PackedVector3Array, size: Vector3, move: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = box
	many.instance_count = spots.size()
	for i: int in spots.size():
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i] + move))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.top_level = true
	add_child(shown)
	shown.global_transform = Transform3D.IDENTITY


static func _shining(color: Color, strength: float) -> StandardMaterial3D:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = color
	glow.emission_enabled = true
	glow.emission = color
	glow.emission_energy_multiplier = strength
	return glow


## Thin air in the rooms, where it shows shafts of light, and mist on the ground.
func _add_haze() -> void:
	if light == null:
		return
	if mood.room_haze > 0.0:
		for room: AABB in light.rooms:
			_add_fog(room.grow(0.4), mood.room_haze, 0.0)
	if mood.mist > 0.0:
		var ground := AABB(light.origin, light.size)
		ground.position.y = -0.5
		ground.size.y = mood.mist_height
		_add_fog(ground, mood.mist, 0.9)


func _add_fog(space: AABB, density: float, falloff: float) -> void:
	var air := FogMaterial.new()
	air.density = density
	air.albedo = Color.WHITE
	air.edge_fade = 0.25
	air.height_falloff = falloff
	var fog := FogVolume.new()
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog.size = space.size
	fog.material = air
	fog.top_level = true
	add_child(fog)
	fog.global_position = space.get_center()
	_fogs.append(fog)


## Washing machines in the shops, in front of the flat ones of the map's model.
func _add_drums() -> void:
	if light == null or light.drums.is_empty():
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(0.64, 0.74)
	quad.center_offset = Vector3(0.0, 0.10, 0.0)
	var look := ShaderMaterial.new()
	look.shader = preload("res://world/neon_drum.gdshader")
	quad.material = look
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = light.drums.size()
	for i: int in light.drums.size():
		many.set_instance_transform(i, light.drums[i])
		many.set_instance_color(i, light.drum_colors[i].srgb_to_linear())
		many.set_instance_custom_data(i, Color(fposmod(i * 0.618034, 1.0), 0.0, 0.0))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.layers = GrayboxBlock.LAYER | FloorMirror.MODEL_LAYER
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.top_level = true
	add_child(shown)


func _add_ramp_lights() -> void:
	if mood.ramp_lights == Color(0, 0, 0):
		return
	var glow := _shining(mood.ramp_lights, 1.6)
	for ramp: Node in (owner.get_parent() if owner else get_parent()).find_children("*", "StaticBody3D", true, false):
		if not ramp is SurfRamp:
			continue
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var line: PackedVector3Array = ramp.line
		for i: int in line.size() - 1:
			var way := (line[i + 1] - line[i]).normalized()
			var across := way.cross(Vector3.UP).normalized() * 0.05
			var up := Vector3.UP * 0.02
			for corner: Vector3 in [line[i] - across, line[i + 1] + across, line[i] + across,
					line[i] - across, line[i + 1] - across, line[i + 1] + across]:
				tool.add_vertex(corner + up)
		var strip := MeshInstance3D.new()
		strip.mesh = tool.commit()
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		strip.material_override = glow
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.top_level = true
		add_child(strip)
		strip.global_transform = ramp.global_transform


# --- Quality ---

## Only things that show nobody more or less than others may differ here.
func _follow_quality() -> void:
	_quality = GameSettings.choice(GameSettings.QUALITY)
	var low := _quality == GameSettings.Quality.LOW
	var high := _quality == GameSettings.Quality.HIGH
	var look := world.environment
	look.ssao_enabled = not low
	look.ssao_radius = 1.1
	look.ssao_intensity = 2.2
	look.ssao_light_affect = 0.12
	look.ssil_enabled = high
	look.ssil_radius = 4.0
	look.ssil_intensity = 0.7
	look.glow_enabled = not low
	look.glow_intensity = mood.bloom
	look.glow_strength = mood.bloom_spread
	look.glow_bloom = 0.0
	look.glow_hdr_threshold = mood.bloom_from
	look.glow_hdr_scale = mood.bloom_ease
	for i: int in mood.bloom_sizes.size():
		look.set_glow_level(i, mood.bloom_sizes[i])
	look.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	look.volumetric_fog_enabled = not low and not _fogs.is_empty()
	look.volumetric_fog_density = 0.0
	look.volumetric_fog_length = 48.0
	look.volumetric_fog_anisotropy = 0.35
	look.volumetric_fog_ambient_inject = 0.25
	look.volumetric_fog_gi_inject = 0.0
	for fog: FogVolume in _fogs:
		fog.visible = not low
	for lamp: SpotLight3D in _lamp_lights:
		lamp.visible = not low
	for lamp: OmniLight3D in _glow_lights:
		lamp.visible = not low
	_motes.emitting = not low
	_motes.visible = not low
	_mirror = FloorMirror.follow(self, _mirror)
	sun.shadow_enabled = true
	# Shadows that soften with distance (light_angular_distance) show as speckle
	# without TAA, so they stay off.
	sun.light_angular_distance = 0.0
	sun.shadow_blur = 1.0 if high else 1.2
	RenderingServer.directional_shadow_atlas_set_size(2048 if low else 4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
			RenderingServer.SHADOW_QUALITY_SOFT_LOW if low else (
			RenderingServer.SHADOW_QUALITY_SOFT_HIGH if high else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM))
	get_viewport().msaa_3d = Viewport.MSAA_2X if low else Viewport.MSAA_4X
