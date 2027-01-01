extends SceneTree
## Pictures of a map from any place, to look at while building one. Hidden:
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 55 -Arguments "-s tests/map_pictures.gd -- thornwick C:/out front:0,1.7,20:0,5,0 roof:9,14,3:0,0,0:50"
## Each view is title:from:to, and :degrees for the field of view. "sheet" as a
## view puts all of them on one picture, two beside each other. "quick" draws them
## small and with the lowest quality, and "rain" shows the map in the rain, if it
## has that. "plain" leaves out lamps and their shadows, and makes the textures small and
## uncompressed: without a graphics card the maps with many materials take minutes otherwise.

## The size of a picture, or of a sheet with two beside each other. "small" as a view halves it.
var SIZE: Vector2i = Vector2i(1600, 900)


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	if OS.get_cmdline_user_args().has("small"):
		SIZE /= 2
	root.size = SIZE
	if OS.get_cmdline_user_args().has("quick"):
		root.size = SIZE / 2
		GameSettings.choose(GameSettings.QUALITY, GameSettings.Quality.LOW)
	_go.call_deferred()


func _go() -> void:
	var words := OS.get_cmdline_user_args()
	Engine.max_fps = 60
	var net := root.get_node(^"Net")
	net.announce = false
	net.started = true
	# Without a graphics card every frame counts, so nothing is drawn while it loads.
	# Waits are counted in frames: add --fixed-fps 60.
	RenderingServer.render_loop_enabled = false
	net.weather = 1 if words.has("rain") else 0
	change_scene_to_file("res://world/%s.tscn" % words[0])
	for i: int in 20:
		await process_frame
	print("loaded after %.1f s" % (Time.get_ticks_msec() / 1000.0))
	for layer: Node in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	for hidden: String in ["Player", "DebugOverlay"]:
		var part := current_scene.get_node_or_null(NodePath("TestRig/" + hidden))
		if part and hidden == "Player":
			part.process_mode = Node.PROCESS_MODE_DISABLED
			(part as Node3D).visible = false
	var camera := Camera3D.new()
	camera.far = 2000.0
	current_scene.add_child(camera)
	camera.make_current()
	if words.has("plain"):
		_make_plain()
	var pictures: Array[Image] = []
	for word: String in words.slice(2):
		if word in ["sheet", "quick", "small", "rain", "plain"]:
			continue
		var parts := word.split(":")
		var from := _vector(parts[1])
		var to := _vector(parts[2])
		camera.fov = float(parts[3]) if parts.size() > 3 else 75.0
		camera.look_at_from_position(from, to, Vector3.FORWARD if absf((to - from).normalized().y) > 0.99 else Vector3.UP)
		RenderingServer.render_loop_enabled = true
		for i: int in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		print("%s after %.1f s" % [parts[0], Time.get_ticks_msec() / 1000.0])
		if words.has("sheet"):
			picture.resize(SIZE.x / 2, SIZE.y / 2, Image.INTERPOLATE_LANCZOS)
			pictures.append(picture)
		else:
			picture.save_png("%s/%s.png" % [words[1], parts[0]])
	if pictures:
		var half := SIZE / 2
		var sheet := Image.create_empty(SIZE.x, half.y * ceili(pictures.size() / 2.0), false, Image.FORMAT_RGB8)
		for i: int in pictures.size():
			sheet.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, half), Vector2i(i % 2 * half.x, i / 2 * half.y))
		sheet.save_png("%s/sheet.png" % words[1])
	quit()


func _make_plain() -> void:
	for light: Light3D in root.find_children("*", "Light3D", true, false):
		light.visible = light is DirectionalLight3D
	shrink_textures(root, 4)


## Reading compressed textures is what takes a computer without a graphics card so long.
static func shrink_textures(root: Window, by: int) -> void:
	root.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED
	var small: Dictionary[Texture2D, Texture2D] = {}
	var seen: Dictionary[Material, bool] = {}
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i: int in (part.mesh.get_surface_count() if part.mesh else 0):
			var material := part.get_active_material(i) as ShaderMaterial
			if material == null or seen.has(material) or material.shader == null:
				continue
			seen[material] = true
			for uniform: Dictionary in material.shader.get_shader_uniform_list():
				var value: Variant = material.get_shader_parameter(uniform.name)
				if not value is Texture2D:
					continue
				var texture: Texture2D = value
				if not small.has(texture):
					var image := texture.get_image()
					if image == null:
						continue
					if image.is_compressed():
						image.decompress()
					image.resize(maxi(1, image.get_width() / by), maxi(1, image.get_height() / by), Image.INTERPOLATE_BILINEAR)
					image.generate_mipmaps()
					small[texture] = ImageTexture.create_from_image(image)
				material.set_shader_parameter(uniform.name, small[texture])
	print("%d small textures after %.1f s" % [small.size(), Time.get_ticks_msec() / 1000.0])


func _vector(text: String) -> Vector3:
	var numbers := text.split_floats(",")
	return Vector3(numbers[0], numbers[1], numbers[2])
