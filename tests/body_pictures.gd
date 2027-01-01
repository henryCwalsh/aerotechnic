extends SceneTree
## Pictures of how other players look: every weapon and every way to move, from
## several sides and distances. Hidden:
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 55 -Arguments "--fixed-fps 60 -s tests/body_pictures.gd -- C:/out/name.png 2 rifle,katana_run"
## One row for each pose. The second word is the distance in metres; "hands"
## instead shows both hands from close up. Leave the poses out for all of them.

const TILE: Vector2i = Vector2i(320, 400)
const GAP: float = 6.0
## Degrees around the body, where 0 looks into its face, and how high.
const SIDES: Array[Vector2] = [Vector2(-28, 0.05), Vector2(38, 0.05), Vector2(-90, 0.05), Vector2(90, 0.05), Vector2(155, 0.35)]
const EYE: float = 1.65
const VIEW: float = 75.0

const GUN: int = WeaponHolder.Kit.GUN
const SWORD: int = WeaponHolder.Kit.SWORD
const SNIPER: int = WeaponHolder.Kit.SNIPER
const SHOTGUN: int = WeaponHolder.Kit.SHOTGUN
const PEN: int = WeaponHolder.Kit.PEN
const DEAGLE: int = WeaponHolder.Kit.DEAGLE
const GOLDEN: int = WeaponHolder.Kit.GOLDEN
const RAILGUN: int = WeaponHolder.Kit.RAILGUN
const UZIS: int = WeaponHolder.Kit.UZIS
const BOOK: int = WeaponHolder.Kit.GRIMOIRE
const STAR: int = WeaponHolder.Kit.SHURIKEN
const BOLA: int = WeaponHolder.Kit.BOLA
const RUN: Vector3 = Vector3(0, 0, -7.5)

