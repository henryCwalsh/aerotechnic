@tool
extends EditorScenePostImport
## Gives each arm a cheap copy for other players who are far away. It is made
## from whatever hands are in arms.glb, each time that file is imported, so new
## hands need no work here. The copy stays hidden until BodyModel.wear().
## It has two surfaces: the sleeve, which takes the player's colour, and all the
## rest in one, with the colours painted on.

const TRIANGLES: int = 1500
const SLEEVE_TRIANGLES: int = 1000
const SLEEVE: String = "arm_sleeve"
## Points closer than this become one, in metres, so seams and the thin hems do
## not stay behind: those keep Godot from making it simple without losing fingers.
const WELD: float = 0.0025
## As in models/materials. Written here because those may not be imported yet.
const COLORS: Dictionary[String, Color] = {
	"arm_glove": Color(0.18, 0.175, 0.17), "arm_guard": Color(0.075, 0.077, 0.08),
	"arm_strap": Color(0.11, 0.112, 0.118),
}
## Where this picture is half clear or more, the glove is bare skin.
const GLOVE_PICTURE: String = "res://models/textures/arm_glove_color.png"
const SKIN := Color(0.61, 0.44, 0.35)


func _post_import(scene: Node) -> Object:
	for near: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not near.get_parent() is Skeleton3D:
			continue
		var far := MeshInstance3D.new()
		far.name = near.name + "Far"
		far.mesh = _cheap(near.mesh as ArrayMesh)
		far.skin = near.skin
		far.transform = near.transform
		far.visible = false
		# Last, because the first child has to stay the real arm.
		near.get_parent().add_child(far)
		far.owner = scene
		far.skeleton = near.skeleton
	return scene


func _cheap(mesh: ArrayMesh) -> ArrayMesh:
	var sleeve := _Points.new()
	var rest := _Points.new()
	var picture := Image.load_from_file(ProjectSettings.globalize_path(GLOVE_PICTURE))
	for i: int in mesh.get_surface_count():
		var title := mesh.surface_get_name(i)
		if title.is_empty() and mesh.surface_get_material(i):
			title = mesh.surface_get_material(i).resource_name
		(sleeve if title == SLEEVE else rest).add(mesh.surface_get_arrays(i), COLORS.get(title, COLORS["arm_glove"]) as Color,
				picture if title == "arm_glove" else null)
	var painted := StandardMaterial3D.new()
	painted.resource_name = "arm_far"
	painted.vertex_color_use_as_albedo = true
	painted.vertex_color_is_srgb = true
	painted.roughness = 0.75
	var made := ArrayMesh.new()
	for part: _Points in [sleeve, rest]:
		if part.triangles.is_empty():
			continue
		var lods: Dictionary = {}
		var arrays := _fewer(part.arrays(), lods, SLEEVE_TRIANGLES if part == sleeve else TRIANGLES)
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, part.flags)
		var last := made.get_surface_count() - 1
		made.surface_set_name(last, SLEEVE if part == sleeve else "arm_far")
		if part == rest:
			made.surface_set_material(last, painted)
	return made


## Takes the finest of Godot's own simpler versions that is cheap enough, and
## leaves out the points it does not use. The even simpler ones go into lods.
func _fewer(arrays: Array, lods: Dictionary, most: int) -> Array:
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	importer.generate_lods(60.0, 25.0, [])
	var chosen: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i: int in importer.get_surface_lod_count(0):
		if chosen.size() / 3 <= most:
			lods[importer.get_surface_lod_size(0, i)] = importer.get_surface_lod_indices(0, i)
		else:
			chosen = importer.get_surface_lod_indices(0, i)
	var from := importer.get_surface_arrays(0)
	var places: Dictionary[int, int] = {}
	var picked := _renumber(chosen, places)
	for size: float in lods:
		lods[size] = _renumber(lods[size], places)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_INDEX] = picked
	var count := (from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var all: Variant = from[kind]
		if all == null:
			continue
		var each: int = all.size() / count
		var few: Variant = all.duplicate()
		few.resize(places.size() * each)
		for old: int in places:
			for k: int in each:
				few[places[old] * each + k] = all[old * each + k]
		out[kind] = few
	return out


static func _renumber(triangles: PackedInt32Array, places: Dictionary[int, int]) -> PackedInt32Array:
	var out := PackedInt32Array()
	for old: int in triangles:
		if not places.has(old):
			places[old] = places.size()
		out.append(places[old])
	return out


## Triangles from several surfaces, with points in the same place made one.
class _Points:
	var spots: Dictionary[Vector4i, int] = {}
	var points: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var colors: PackedColorArray = []
	var uvs: PackedVector2Array = []
	var bones: PackedInt32Array = []
	var weights: PackedFloat32Array = []
	var triangles: PackedInt32Array = []
	var flags: int = 0

	func add(from: Array, glove: Color, picture: Image) -> void:
		var its_points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
		var its_normals: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
		var its_bones: PackedInt32Array = from[Mesh.ARRAY_BONES]
		var its_weights: PackedFloat32Array = from[Mesh.ARRAY_WEIGHTS]
		var its_uvs: Variant = from[Mesh.ARRAY_TEX_UV]
		var its_places: Variant = from[Mesh.ARRAY_CUSTOM0] if picture else null
		var wide: int = its_places.size() / its_points.size() if its_places else 0
		var each := its_bones.size() / its_points.size()
		if each == 8:
			flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var now := PackedInt32Array()
		now.resize(its_points.size())
		for i: int in its_points.size():
			var color := glove
			if wide:
				var at := (Vector2(its_places[i * wide], its_places[i * wide + 1]) * Vector2(picture.get_size())).clamp(Vector2.ZERO, Vector2(picture.get_size() - Vector2i.ONE))
				color = SKIN if picture.get_pixelv(Vector2i(at)).a > 0.5 else glove
			var spot := Vector3i((its_points[i] / WELD).round())
			var key := Vector4i(spot.x, spot.y, spot.z, color.to_rgba32())
			if not spots.has(key):
				spots[key] = points.size()
				points.append(its_points[i])
				normals.append(Vector3.ZERO)
				colors.append(color)
				uvs.append((its_uvs as PackedVector2Array)[i] if its_uvs else Vector2.ZERO)
				bones.append_array(its_bones.slice(i * each, (i + 1) * each))
				weights.append_array(its_weights.slice(i * each, (i + 1) * each))
			now[i] = spots[key]
			normals[now[i]] += its_normals[i]
		var its_triangles: PackedInt32Array = from[Mesh.ARRAY_INDEX]
		for i: int in range(0, its_triangles.size(), 3):
			var a := now[its_triangles[i]]
			var b := now[its_triangles[i + 1]]
			var c := now[its_triangles[i + 2]]
			if a != b and b != c and c != a:
				triangles.append_array([a, b, c])

	func arrays() -> Array:
		for i: int in normals.size():
			normals[i] = normals[i].normalized() if normals[i].length() > 0.01 else Vector3.UP
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = points
		out[Mesh.ARRAY_NORMAL] = normals
		out[Mesh.ARRAY_COLOR] = colors
		out[Mesh.ARRAY_TEX_UV] = uvs
		out[Mesh.ARRAY_BONES] = bones
		out[Mesh.ARRAY_WEIGHTS] = weights
		out[Mesh.ARRAY_INDEX] = triangles
		return out
