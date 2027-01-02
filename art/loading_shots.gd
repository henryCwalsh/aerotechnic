extends SceneTree
## Takes the pictures of the maps for the loading screen: someone armed in front,
## a low camera and a low sun behind it all. art/loading_grade.py then makes them
## look like a film and puts them in ui/loading. Both for some maps:
##   godot --path . --fixed-fps 60 -s art/loading_shots.gd -- C:/raw arena spire
##   python art/loading_grade.py C:/raw
## "small" as a name makes quick ones to look at. "soft" makes the textures smaller, which
## saves minutes without a graphics card.

const SIZE: Vector2i = Vector2i(1600, 900)
const People: GDScript = preload("res://tests/body_pictures.gd")
## Frames until everyone has taken their pose.
const SETTLE: int = 50
const GUN: int = WeaponHolder.Kit.GUN
const SWORD: int = WeaponHolder.Kit.SWORD
const SNIPER: int = WeaponHolder.Kit.SNIPER
const SHOTGUN: int = WeaponHolder.Kit.SHOTGUN
const AIR: int = MovementMotor.StateId.AIR
const LEAP: Vector3 = Vector3(0, 3, -7.5)
const POSES: Dictionary[String, Dictionary] = {
	"rifle": {kit = GUN, state = AIR, pace = LEAP},
	"aim": {kit = GUN, state = AIR, pace = LEAP, aim = 1.0, pitch = -0.1},
	"sniper": {kit = SNIPER, state = AIR, pace = LEAP},
	"shotgun": {kit = SHOTGUN, state = AIR, pace = LEAP},
	"katana": {kit = SWORD, state = AIR, pace = LEAP},
	"cut": {kit = SWORD, state = AIR, pace = LEAP, swing = 0.5},
	"dash": {kit = SWORD, state = MovementMotor.StateId.DASH, pace = LEAP * 3.0},
	"grapple": {kit = SWORD, state = MovementMotor.StateId.GRAPPLE, pace = Vector3(0, 4, -12), rope = true},
}
## from: the camera, at: what it looks at, fov, roll: of the camera, hero: how far
## right, up and ahead of the camera their feet are, turn: of the hero, in degrees
## to the left of where the camera looks, sun: to the right of the view and up, in
## degrees, light: its color, power, sky: how much light the sky gives, rival: where
## the other one is, other: their pose, color: of the hero, night: keep the light
## that the map has.
const USUAL: Dictionary = {fov = 62.0, roll = 4.0, pose = "rifle", hero = Vector3(1.05, -1.35, 2.25), turn = 32.0, sun = Vector2(-24, 12),
		rival = Vector3(-1.0, -1.0, 6.5), other = "katana", color = 7, night = false,
		light = Color(1.0, 0.72, 0.45), power = 4.5, sky = 0.55, fog = 1.0}
const SHOTS: Dictionary[String, Dictionary] = {
	"arena": {from = Vector3(15, 7.5, 26), at = Vector3(-1, 3, 0)},
	"twin_keeps": {from = Vector3(19, 9, 22), at = Vector3(0, 4, -14), pose = "grapple"},
	"spire": {from = Vector3(21, 6, 23), at = Vector3(0, 7.5, 0), pose = "katana"},
	"foundry": {from = Vector3(3, 6.4, 19), at = Vector3(-2, 3, -6), pose = "shotgun"},
	"slipstream": {from = Vector3(24, 15, 42), at = Vector3(-4, 5, -8), pose = "dash", rival = Vector3(-1.0, -0.35, 6.0)},
	"skyring": {from = Vector3(13, 9, 21), at = Vector3(-2, 7.5, -37), pose = "grapple"},
	"thornwick": {from = Vector3(13, 6.5, 22), at = Vector3(-4, 9, -37), pose = "cut"},
	"azulejo": {from = Vector3(6.2, 4.2, 10.6), at = Vector3(-6, 3.5, -9)},
	"brutal": {from = Vector3(11, 5.5, 25), at = Vector3(-4, 8, -30), pose = "sniper"},
	"monolith": {from = Vector3(-12.2, 4.5, 15.4), at = Vector3(3, 6.4, -2), pose = "katana"},
	"paperwest": {from = Vector3(4, 4.5, 26), at = Vector3(-2, 4, -4), pose = "shotgun"},
	"inkwash": {from = Vector3(-1, 4.6, 14.5), at = Vector3(5, 8.5, -24), pose = "cut"},
	"afterglow": {from = Vector3(9, 7, 23), at = Vector3(-9, 5, 0), pose = "aim"},
	"mirage": {from = Vector3(13, 8, 21), at = Vector3(-4, 4.5, 0), pose = "sniper"},
	"neon": {from = Vector3(5, 7.5, 32), at = Vector3(-4, 7.5, -10), pose = "dash", color = 1, night = true},
	"sunken": {from = Vector3(11, 5, 24), at = Vector3(-3, 5, 0), pose = "grapple"},
	"thornwick_open": {from = Vector3(8, 4.5, 24.5), at = Vector3(-2, 6, -3), pose = "rifle"},
	"thornwick_bomb": {from = Vector3(-1.2, 4.6, 19), at = Vector3(-4.2, 8.5, -6), pose = "aim"},
	"brutal_open": {from = Vector3(14.5, 7.4, 23.5), at = Vector3(-1, 5.6, 0), pose = "shotgun"},
	"brutal_bomb": {from = Vector3(-11.4, 3.6, -12.2), at = Vector3(-21, 4.4, -25), pose = "sniper"},
	"neon_open": {from = Vector3(13, 5, 21), at = Vector3(-1, 7.5, -2), pose = "dash", color = 1, night = true},
	"neon_bomb": {from = Vector3(-18.2, 2.4, -4.6), at = Vector3(-21.5, 4.6, -24), pose = "aim", color = 1, night = true},
}


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.size = SIZE
	if OS.get_cmdline_user_args().has("small"):
		root.scaling_3d_scale = 0.4
	_go.call_deferred()