## Per pose: kit, and what differs from standing still.
const POSES: Dictionary[String, Dictionary] = {
	"rifle": {kit = GUN}, "rifle_run": {kit = GUN, pace = RUN}, "rifle_aim": {kit = GUN, aim = 1.0},
	"rifle_up": {kit = GUN, pitch = 0.9}, "rifle_down": {kit = GUN, pitch = -0.9},
	"rifle_crouch": {kit = GUN, low = true}, "rifle_slide": {kit = GUN, state = MovementMotor.StateId.SLIDE, pace = RUN * 1.3, low = true},
	"rifle_jump": {kit = GUN, state = MovementMotor.StateId.AIR, pace = RUN + Vector3(0, 3, 0)},
	"rifle_reload": {kit = GUN, reload = 0.45},
	"sniper": {kit = SNIPER}, "sniper_run": {kit = SNIPER, pace = RUN}, "sniper_aim": {kit = SNIPER, aim = 1.0},
	"shotgun": {kit = SHOTGUN}, "shotgun_run": {kit = SHOTGUN, pace = RUN}, "shotgun_down": {kit = SHOTGUN, pitch = -0.7},
	"deagle": {kit = DEAGLE}, "deagle_run": {kit = DEAGLE, pace = RUN}, "deagle_aim": {kit = DEAGLE, aim = 1.0}, "deagle_up": {kit = DEAGLE, pitch = 0.9},
	"deagle_down": {kit = DEAGLE, pitch = -0.9}, "deagle_crouch": {kit = DEAGLE, low = true}, "deagle_reload": {kit = DEAGLE, reload = 0.48},
	"golden": {kit = GOLDEN}, "golden_run": {kit = GOLDEN, pace = RUN}, "golden_aim": {kit = GOLDEN, aim = 1.0}, "golden_reload": {kit = GOLDEN, reload = 0.52},
	"railgun": {kit = RAILGUN}, "railgun_run": {kit = RAILGUN, pace = RUN}, "railgun_aim": {kit = RAILGUN, aim = 1.0}, "railgun_charge": {kit = RAILGUN, charge = 0.9},
	"railgun_reload": {kit = RAILGUN, reload = 0.24},
	"uzis": {kit = UZIS}, "uzis_run": {kit = UZIS, pace = RUN}, "uzis_up": {kit = UZIS, pitch = 0.9}, "uzis_down": {kit = UZIS, pitch = -0.9},
	"uzis_crouch": {kit = UZIS, low = true}, "uzis_reload": {kit = UZIS, reload = 0.34}, "grapple_uzis": {kit = UZIS, state = MovementMotor.StateId.GRAPPLE, pace = Vector3(0, 4, -12), rope = true},
	"katana": {kit = SWORD}, "katana_run": {kit = SWORD, pace = RUN}, "katana_block": {kit = SWORD, blocking = true},
	"dagger_back": {kit = GUN, dagger = 11}, "dagger": {kit = GUN, dagger = 17}, "dagger_uzis": {kit = UZIS, dagger = 17, pace = RUN}, "dagger_up": {kit = GUN, dagger = 17, pitch = 0.7},
	"katana_cut": {kit = SWORD, swing = 0.5}, "katana_cut_end": {kit = SWORD, swing = 1.0},
	"katana_dash": {kit = SWORD, state = MovementMotor.StateId.DASH, pace = RUN * 3.0},
	"katana_wall": {kit = SWORD, state = MovementMotor.StateId.WALL_RUN, pace = RUN},
	"grapple": {kit = SWORD, state = MovementMotor.StateId.GRAPPLE, pace = Vector3(0, 4, -12), rope = true},
	"grapple_rifle": {kit = GUN, state = MovementMotor.StateId.GRAPPLE, pace = Vector3(0, 4, -12), rope = true},
	"mantle": {kit = GUN, state = MovementMotor.StateId.MANTLE, pace = Vector3(0, 2, -1)},
	"climb": {kit = GUN, state = MovementMotor.StateId.WALL_CLIMB, pace = Vector3(0, 6, 0)},
	"glide": {kit = GUN, state = MovementMotor.StateId.GLIDE, pace = RUN + Vector3(0, -2, 0)},
	"pound": {kit = GUN, state = MovementMotor.StateId.POUND, pace = Vector3(0, -20, 0)},
	"pen": {kit = PEN}, "pen_run": {kit = PEN, pace = RUN}, "pen_mouth": {kit = PEN, hit = 0.5},
	"butterfly": {kit = PEN, butterfly = true}, "butterfly_mouth": {kit = PEN, butterfly = true, hit = 0.5},
	"core": {kit = GUN, core = true}, "core_run": {kit = GUN, core = true, pace = RUN}, "core_slide": {kit = SWORD, core = true, state = MovementMotor.StateId.SLIDE, pace = RUN * 1.3, low = true},
	"smoke": {kit = SWORD, smoke = 0.5}, "smoke_rifle": {kit = GUN, smoke = 0.5},
	"dead_rifle": {kit = GUN, dead = true}, "dead_katana": {kit = SWORD, dead = true, pace = RUN}, "dead_pen": {kit = PEN, dead = true},
	"dead_core": {kit = GUN, core = true, dead = true, pace = RUN}, "dead_air": {kit = SNIPER, dead = true, state = MovementMotor.StateId.AIR, pace = RUN},
	"dead_deagle": {kit = DEAGLE, dead = true}, "dead_uzis": {kit = UZIS, dead = true}, "dead_railgun": {kit = RAILGUN, dead = true},
	"book": {kit = BOOK}, "book_run": {kit = BOOK, pace = RUN}, "book_cast": {kit = BOOK, cast = true}, "book_up": {kit = BOOK, pitch = 0.9}, "book_down": {kit = BOOK, pitch = -0.9},
	"star": {kit = STAR}, "star_run": {kit = STAR, pace = RUN}, "star_throw": {kit = STAR, throw = ProjectileData.Kind.SHURIKEN}, "star_down": {kit = STAR, pitch = -0.9},
	"bola": {kit = BOLA}, "bola_run": {kit = BOLA, pace = RUN}, "bola_throw": {kit = BOLA, throw = ProjectileData.Kind.BOLA},
	"burning": {kit = GUN, burn = true}, "burning_run": {kit = SWORD, burn = true, pace = RUN},
	"tied": {kit = SWORD, tied = true}, "tied_rifle": {kit = GUN, tied = true}, "tied_walk": {kit = SWORD, tied = true, pace = RUN * 0.35},
	"tied_rifle_walk": {kit = GUN, tied = true, pace = RUN * 0.35}, "tied_crouch": {kit = SWORD, tied = true, low = true}, "tied_air": {kit = GUN, tied = true, state = MovementMotor.StateId.AIR, pace = Vector3(0, -3, 0)},
	"dead_book": {kit = BOOK, dead = true}, "dead_star": {kit = STAR, dead = true}, "dead_bola": {kit = BOLA, dead = true, pace = RUN},
	"dummy": {}, "dummy_burning": {burn = true}, "dummy_shooting": {scene = "res://world/shooting_dummy.tscn"}, "dummy_dead": {dead = true},
}

var _camera: Camera3D = Camera3D.new()
var _people: Array[Node3D] = []


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 1080)
	_go.call_deferred()


