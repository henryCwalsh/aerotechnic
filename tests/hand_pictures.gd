extends GameTest
## Pictures of the hands with every weapon and in every situation, through the
## player's eyes and close up from the sides. Hidden, and always the same frames:
##   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_hidden.ps1 -Seconds 55 -Arguments "--fixed-fps 60 --disable-vsync -s tests/hand_pictures.gd -- C:/out rifle katana:block"
## Each word is a weapon or weapon:moment. Without any, all of them. Writes
## weapon_moment.png as the player sees it and weapon_moment_close.png.

const SIZE: Vector2i = Vector2i(1920, 1080)
const CELL: Vector2i = Vector2i(960, 540)
const FLOOR: float = 60.0
const FIRE: int = InputCommand.Action.FIRE
const AIM: int = InputCommand.Action.BLOCK
const RELOAD: int = InputCommand.Action.RELOAD
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const STAB: int = InputCommand.Action.STAB
const KITS: Dictionary[String, int] = {
	"rifle": WeaponHolder.Kit.GUN, "sniper": WeaponHolder.Kit.SNIPER, "shotgun": WeaponHolder.Kit.SHOTGUN,
	"katana": WeaponHolder.Kit.SWORD, "pen": WeaponHolder.Kit.PEN, "knife": WeaponHolder.Kit.PEN,
	"deagle": WeaponHolder.Kit.DEAGLE, "golden": WeaponHolder.Kit.GOLDEN, "railgun": WeaponHolder.Kit.RAILGUN, "uzis": WeaponHolder.Kit.UZIS,
	"grimoire": WeaponHolder.Kit.GRIMOIRE, "shuriken": WeaponHolder.Kit.SHURIKEN, "bola": WeaponHolder.Kit.BOLA}
const NEW_GUNS: Array[int] = [WeaponHolder.Kit.DEAGLE, WeaponHolder.Kit.GOLDEN, WeaponHolder.Kit.RAILGUN, WeaponHolder.Kit.UZIS]
const TAKE: Dictionary[int, int] = {
	WeaponHolder.Kit.GUN: InputCommand.Action.TAKE_GUN, WeaponHolder.Kit.SNIPER: InputCommand.Action.TAKE_SNIPER,
	WeaponHolder.Kit.SHOTGUN: InputCommand.Action.TAKE_SHOTGUN, WeaponHolder.Kit.SWORD: InputCommand.Action.TAKE_SWORD,
	WeaponHolder.Kit.PEN: InputCommand.Action.TAKE_PEN,
	WeaponHolder.Kit.DEAGLE: InputCommand.Action.TAKE_DEAGLE, WeaponHolder.Kit.GOLDEN: InputCommand.Action.TAKE_GOLDEN,
	WeaponHolder.Kit.RAILGUN: InputCommand.Action.TAKE_RAILGUN, WeaponHolder.Kit.UZIS: InputCommand.Action.TAKE_UZIS, WeaponHolder.Kit.GRIMOIRE: InputCommand.Action.TAKE_GRIMOIRE,
	WeaponHolder.Kit.SHURIKEN: InputCommand.Action.TAKE_SHURIKEN, WeaponHolder.Kit.BOLA: InputCommand.Action.TAKE_BOLA}
