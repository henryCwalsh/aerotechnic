extends SceneTree
## Makes the pictures of the maps in the menu: ui/maps/<name of the scene>.webp.
##   godot --path . -s art/map_cards.gd -- arena spire
## Without names it makes all that have a view here. "soft" as a name makes the textures
## smaller: with it a computer without a graphics card takes seconds instead of minutes.

const SIZE: Vector2i = Vector2i(896, 392)
const CARD: Vector2i = Vector2i(512, 224)
## From where, at what, and the field of view.
const VIEWS: Dictionary[String, Array] = {
	"arena": [Vector3(15, 7.5, 26), Vector3(-1, 1.5, 0), 62.0],
	"twin_keeps": [Vector3(19, 9, 22), Vector3(0, 2.5, -14), 62.0],
	"spire": [Vector3(21, 6, 23), Vector3(0, 7.5, 0), 62.0],
	"foundry": [Vector3(3, 6.4, 19), Vector3(-2, 2, -6), 70.0],
	"slipstream": [Vector3(24, 15, 42), Vector3(-4, 3, -8), 62.0],
	"skyring": [Vector3(13, 9, 21), Vector3(-2, 7.5, -37), 55.0],
	"thornwick": [Vector3(13, 6.5, 22), Vector3(-4, 8, -37), 62.0],
	"azulejo": [Vector3(6.2, 4.2, 10.6), Vector3(-6, 3.0, -9), 66.0],
	"brutal": [Vector3(11, 5.5, 25), Vector3(-4, 7, -30), 62.0],
	"monolith": [Vector3(-12.2, 4.2, 15.4), Vector3(3, 6.2, -2), 66.0],
	"paperwest": [Vector3(4, 4.5, 26), Vector3(-2, 3, -4), 66.0],
	"inkwash": [Vector3(12.6, 3.2, -0.8), Vector3(-21, 6.2, 1.2), 62.0],
	"afterglow": [Vector3(9, 7, 23), Vector3(-9, 4, 0), 66.0],
	"mirage": [Vector3(13, 8, 21), Vector3(-4, 3.5, 0), 62.0],
	"sunken": [Vector3(11, 5, 24), Vector3(-3, 4, 0), 64.0],
	"thornwick_open": [Vector3(10, 6.5, 25.8), Vector3(-2.5, 5.5, -3), 66.0],
	"thornwick_bomb": [Vector3(-14.5, 5.2, 1.2), Vector3(-20.5, 5.4, -20), 66.0],
	"brutal_open": [Vector3(14.5, 7.4, 23.5), Vector3(-2, 4.6, 0), 66.0],
	"brutal_bomb": [Vector3(-11.2, 4.6, -11.8), Vector3(-22, 3.6, -25), 66.0],
	"neon_open": [Vector3(13, 4.5, 20), Vector3(-2, 6.5, -2), 66.0],
	"neon_bomb": [Vector3(-18.2, 2.4, -4.6), Vector3(-21.5, 4.4, -24), 72.0],
}


func _initialize() -> void:
	root.size = SIZE
	_go.call_deferred()


func _go() -> void:
	var net := root.get_node(^"Net")
	net.announce = false
	net.started = true
	var wanted := Array(OS.get_cmdline_user_args()).filter(func(word: String) -> bool: return word != "soft")
	for map: String in VIEWS:
		if not wanted.is_empty() and not wanted.has(map):
			continue
		# Without a graphics card every frame counts, so nothing is drawn while it loads.
		RenderingServer.render_loop_enabled = false
		change_scene_to_file("res://world/%s.tscn" % map)
		for i: int in 8:
			await process_frame
		for layer: Node in root.find_children("*", "CanvasLayer", true, false):
			(layer as CanvasLayer).visible = false
		for thing: NodePath in [^"Targets", ^"TestRig/Player"]:
			if current_scene.has_node(thing):
				current_scene.get_node(thing).process_mode = Node.PROCESS_MODE_DISABLED
				(current_scene.get_node(thing) as Node3D).visible = false
		var camera := Camera3D.new()
		camera.far = 2000.0
		current_scene.add_child(camera)
		camera.make_current()
		camera.fov = VIEWS[map][2]
		camera.look_at_from_position(VIEWS[map][0], VIEWS[map][1])
		if OS.get_cmdline_user_args().has("soft"):
			preload("res://tests/map_pictures.gd").shrink_textures(root, 4)
		await process_frame
		RenderingServer.render_loop_enabled = true
		for i: int in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(CARD.x, CARD.y, Image.INTERPOLATE_LANCZOS)
		picture.save_webp("res://ui/maps/%s.webp" % map, true, 0.86)
		print("made ", map)
	quit()