func _go() -> void:
	seed(7)
	var words := OS.get_cmdline_user_args()
	var names: Array[String] = []
	names.assign(words[2].split(",") if words.size() > 2 else PackedStringArray(POSES.keys()))
	var net := root.get_node(^"Net")
	net.set(&"announce", false)
	var world := _new_world()
	for i: int in names.size():
		_people.append(new_person(world, i, POSES[names[i]], net))
	for i: int in 50:
		for k: int in names.size():
			if POSES[names[k]].has("kit"):
				hold(_people[k], POSES[names[k]], i)
			elif POSES[names[k]].get("burn"):
				(_people[k].get(&"health") as HealthComponent).burn_ticks = 100
		await physics_frame
		await process_frame
	var fell := false
	for i: int in names.size():
		if POSES[names[i]].get("dead"):
			fell = true
			var health := _people[i].get(&"health") as HealthComponent
			health.current = 0.0
			health.died.emit()
	if fell:
		for i: int in 150:
			await physics_frame
			await process_frame
	for one: Node in world.get_children():
		one.process_mode = Node.PROCESS_MODE_DISABLED
	for one: Node in get_nodes_in_group(&"fallen"):
		one.process_mode = Node.PROCESS_MODE_DISABLED
	await _take(words[0], words[1], names)
	quit()


func _take(path: String, how: String, names: Array[String]) -> void:
	var hands := how.begins_with("hands")
	var sheet := Image.create_empty(TILE.x * SIDES.size(), TILE.y * names.size(), false, Image.FORMAT_RGB8)
	var fallen := get_nodes_in_group(&"fallen")
	for i: int in names.size():
		# The others would stand in the way.
		for one: Node3D in _people:
			one.visible = one == _people[i]
		for one: Node3D in fallen:
			one.visible = absf((one.get(&"_at") as PackedVector3Array)[0].x - _people[i].global_position.x) < GAP * 0.5
		var middle := _people[i].global_position + Vector3.UP * 0.95
		var body: Node3D = null
		for one: Node in get_nodes_in_group(&"fallen"):
			var neck: Vector3 = (one.get(&"_at") as PackedVector3Array)[0]
			if absf(neck.x - _people[i].global_position.x) < GAP * 0.5:
				body = one
				middle = (neck + (one.get(&"_at") as PackedVector3Array)[4]) * 0.5
		var arms: Node = body.get(&"_arms") if body else _people[i].find_child("RightRig", true, false).get_parent()
		for k: int in SIDES.size():
			var around := Basis(Vector3.UP, deg_to_rad(180.0 + SIDES[k].x))
			var distance := 1.0
			_camera.fov = VIEW
			var at := middle
			if hands:
				var rig := arms.get_node(^"RightRig/Skeleton3D" if k % 2 == 0 else ^"LeftRig/Skeleton3D") as Node3D
				at = rig.global_transform * Vector3(0, 0, 0.05)
				distance = 0.75
				_camera.fov = 45.0
				around = Basis(Vector3.UP, deg_to_rad(180.0 + [-35.0, 35.0, -110.0, 110.0, -170.0][k]))
			else:
				distance = float(how)
			var from := at + around * Vector3(0, 0, distance)
			from.y = at.y + SIDES[k].y * distance * (1.0 if hands else 0.0) + (0.3 if hands else EYE - 0.95)
			if body and not hands:
				from.y = EYE
			_camera.look_at_from_position(from, at)
			await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			var high := picture.get_height()
			if not hands:
				high = mini(high, roundi(high * 2.3 / (2.0 * distance * tan(deg_to_rad(VIEW) * 0.5))))
			var size := Vector2i(roundi(high * 0.8), high)
			picture = picture.get_region(Rect2i((picture.get_size() - size) / 2, size))
			picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, TILE), Vector2i(k * TILE.x, i * TILE.y))
	sheet.save_png(path)
	print("SAVED ", path, " ", ", ".join(names))


func _new_world() -> Node3D:
	var world := Node3D.new()
	root.add_child(world)
	var floor := GrayboxBlock.new()
	floor.size = Vector3(600, 1, 60)
	floor.position = Vector3(0, -1, 0)
	world.add_child(floor)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 2.6, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	world.add_child(sun)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.62, 0.68, 0.74)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.75, 0.82, 0.92)
	sky.environment.ambient_light_energy = 0.6
	sky.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.add_child(sky)
	world.add_child(_camera)
	_camera.make_current()
	return world


