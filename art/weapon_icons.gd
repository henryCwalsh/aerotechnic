extends SceneTree
## Takes the white weapon silhouettes of the kill feed from the real models.
## Needs a window:
##   godot --path . -s art/weapon_icons.gd

const HEIGHT: int = 96
## Bigger, then scaled down, so the edges are smooth.
const MORE: int = 4
## Model, how far it is rolled in degrees, its Kit and the file name. A Vector3 is
## how it is turned instead, for what is not seen from the side.
const SHOTS: Array[Array] = [
	["res://models/rifle.tscn", 0.0, 0, "gun"],
	["res://models/katana.tscn", -90.0, 1, "sword"],
	["res://models/sniper.tscn", 0.0, 4, "sniper"],
	["res://models/shotgun.tscn", 0.0, 5, "shotgun"],
	["res://models/deagle.tscn", 0.0, 7, "deagle"],
	["res://models/grimoire.tscn", Vector3(48, 0, 0), 8, "grimoire"],
	["res://models/railgun.tscn", 0.0, 9, "railgun"],
	["res://models/uzi.tscn", 0.0, 10, "uzis"],
	["res://models/shuriken.tscn", Vector3(90, 0, 0), 11, "shuriken"],
	["res://models/golden_gun.tscn", 0.0, 12, "golden"],
	["res://models/bola.tscn", Vector3.ZERO, 13, "bola"],
	["res://models/dagger.tscn", -90.0, -1, "dagger"],
]


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://ui/weapon_icons")
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	for shot: Array in SHOTS:
		var view := SubViewport.new()
		view.own_world_3d = true
		view.transparent_bg = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var model := (load(shot[0]) as PackedScene).instantiate() as Node3D
		for extra: NodePath in [^"Shell", ^"Case"]:  # The empty one that flies out.
			if model.has_node(extra):
				model.get_node(extra).free()
		for part: Array in [[^"Scope", 6], [^"Sight", 5]]:
			if shot[0].contains("shotgun") and model.has_node(part[0]) and shot[2] != part[1]:
				model.get_node(part[0]).free()
		view.add_child(model)
		if model.has_node(^"CoverLeft"):  # A gap down the middle, or a book is only a sheet.
			for extra: String in ["Spine", "Ribbon", "Clasp", "Page1", "Page2"]:
				(model.find_child(extra) as Node3D).hide()
			for half: NodePath in [^"CoverLeft", ^"PagesLeft", ^"CoverRight", ^"PagesRight"]:
				(model.get_node(half) as Node3D).position.x += -0.004 if String(half).ends_with("Left") else 0.004
		for i: int in 3:  # The balls of a bola side by side.
			if model.has_node("Cord%d" % (i + 1)):
				(model.get_node("Cord%d" % (i + 1)) as Node3D).basis = Basis(Vector3.BACK, (i - 1) * 0.6)
		# Pointing right, at whoever was killed.
		model.basis = (Basis.from_euler(shot[1] * PI / 180.0) if shot[1] is Vector3
				else Basis(Vector3.BACK, deg_to_rad(shot[1])) * Basis(Vector3.UP, deg_to_rad(-90.0)))
		var box := AABB()
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if not part.is_visible_in_tree():
				continue
			part.material_override = white
			var bounds := part.global_transform * part.get_aabb()
			box = bounds if box.size == Vector3.ZERO else box.merge(bounds)
		var wide := maxf(box.size.x / box.size.y, 1.0)
		view.size = Vector2i(roundi(HEIGHT * wide), HEIGHT) * MORE
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = box.size.y
		view.add_child(camera)
		camera.position = box.get_center() + Vector3(0, 0, 3)
		camera.current = true
		for i: int in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture.resize(view.size.x / MORE, HEIGHT, Image.INTERPOLATE_LANCZOS)
		for y: int in picture.get_height():
			for x: int in picture.get_width():
				picture.set_pixel(x, y, Color(1, 1, 1, picture.get_pixel(x, y).a))
		picture.save_png("res://ui/weapon_icons/%s.png" % shot[3])
		print(shot[3], " ", picture.get_size(), " ", box.size)
		view.free()
	quit()