## Weapon to moments. A moment is a row of [ticks, buttons, forward, turning].
const MOMENTS: Dictionary[String, Dictionary] = {
	"rifle": {"pull": [[30, 0], [1, STAB], [9, 0]], "melee": [[30, 0], [1, STAB], [14, 0]], "return": [[30, 0], [1, STAB], [25, 0]], "comes": [[30, 0], [1, STAB], [35, 0]], "idle": [[40, 0]], "fire": [[30, 0], [5, FIRE]], "aim": [[40, AIM]], "run": [[50, 0, 1]],
		"magazine": [[1, RELOAD], [0.12, 0]], "out": [[1, RELOAD], [0.26, 0]], "in": [[1, RELOAD], [0.545, 0]], "bolt": [[1, RELOAD], [0.78, 0]],
		"harpoon": [[1, GRAPPLE], [16, 0]], "climb": [], "wall": [], "core": [], "smoke": [], "swap": [[4, 0]]},
	"sniper": {"draw": [[30, 0], [1, STAB], [9, 0]], "melee": [[30, 0], [1, STAB], [14, 0]], "return": [[30, 0], [1, STAB], [25, 0]], "comes": [[30, 0], [1, STAB], [35, 0]], "idle": [[40, 0]], "fire": [[30, 0], [2, FIRE]], "knob": [[30, 0], [2, FIRE], [24, 0]], "pull": [[30, 0], [2, FIRE], [32, 0]],
		"magazine": [[1, RELOAD], [0.12, 0]], "harpoon": [[1, GRAPPLE], [16, 0]]},
	"shotgun": {"idle": [[40, 0]], "fire": [[30, 0], [2, FIRE]], "pump": [[30, 0], [2, FIRE], [26, 0]], "flint": [[30, 0], [2, AIM]], "flash": [[30, 0], [1, AIM]], "kick": [[30, 0], [1, AIM], [7, 0]], "cooling": [[30, 0], [1, AIM], [120, 0]],
		"reach": [[1, RELOAD], [0.20, 0]], "shell": [[1, RELOAD], [0.60, 0]], "push": [[1, RELOAD], [0.88, 0]], "next": [[1, RELOAD], [1.15, 0]], "second": [[1, RELOAD], [1.60, 0]],
		"cut": [[1, RELOAD], [1.60, 0], [2, FIRE]], "after": [[1, RELOAD], [1.60, 0], [1, FIRE], [6, 0]], "back": [[1, RELOAD], [3.0, 0], [6, 0]]},
	"katana": {"idle": [[40, 0]], "swing": [[30, 0], [1, FIRE], [6, 0]], "back": [[30, 0], [1, FIRE], [28, 0], [1, FIRE], [7, 0]],
		"block": [[40, AIM]], "stab": [[30, 0], [1, STAB], [9, 0]], "harpoon": [[1, GRAPPLE], [16, 0]], "smoke": [], "climb": [], "core": []},
	"pen": {"pull": [[30, 0], [1, STAB], [9, 0]], "melee": [[30, 0], [1, STAB], [14, 0]], "return": [[30, 0], [1, STAB], [25, 0]], "comes": [[30, 0], [1, STAB], [35, 0]], "idle": [[40, 0]], "hit": [[30, 0], [1, FIRE], [24, 0]], "toss": [[30, 0], [1, AIM], [12, 0]]},
	"knife": {"idle": [[40, 0]], "hit": [[30, 0], [1, FIRE], [24, 0]], "flip": [[30, 0], [1, AIM], [12, 0]], "open": [[-40, 0]], "spin": [[30, 0], [1, AIM], [69, 0]], "show": [[30, 0], [1, AIM], [95, 0]]},
	"deagle": {"idle": [[40, 0]], "fire": [[30, 0], [1, FIRE], [1, 0]], "kick": [[30, 0], [1, FIRE], [4, 0]], "aim": [[40, AIM]], "aimfire": [[40, AIM], [1, AIM | FIRE], [2, AIM]],
		"run": [[50, 0, 1]], "jump": [[30, 0], [12, JUMP, 1]], "swap": [[4, 0]], "drop": [[1, RELOAD], [0.16, 0]], "bring": [[1, RELOAD], [0.38, 0]], "in": [[1, RELOAD], [0.48, 0]],
		"push": [[1, RELOAD], [0.55, 0]], "back": [[1, RELOAD], [0.68, 0]], "harpoon": [[1, GRAPPLE], [16, 0]], "climb": [], "core": [], "smoke": []},
	"golden": {"idle": [[40, 0]], "fire": [[30, 0], [1, FIRE], [2, 0]], "aim": [[40, AIM]], "run": [[50, 0, 1]], "open": [[1, RELOAD], [0.18, 0]],
		"bring": [[1, RELOAD], [0.42, 0]], "load": [[1, RELOAD], [0.54, 0]], "loaded": [[1, RELOAD], [0.60, 0]], "close": [[1, RELOAD], [0.76, 0]]},
	"railgun": {"idle": [[40, 0]], "charge": [[30, 0], [30, FIRE]], "full": [[30, 0], [57, FIRE]], "fire": [[30, 0], [63, FIRE]], "aim": [[40, AIM]], "aimfire": [[40, AIM], [63, AIM | FIRE]],
		"run": [[50, 0, 1]], "grab": [[1, RELOAD], [0.14, 0]], "out": [[1, RELOAD], [0.24, 0]], "in": [[1, RELOAD], [0.52, 0]], "lever": [[1, RELOAD], [0.72, 0]], "locked": [[1, RELOAD], [0.79, 0]]},
	"uzis": {"pull": [[30, 0], [1, STAB], [9, 0]], "melee": [[30, 0], [1, STAB], [14, 0]], "return": [[30, 0], [1, STAB], [25, 0]], "comes": [[30, 0], [1, STAB], [35, 0]], "idle": [[40, 0]], "fire": [[30, 0], [5, FIRE]], "burst": [[30, 0], [32, FIRE]], "run": [[50, 0, 1]], "swap": [[4, 0]], "tip": [[1, RELOAD], [0.09, 0]], "drop": [[1, RELOAD], [0.16, 0]],
		"down": [[1, RELOAD], [0.28, 0]], "up": [[1, RELOAD], [0.66, 0]], "shut": [[1, RELOAD], [0.80, 0]], "harpoon": [[1, GRAPPLE], [16, 0]], "climb": [], "smoke": [], "core": []},
	"grimoire": {"pull": [[30, 0], [1, STAB], [9, 0]], "melee": [[30, 0], [1, STAB], [14, 0]], "return": [[30, 0], [1, STAB], [25, 0]], "comes": [[30, 0], [1, STAB], [35, 0]], "idle": [[40, 0]], "cast": [[30, 0], [1, FIRE], [3, 0]], "after": [[30, 0], [1, FIRE], [16, 0]], "gather": [[30, 0], [1, FIRE], [34, 0]],
		"run": [[50, 0, 1]], "harpoon": [[1, GRAPPLE], [16, 0]], "climb": [], "core": [], "smoke": [], "open": [[-38, 0]]},
	"shuriken": {"idle": [[40, 0]], "throw": [[30, 0], [1, FIRE], [3, 0]], "draw": [[30, 0], [1, FIRE], [21, 0]], "harpoon": [[1, GRAPPLE], [16, 0]], "smoke": []},
	"bola": {"pull": [[30, 0], [1, STAB], [9, 0]], "melee": [[30, 0], [1, STAB], [14, 0]], "return": [[30, 0], [1, STAB], [25, 0]], "comes": [[30, 0], [1, STAB], [35, 0]], "idle": [[60, 0]], "whirl": [[-32, 0]], "throw": [[30, 0], [1, FIRE], [3, 0]], "empty": [[30, 0], [1, FIRE], [60, 0]], "run": [[70, 0, 1]], "turn": [[60, 0], [7, 0, 0, 0.07]], "smoke": []},
}