static func new_person(world: Node3D, i: int, pose: Dictionary, net: Node) -> Node3D:
	var place := Vector3(i * GAP, 0.0, 0.0)
	if not pose.has("kit"):
		var dummy := (load(pose.get("scene", "res://world/target_dummy.tscn")) as PackedScene).instantiate() as Node3D
		dummy.position = place
		world.add_child(dummy)
		return dummy
	var id := 100 + i
	(net.get(&"roster") as Dictionary)[id] = {name = "", team = 0, color = i % 7, kills = 0, deaths = 0, score = 0}
	var player := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	(load("res://player/view/remote_player.gd") as GDScript).call(&"dress", player, id)
	player.position = place
	world.add_child(player)
	player.set_physics_process(false)
	player.input.set_process_unhandled_input(false)
	if pose.get("butterfly"):
		player.build.butterfly = true
	if pose.get("rope"):
		player.set_class(load("res://classes/original.tres") as MobilityClass)
		player.abilities.mobility = player.abilities.mobility.duplicate() as MobilityClass
		player.abilities.mobility.grapple = true
		player.abilities.mobility.free_moves = true
	return player


## Writes the state that a player in this pose has. tick counts up.
static func hold(player: Player, pose: Dictionary, tick: int) -> void:
	var move := player.motor.data
	var weapon := player.weapons.data
	var ability := player.abilities.data
	player.previous_position = player.global_position
	move.position = player.global_position
	move.state = pose.get("state", MovementMotor.StateId.GROUND)
	move.grounded = move.state in [MovementMotor.StateId.GROUND, MovementMotor.StateId.SLIDE]
	move.velocity = pose.get("pace", Vector3.ZERO)
	move.body_height = 1.0 if pose.get("low") else 1.8
	player.input.pitch = pose.get("pitch", 0.0)
	weapon.kit = pose.kit
	weapon.previous_kit = pose.kit
	weapon.aim = pose.get("aim", 0.0)
	player.previous_aim = weapon.aim
	weapon.blocking = pose.get("blocking", false)
	if pose.has("charge"):
		weapon.charge_ticks = roundi(Ticks.from_seconds((player.weapons.railgun.tuning as RailgunTuning).charge_time) * float(pose.charge))
	if pose.has("reload"):
		weapon.reload_ticks = roundi(Ticks.from_seconds(player.weapons.gun().tuning.reload_time) * (1.0 - float(pose.reload)))
	if pose.has("swing"):
		if tick == 30:
			player.weapons.swung.emit()
		var tuning := player.weapons.sword.tuning
		var full := Ticks.from_seconds(tuning.windup_time + tuning.active_time * 1.35)
		weapon.swing_tick = clampi(tick - 29, 0, roundi(full * float(pose.swing)))
	if pose.has("dagger"):
		weapon.dagger_tick = clampi(tick - 29, 0, int(pose.dagger))
	if pose.has("hit"):
		var tuning := player.weapons.pen.tuning
		weapon.pen_tick = clampi(tick, 0, Ticks.from_seconds(tuning.raise_time + tuning.inhale_time * 0.5))
	if pose.has("smoke"):
		player.abilities.mobility = player.abilities.mobility.duplicate() as MobilityClass
		player.abilities.mobility.free_moves = true
		ability.smoke_ticks = clampi(tick, 0, roundi(Ticks.from_seconds(player.abilities.heal_tuning.smoke_time) * float(pose.smoke)))
	if pose.has("cast") and tick == 47:
		var shot := ShotResult.new()
		shot.from = player.motor.eye_position()
		shot.to = shot.from + Vector3(0, 0, -12)
		player.weapons.bolt_cast.emit(shot)
	if pose.has("throw") and tick == 46:
		player.weapons.projectile_launched.emit(pose.throw)
	if pose.get("burn"):
		player.health.burn_ticks = 100
	if pose.get("tied"):
		ability.bola_ticks = 60
	if pose.get("core"):
		weapon.carry_ticks = mini(tick + 1, 60)
	if move.state == MovementMotor.StateId.DASH:
		ability.dash_direction = Vector3.FORWARD
	if move.state == MovementMotor.StateId.WALL_RUN:
		ability.wall_normal = Vector3.LEFT
	if move.state == MovementMotor.StateId.MANTLE:
		move.mantle_from = player.global_position
		move.mantle_to = player.global_position + Vector3(0, 1.3, -0.9)
		move.mantle_total_ticks = 40
		move.mantle_tick = 12
	if pose.get("rope"):
		ability.harpoon = AbilityData.Harpoon.PULLING
		ability.harpoon_ticks = 20
		ability.harpoon_direction = Vector3(0, 0.4, -1).normalized()
		ability.grapple_point = player.global_position + Vector3(0, 6, -12)
		ability.harpoon_position = ability.grapple_point
