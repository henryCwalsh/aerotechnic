class_name FloorMirror
extends Node
## What the wet street of a map mirrors: the same world once more, small and
## cheap, seen from as far below the street as the eye is above it. The picture
## stands upright, so wet.gdshaderinc reads it from the bottom up. Floors only
## have a top, so nothing below the street is in the way.
##
## Only for show, and not on Low. So it must tell nobody more than Low does: a
## player is in the picture only while the eye also sees them directly.

const SOFT: Shader = preload("res://world/atmosphere/mirror_soft.gdshader")
## Height of the street, as in wet.gdshaderinc. Higher floors keep the cheap version.
const STREET: float = 0.0
## Layer of what is mirrored besides the map itself. Lights, rain, effects and
## your own arms and body are not on it.
const LAYER: int = 1 << 5
## A rough copy of the map, in a few big pieces, that only the mirror sees. The real
## one has so many that drawing it twice costs the processor too much. What has no
## copy, like the skyline, is on this layer besides its own.
const MODELS: String = "res://models/maps/%s_mirror.glb"
const MODEL_LAYER: int = 1 << 11
## Share of the screen's width and height, by quality. None on Low.
const SIZES: Dictionary[int, float] = {GameSettings.Quality.HIGH: 0.67, GameSettings.Quality.MEDIUM: 0.5}
## Height of the blurred copy in dots. It has the shape of the screen.
const SOFT_HEIGHT: float = 200.0
## It fades away while the eye is this high over the street.
const FADE_FROM: float = 16.0
const FADE_TO: float = 22.0
## Places on a player that may be seen, over their feet.
const SEEN_AT: Array[float] = [1.6, 1.0, 0.3]
const WORLD_MASK: int = 1

var share: float = 0.5
var picture: SubViewport = SubViewport.new()

## A blurred copy, for rough ground. The picture is a child of it, so that it is
## drawn first.
var _soft: SubViewport = SubViewport.new()
var _blur: ColorRect = ColorRect.new()
var _camera: Camera3D = Camera3D.new()
var _turn: int = 0
var _model: MapModel


## The one that a map should have now, or null. Only a wet map has one.
static func follow(air: Atmosphere, old: FloorMirror) -> FloorMirror:
	if old:
		old.free()
	var quality := GameSettings.choice(GameSettings.QUALITY)
	if air.mood.wetness <= 0.0 or not SIZES.has(quality):
		return null
	var mirror := FloorMirror.new()
	mirror.share = SIZES[quality]
	mirror._set_up(air.world.environment)
	air.add_child(mirror)
	var rig := air.owner if air.owner else air
	mirror._add_from(rig.get_parent(), rig)
	return mirror


func _set_up(world: Environment) -> void:
	# After everything that moves the camera.
	process_priority = 1000
	for view: SubViewport in [_soft, picture]:
		# Brighter than white stays so: it is light, not a finished picture.
		view.use_hdr_2d = true
		view.gui_disable_input = true
		view.positional_shadow_atlas_size = 0
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Thin tubes would fall apart into dots without it.
	picture.msaa_3d = Viewport.MSAA_4X
	picture.mesh_lod_threshold = 4.0
	_soft.disable_3d = true
	var look := Environment.new()
	look.background_mode = Environment.BG_SKY
	# Its own copy. Two pictures that share one sky make Godot work out the light of
	# that sky again for both, on every frame, which costs more than all the rest.
	look.sky = Sky.new()
	look.sky.sky_material = world.sky.sky_material.duplicate()
	look.sky.radiance_size = Sky.RADIANCE_SIZE_32
	look.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	look.fog_enabled = world.fog_enabled
	look.fog_mode = world.fog_mode
	look.fog_density = world.fog_density
	look.fog_light_color = world.fog_light_color
	look.fog_sky_affect = world.fog_sky_affect
	_camera.environment = look
	_camera.cull_mask = GrayboxBlock.LAYER | LAYER
	var drawn_out := ShaderMaterial.new()
	drawn_out.shader = SOFT
	drawn_out.set_shader_parameter(&"sharp", picture.get_texture())
	_blur.material = drawn_out
	picture.add_child(_camera)
	_soft.add_child(picture)
	_soft.add_child(_blur)
	add_child(_soft)


func _ready() -> void:
	_camera.make_current()
	RenderingServer.global_shader_parameter_set(&"floor_mirror", picture.get_texture())
	RenderingServer.global_shader_parameter_set(&"floor_mirror_soft", _soft.get_texture())