var _out: String = ""
var _eye: Camera3D
var _arms: ArmView


func _run() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.size = SIZE
	var net := root.get_node(^"Net")
	net.announce = false
	net.started = true
	var words := OS.get_cmdline_user_args()
	_out = words[0]
	_world = (load("res://world/thornwick.tscn") as PackedScene).instantiate()
	_world.add_child(_box(Vector3(0, FLOOR - 1.0, 0), Vector3(60, 1, 60)))
	_world.add_child(_box(Vector3(20, FLOOR, 0), Vector3(1, 12, 60)))
	_world.add_child(_box(Vector3(0, FLOOR, -20), Vector3(12, 2.4, 6)))
	root.add_child(_world)
	_player = _world.get_node(^"TestRig/Player")
	_player.set_physics_process(false)
	_world.get_node(^"TestRig").set_physics_process(false)  # It follows the settings of the user.
	for i: int in 3:
		await physics_frame
	for layer: Node in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	_arms = _player.get_node(^"PlayerView/Camera3D/Arms")
	_eye = Camera3D.new()
	_eye.near = 0.01
	_world.add_child(_eye)
	for weapon: String in MOMENTS:
		for moment: String in MOMENTS[weapon]:
			if words.size() < 2 or words.has(weapon) or words.has(weapon + ":" + moment):
				await _show(weapon, moment)
	quit()