func _go() -> void:
	var words := OS.get_cmdline_user_args()
	var net := root.get_node(^"Net")
	net.announce = false
	net.started = true
	var wanted := Array(words.slice(1)).filter(func(word: String) -> bool: return not word in ["small", "soft"])
	for map: String in SHOTS:
		if not wanted.is_empty() and not wanted.has(map):
			continue
		var shot := USUAL.merged(SHOTS[map], true)
		# Without a graphics card every frame counts, so nothing is drawn yet.
		RenderingServer.render_loop_enabled = false
		net.weather = 1 if map.begins_with("neon") else 0  # Rain.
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
		camera.fov = shot.fov
		camera.look_at_from_position(shot.from, shot.at)
		camera.rotate_object_local(Vector3.BACK, deg_to_rad(shot.roll))
		for dummy: Node3D in get_nodes_in_group(&"dummies"):
			dummy.visible = false
		await _pose(shot, camera, net)
		if not shot.night:
			_light(shot, camera)
		if OS.get_cmdline_user_args().has("soft"):
			preload("res://tests/map_pictures.gd").shrink_textures(root, 2)
		await process_frame
		RenderingServer.render_loop_enabled = true
		for i: int in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.save_png("%s/%s.png" % [words[0], map])
		print("made %s after %.0f s" % [map, Time.get_ticks_msec() / 1000.0])
	quit()


## In the air in front of the camera, on the way into the map.
func _pose(shot: Dictionary, camera: Camera3D, net: Node) -> void:
	var ahead := MovementMotor.flatten(-camera.global_basis.z).normalized()
	var right := ahead.cross(Vector3.UP)
	var pose := POSES[shot.pose]
	var hero := People.new_person(current_scene, 0, pose, net) as Player
	hero.global_position = shot.from + right * shot.hero.x + Vector3.UP * shot.hero.y + ahead * shot.hero.z
	hero.input.yaw = atan2(-ahead.x, -ahead.z) + deg_to_rad(shot.turn)
	var way := Basis(Vector3.UP, hero.input.yaw)
	pose = pose.merged({pace = way * (pose.pace as Vector3)}, true)
	# Someone to fight, who jumps at them.
	var other := POSES[shot.other]
	var rival := People.new_person(current_scene, 1, other, net) as Player
	# Against red.
	net.roster[100].color = shot.color
	net.roster[101].color = 0
	rival.global_position = shot.from + right * shot.rival.x + Vector3.UP * shot.rival.y + ahead * shot.rival.z
	var back := hero.global_position - rival.global_position
	rival.input.yaw = atan2(-back.x, -back.z)
	other = other.merged({pace = Basis(Vector3.UP, rival.input.yaw) * (other.pace as Vector3)}, true)
	for i: int in SETTLE:
		People.hold(rival, other, i)
		rival.motor.data.look_yaw = rival.input.yaw
		rival.weapons.data.facing_yaw = rival.input.yaw
		People.hold(hero, pose, i)
		hero.motor.data.look_yaw = hero.input.yaw
		hero.weapons.data.facing_yaw = hero.input.yaw
		if pose.get("rope"):
			hero.abilities.data.grapple_point = hero.global_position + way * Vector3(-2, 9, -16)
			hero.abilities.data.harpoon_position = hero.abilities.data.grapple_point
			hero.abilities.data.harpoon_direction = (way * Vector3(-2, 9, -16)).normalized()
		await physics_frame
		await process_frame
	for one: Player in [hero, rival]:
		for over: Node in one.find_children("*", "Label3D", true, false) + one.find_children("*", "HeadBar", true, false):
			over.process_mode = Node.PROCESS_MODE_DISABLED
			(over as Node3D).visible = false


## Low and from behind, whatever time of day the match has.
func _light(shot: Dictionary, camera: Camera3D) -> void:
	for air: Atmosphere in current_scene.find_children("*", "Atmosphere", true, false):
		air.process_mode = Node.PROCESS_MODE_DISABLED
		var ahead := -camera.global_basis.z
		var side := atan2(ahead.x, ahead.z) - deg_to_rad(shot.sun.x)
		var up := deg_to_rad(shot.sun.y)
		var way := Vector3(sin(side) * cos(up), sin(up), cos(side) * cos(up))
		air.sun.visible = true
		air.sun.shadow_enabled = true
		air.sun.light_color = shot.light
		air.sun.light_energy = shot.power
		air.sun.look_at_from_position(air.sun.global_position, air.sun.global_position - way)
		air.sun.directional_shadow_max_distance = 130.0
		var look := air.world.environment
		var sky := look.sky.sky_material as ShaderMaterial
		sky.set_shader_parameter(&"sun_way", way)
		sky.set_shader_parameter(&"sun_glow", shot.light)
		sky.set_shader_parameter(&"sun_glow_strength", 1.1)
		sky.set_shader_parameter(&"sun_color", shot.light)
		look.ambient_light_energy *= shot.sky
		look.fog_sun_scatter = 0.25
		look.fog_density *= 2.0 * shot.fog
		look.glow_enabled = true