func _exit_tree() -> void:
	show_to(null)


## Things that belong to the map but are not in its model, like the traffic.
func _add_from(map: Node, but: Node) -> void:
	var file := MODELS % Atmosphere.map_title(map)
	if ResourceLoader.exists(file):
		_model = MapModel.new()
		_model.shadows = false
		_model.add_child((load(file) as PackedScene).instantiate())
		add_child(_model)
		for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			part.layers = MODEL_LAYER
		_camera.cull_mask = MODEL_LAYER | LAYER
	for part: GeometryInstance3D in map.find_children("*", "GeometryInstance3D", true, false):
		if part.layers & 1 and not but.is_ancestor_of(part):
			part.layers |= LAYER


func _process(_delta: float) -> void:
	show_to(get_viewport().get_camera_3d())


## Nothing is drawn while there is no street to see.
func show_to(eye: Camera3D) -> void:
	var strength := _strength(eye)
	var mode := SubViewport.UPDATE_ALWAYS if strength > 0.0 else SubViewport.UPDATE_DISABLED
	picture.render_target_update_mode = mode
	_soft.render_target_update_mode = mode
	if _model:
		_model.visible = strength > 0.0
		if eye:
			eye.cull_mask &= ~MODEL_LAYER
	if strength <= 0.0:
		RenderingServer.global_shader_parameter_set(&"floor_mirror_eye", Vector4.ZERO)
		return
	var screen := eye.get_viewport().get_visible_rect().size
	_resize(picture, screen * share)
	_resize(_soft, screen * SOFT_HEIGHT / screen.y)
	_blur.size = _soft.size
	var place := eye.get_camera_transform()
	RenderingServer.global_shader_parameter_set(&"floor_mirror_eye", Vector4(place.origin.x, place.origin.y, place.origin.z, strength))
	_camera.fov = eye.fov
	_camera.keep_aspect = eye.keep_aspect
	_camera.near = eye.near
	_camera.far = eye.far
	_camera.global_transform = mirrored(place)


static func _resize(view: SubViewport, wanted: Vector2) -> void:
	var dots := Vector2i(wanted.round()).maxi(2)
	if view.size != dots:
		view.size = dots


## Turned upside down twice: in the world by the mirror, and in the picture.
static func mirrored(eye: Transform3D) -> Transform3D:
	var flip := Basis.from_scale(Vector3(1.0, -1.0, 1.0))
	return Transform3D(flip * eye.basis.orthonormalized() * flip, Vector3(eye.origin.x, 2.0 * STREET - eye.origin.y, eye.origin.z))


## 0 if no street can be on the screen.
func _strength(eye: Camera3D) -> float:
	if eye == null or not eye.is_inside_tree() or eye.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return 0.0
	var above := eye.global_position.y - STREET
	if above <= 0.05:
		return 0.0
	var screen := eye.get_viewport().get_visible_rect().size
	var lowest := 1.0
	for corner: Vector2 in [Vector2.ZERO, Vector2(screen.x, 0.0), Vector2(0.0, screen.y), screen]:
		lowest = minf(lowest, eye.project_ray_normal(corner).y)
	return 1.0 - smoothstep(FADE_FROM, FADE_TO, above) if lowest < 0.0 else 0.0


# --- Players ---

## Looks after one of them each tick.
func _physics_process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var others := get_tree().get_nodes_in_group(&"players") + get_tree().get_nodes_in_group(&"dummies")
	if eye == null or others.is_empty():
		return
	_turn = (_turn + 1) % others.size()
	var one := others[_turn] as CollisionObject3D
	if one == null:
		return
	# Your own would be a body without the arms you see.
	var shown := not one.is_in_group(&"local_player") and is_seen(eye, one)
	for part: GeometryInstance3D in one.find_children("*", "MeshInstance3D", true, false):
		if part.layers & 1:
			part.layers = (part.layers | LAYER) if shown else (part.layers & ~LAYER)


static func is_seen(eye: Camera3D, one: CollisionObject3D) -> bool:
	var space := eye.get_world_3d().direct_space_state
	for height: float in SEEN_AT:
		var ray := PhysicsRayQueryParameters3D.create(eye.global_position, one.global_position + Vector3.UP * height, WORLD_MASK)
		if space.intersect_ray(ray).is_empty():
			return true
	return false