func _show(weapon: String, moment: String) -> void:
	var build := AvatarBuild.new()
	build.kits = [WeaponHolder.Kit.GUN, WeaponHolder.Kit.SWORD] as Array[int]
	if KITS[weapon] != WeaponHolder.Kit.PEN:
		build.kits[0 if weapon != "katana" else 1] = KITS[weapon]
	build.butterfly = weapon == "knife"
	_player.use_build(build)
	_player.motor.teleport(Vector3(0, FLOOR + 0.02, 0))
	_player.motor.data.velocity = Vector3.ZERO
	_step(NONE, Classes.LOADOUT_ACTIONS[Classes.AVATAR])
	_player.use_build(build)  # The first time only the class was picked.
	_player.abilities.reset()
	_player.weapons.data.reload_ticks = 0
	_player.weapons.data.cooling_ticks.fill(0)
	await _play(1, 0)
	if moment == "swap":  # Coming from another weapon.
		await _play(1, InputCommand.Action.TAKE_PEN)
		await _play(50, 0)
	await _play(1, TAKE[KITS[weapon]])
	var early := 0  # Below zero: that long before it is settled.
	if MOMENTS[weapon][moment] and MOMENTS[weapon][moment][0][0] < 0:
		early = MOMENTS[weapon][moment][0][0]
	if moment != "swap":
		await _play(50 + early, 0)
	if _player.weapons.gun():
		_player.weapons.data.ammo = mini(_player.weapons.data.ammo, _player.weapons.gun().tuning.magazine_size)
		if weapon == "uzis":
			_player.weapons.data.ammo = _player.weapons.gun().tuning.magazine_size
	match moment:
		"climb":
			_player.motor.teleport(Vector3(0, FLOOR + 0.02, -15.0))
			var ticks := 0
			while ticks < 200 and not (_state("Mantle") and _player.motor.data.mantle_tick > _player.motor.data.mantle_total_ticks * 0.2):
				ticks += 1
				await _play(1, JUMP if ticks == 5 else _climb(), 1)
		"wall":
			_player.motor.teleport(Vector3(19.0, FLOOR + 1.5, 10))
			_player.motor.data.velocity = Vector3(1.0, 2.0, -11.0)
			await _play(18, 0, 1)
		"core":
			_player.weapons.take_core()
			await _play(40, 0)
		"smoke":
			_player.health.current = 1.0
			await _play(1, InputCommand.Action.HEAL)
			await _play(24, 0)
	var dummy: TargetDummy = null
	if moment == "stab":  # Only goes off with somebody there.
		dummy = (load("res://world/target_dummy.tscn") as PackedScene).instantiate()
		dummy.position = Vector3(0, FLOOR + 0.01, -2.2)
		_world.add_child(dummy)
		await _play(3, 0)
	for part: Array in MOMENTS[weapon][moment]:
		var ticks: float = maxf(part[0], 0)
		if part[0] is float:  # A share of the reload.
			ticks = roundf(ticks * Ticks.from_seconds(_player.weapons.gun().tuning.reload_time))
		await _play(int(ticks), part[1], part[2] if part.size() > 2 else 0.0, part[3] if part.size() > 3 else 0.0)
	Engine.time_scale = 0.0
	await _take_pictures("%s_%s" % [weapon, moment])
	Engine.time_scale = 1.0
	if _player.weapons.data.carry_ticks > 0:
		_player.weapons.lose_core()
		await _play(60, 0)
	_player.weapons.data.ammo = 5
	if dummy:
		dummy.free()


func _play(ticks: int, buttons: int, forward: float = 0.0, turning: float = 0.0) -> void:
	for i: int in ticks:
		_player.input.yaw = turning * i
		_player.input.pitch = -0.6 if _state("Mantle") else 0.0
		if _player.weapons.data.kit in NEW_GUNS and buttons & RELOAD:
			_player.weapons.data.ammo = 0
		elif _player.weapons.gun() and _player.weapons.data.ammo == 5 and buttons & RELOAD:
			_player.weapons.data.ammo = 3
		_step(Vector2(0, forward), buttons)
		await process_frame


func _take_pictures(title: String) -> void:
	var own := _player.get_node(^"PlayerView/Camera3D") as Camera3D
	own.make_current()
	(await _picture()).save_png("%s/%s.png" % [_out, title])
	var sheet := Image.create_empty(CELL.x * 2, CELL.y * 3, false, Image.FORMAT_RGB8)
	var number := 0
	var camera := own.global_transform
	# [left hand, where the camera is from the palm; none is the player's eye]
	for shot: Array in [[false], [true], [false, Vector3(0.36, 0.06, -0.02)], [false, Vector3(-0.34, 0.08, -0.12)],
			[true, Vector3(-0.36, 0.05, -0.05)], [true, Vector3(0.30, -0.16, -0.16)]]:
		var arm := (_arms._left if shot[0] else _arms._right) as Skeleton3D
		var palm := arm.global_transform * Vector3(0.0, -0.01, -0.075)
		var from := camera.origin if shot.size() == 1 else palm + camera.basis * (shot[1] as Vector3)
		_eye.fov = 24.0 if shot.size() == 1 else 40.0
		_eye.look_at_from_position(from, palm, camera.basis.y)
		_eye.make_current()
		var picture := await _picture()
		picture.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, CELL), Vector2i(number % 2 * CELL.x, number / 2 * CELL.y))
		number += 1
	sheet.save_png("%s/%s_close.png" % [_out, title])
	own.make_current()


func _picture() -> Image:
	for i: int in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	return picture
