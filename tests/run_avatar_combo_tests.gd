extends GameTest
## Checks that the Avatar's moves work together: every move out of every other
## one, random builds, the presets, all weapons, and long chains.
## Groups: pairs builds presets weapons chains

const Act: Dictionary = InputCommand.Action
const ARENA: Array = ["res://world/arena.tscn", Vector2(26, 32), 9.0]
const WEAPONS: Array[int] = [Act.TAKE_GUN, Act.TAKE_SWORD, Act.TAKE_BOW, Act.TAKE_LAUNCHER, Act.TAKE_SHOTGUN, Act.TAKE_SNIPER, Act.TAKE_SNIPER_SHOTGUN]
## How each first move begins.
const FIRST: Array[String] = ["run", "sprint", "slide", "jump", "hop", "air jump", "hover", "glide", "pound", "dash", "blink", "updraft",
	"grapple", "wall run", "wall climb", "wall kick", "satchel", "speed shot", "charge"]
const SECOND: Dictionary[String, int] = {
	"dash": Act.DASH, "blink": Act.BLINK, "updraft": Act.UPDRAFT, "grapple": Act.GRAPPLE, "pound": Act.POUND, "satchel": Act.SATCHEL,
	"speed shot": Act.SPEED_SHOT, "jump": Act.JUMP, "crouch": Act.CROUCH, "swap": Act.NEXT_KIT}

var _seen: Dictionary[String, int] = {}


func _groups() -> Dictionary[String, Callable]:
	return {"pairs": _pairs, "builds": _builds, "presets": _presets, "weapons": _weapons, "chains": _chains}


# --- Helpers ---

func _become(build: AvatarBuild) -> void:
	_step(NONE, Act.CLASS_AVATAR)
	_player.use_build(build)
	_steps(25, NONE)
	_seen.clear()
	for title: String in ["dashed", "blinked", "updrafted", "grapple_fired", "pound_started", "pounded", "pound_bounced", "satchel_thrown", "injecting",
			"air_jumped", "slide_jumped", "power_slid", "wall_kicked", "hopped", "bunny_hopped", "charge_jumped"]:
		_player.abilities.connect(title, func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
			_seen[title] = _seen.get(title, 0) + 1)


func _data() -> AbilityData:
	return _player.abilities.data


func _move() -> MoveData:
	return _player.motor.data


func _count(title: String) -> int:
	return _seen.get(title, 0)


func _hold(count: int, move: Vector2, buttons: int = 0, yaw: float = 0.0, pitch: float = 0.0) -> void:
	for i: int in count:
		_step(move, buttons, yaw, pitch)


## Steps until the state comes. False if it does not.
func _until(state: String, most: int, move: Vector2, buttons: int = 0, yaw: float = 0.0, pitch: float = 0.0) -> bool:
	for i: int in most:
		if _state(state):
			return true
		_step(move, buttons, yaw, pitch)
	return _state(state)


func _ready_again() -> void:
	var data := _data()
	data.dash_cooldown_ticks = 0
	data.blink_cooldown_ticks = 0
	data.updraft_cooldown_ticks = 0
	data.grapple_cooldown_ticks = 0
	data.pound_cooldown_ticks = 0
	data.speed_shot_cooldown_ticks = 0


func _place(at: Vector3, velocity: Vector3 = Vector3.ZERO) -> void:
	_player.motor.teleport(at)
	_player.abilities.reset()
	_move().velocity = velocity


# --- Every move out of every other ---

## A wall runs along the right at x = 1.5, another stands across at z = -60,
## and a block hangs ahead.
func _playground() -> void:
	await _new_world([_box(Vector3(0, -1, 0), Vector3(400, 1, 400)), _box(Vector3(41.5, 0, 0), Vector3(1, 40, 80)),
			_box(Vector3(0, 0, -60), Vector3(80, 40, 1)), _box(Vector3(0, 13, -25), Vector3(2, 1, 2))], Vector3(0, 0.02, 0))
	var build := AvatarBuild.new()
	build.switches[&"air_updraft"] = true
	_become(build)


## Brings the player into the first move. False if that failed.
func _begin(first: String) -> bool:
	_place(Vector3(0, 0.02, 0))
	_hold(3, NONE)
	match first:
		"run":
			_hold(30, FORWARD)
			return _speed() > 7.5
		"sprint":
			_hold(30, FORWARD, Act.SPRINT)
			return _speed() > 11.0
		"slide":
			_hold(30, FORWARD, Act.SPRINT)
			_hold(5, FORWARD, CROUCH)
			return _state("Slide")
		"jump":
			_hold(20, FORWARD)
			_step(FORWARD, JUMP)
			_hold(10, FORWARD)
			return _state("Air")
		"hop":
			_hold(20, FORWARD)
			var hops := _count("bunny_hopped")
			_hold(90, FORWARD, JUMP)
			return _count("bunny_hopped") > hops
		"air jump":
			_place(Vector3(0, 12, 0), Vector3(0, 0, -9))
			_step(FORWARD)
			_step(FORWARD, JUMP)
			_hold(4, FORWARD)
			return _data().air_jumps_used == 1
		"hover":
			_place(Vector3(0, 12, 0), Vector3(0, 0, -9))
			_data().air_jumps_used = 9
			_step(FORWARD)
			_data().air_jumps_used = 9
			_hold(8, FORWARD, JUMP)
			return _state("Hover")
		"glide":
			_place(Vector3(0, 25, 0), Vector3(0, -4, -9))
			_step(FORWARD)
			_data().glide_armed = true
			_hold(12, FORWARD, JUMP)
			_data().glide_armed = true
			return _until("Glide", 60, FORWARD, JUMP)
		"pound":
			_place(Vector3(0, 25, 0), Vector3(0, 0, -9))
			_step(FORWARD)
			_step(FORWARD, Act.POUND)
			_hold(3, FORWARD)
			return _state("Pound")
		"dash":
			_hold(20, FORWARD)
			_step(FORWARD, Act.DASH)
			_hold(4, FORWARD)
			return _state("Dash")
		"blink":
			_hold(20, FORWARD)
			_step(FORWARD, Act.BLINK)
			_step(FORWARD)
			return _data().blink_cooldown_ticks > 0
		"updraft":
			_hold(20, FORWARD)
			_step(FORWARD, Act.UPDRAFT)
			_hold(5, FORWARD)
			return _move().velocity.y > 10.0
		"grapple":
			_step(NONE, Act.GRAPPLE, 0.0, 0.46)
			var pulled := _until("Grapple", 40, NONE, 0, 0.0, 0.46)
			_hold(5, NONE)
			return pulled
		"wall run":
			_place(Vector3(40.4, 3, 20), Vector3(0, 0, -11))
			var ran := _until("Wall Run", 10, FORWARD)
			_hold(4, FORWARD)
			return ran
		"wall climb":
			_place(Vector3(0, 3, -58), Vector3(0, 0, -8))
			var climbed := _until("Wall Climb", 20, FORWARD, JUMP)
			_hold(4, FORWARD, JUMP)
			return climbed
		"wall kick":
			_place(Vector3(0, 6, -56), Vector3(0, 0, -13))
			var kicks := _count("wall_kicked")
			_hold(20, FORWARD)
			return _count("wall_kicked") > kicks
		"satchel":
			_step(NONE, Act.SATCHEL, 0.0, -1.5)
			_hold(12, NONE)
			_step(FORWARD, Act.SATCHEL)
			_hold(6, FORWARD)
			return _move().velocity.y > 5.0
		"speed shot":
			_step(FORWARD, Act.SPEED_SHOT)
			_hold(40, FORWARD)
			return _player.abilities.speed_boost() > 1.0
		"charge":
			_hold(50, NONE, CROUCH)
			return _data().charge_ticks > 40
	return false


func _keys_of(first: String) -> int:
	match first:
		"slide", "charge": return CROUCH
		"hover", "glide", "wall climb", "hop": return JUMP
		"sprint": return Act.SPRINT
	return 0


## What must have happened right after the second move, or "" if it is fine.
func _missing(first: String, second: String, before: Dictionary) -> String:
	var happened := true
	match second:
		"dash": happened = _count("dashed") > before.seen.get("dashed", 0)
		"blink": happened = _count("blinked") > before.seen.get("blinked", 0) or first == "wall climb"
		"updraft": happened = _count("updrafted") > before.seen.get("updrafted", 0)
		"grapple": happened = _count("grapple_fired") > before.seen.get("grapple_fired", 0) or first == "grapple"
		"pound":
			happened = _count("pound_started") > before.seen.get("pound_started", 0) or before.grounded or first == "pound" or before.low
		"satchel": happened = _count("satchel_thrown") > before.seen.get("satchel_thrown", 0)
		"speed shot": happened = _count("injecting") > before.seen.get("injecting", 0) or first in ["speed shot", "grapple"]
		"swap": happened = _player.weapons.data.kit != before.kit
		"jump": happened = _move().velocity.y > before.rise + 0.5 or first in ["pound", "dash", "updraft", "satchel", "glide", "hover"] or _state("Hover")
	return "" if happened else "%s did not happen (now %s)" % [second, _player.motor.state_name()]


func _pairs() -> void:
	await _playground()
	var number := 0
	for first: String in FIRST:
		var problems: Array[String] = []
		var stops: Array[String] = []
		for second: String in SECOND:
			for weapon: int in [WEAPONS[number % 6], WEAPONS[(number + 3) % 6]]:
				number += 1
				_place(Vector3(0, 0.02, 0))
				_step(NONE, weapon)
				_hold(25, NONE)
				var label := "%s > %s with %s" % [first, second, _player.weapons.kit_name()]
				if not _begin(first):
					problems.append(label + ": the first move failed, " + _player.motor.state_name())
					continue
				_ready_again()
				var speed := _speed()
				var before := {"seen": _seen.duplicate(), "kit": _player.weapons.data.kit, "rise": _move().velocity.y, "grounded": _move().grounded,
					"low": _player.motor.is_floor_within(1.0)}
				var keys := _keys_of(first)
				if second in ["jump", "crouch"]:
					_step(FORWARD, keys & ~SECOND[second])
				_step(FORWARD, (keys & ~JUMP if second in ["dash", "blink", "updraft"] else keys) | SECOND[second])
				var missing := _missing(first, second, before)
				if missing:
					problems.append("%s: %s" % [label, missing])
				# A pound stops on purpose, a jump ends the burst of a dash, and
				# whoever faces a wall runs into it.
				if _speed() < speed - 0.8 and speed > 5.0 and second != "pound" and label.find("dash > jump") < 0 and first != "wall kick":
					stops.append("%s %.0f to %.0f" % [label, speed, _speed()])
				_hold(20, FORWARD, CROUCH if second == "crouch" else 0)
				if not _player.global_position.is_finite() or not _move().velocity.is_finite():
					problems.append(label + ": not a number")
				# Let go of everything: all of it must end by itself.
				var wait := 0
				while wait < 600 and not (_state("Ground") and _speed() < 0.1 and _data().harpoon == AbilityData.Harpoon.STOWED):
					_step(NONE)
					wait += 1
				_hold(20, NONE)
				var data := _data()
				if wait == 600 or _move().body_height != 1.8 or data.hops_left != 0 or data.hop_chain != 0 or data.charge_ticks != 0 \
						or data.power_sliding or data.air_jumps_used != 0 or data.glide_armed or _move().lean != 0.0:
					problems.append("%s: something stuck, %s, height %.1f, hops %d, chain %d, harpoon %d" % [label, _player.motor.state_name(),
							_move().body_height, data.hops_left, data.hop_chain, data.harpoon])
		_check("%s into everything" % first, problems.is_empty(), problems if problems else "%d ways" % (SECOND.size() * 2))
		_check("%s: nothing kills the speed" % first, stops.is_empty(), stops)


# --- Builds nobody would think of ---

func _random_build(random: RandomNumberGenerator, way: int) -> AvatarBuild:
	var build := AvatarBuild.new()
	for line: Array in AvatarBuild.SWITCHES:
		build.switches[line[0]] = random.randf() < 0.65 if way == 0 else true
	for line: Array in AvatarBuild.SLIDERS:
		build.set_number(line, [snappedf(random.randf_range(line[4], line[5]), line[6]), line[4], line[5]][way])
	return build


## The most this build may move in one tick, except for blinks.
func _furthest_step() -> float:
	var abilities := _player.abilities
	return (maxf(maxf(abilities.avatar_tuning.pound_speed, abilities.updraft_tuning.pull_speed_max), 45.0) + 12.0) * Ticks.DELTA


func _builds() -> void:
	for i: int in 9:
		var random := RandomNumberGenerator.new()
		random.seed = 100 + i
		await _load_map(ARENA[0], Vector3(0, 0.02, 29))
		var way := 1 if i == 0 else 2 if i == 1 else 0
		_become(_random_build(random, way))
		print("smallest numbers" if way == 1 else "biggest numbers" if way == 2 else "random build %d" % i)
		_chaos_run(ARENA, 50 + i, [JUMP, Act.GRAPPLE, Act.POUND, Act.SPRINT], [CROUCH, Act.DASH, Act.BLINK, Act.UPDRAFT, Act.SATCHEL,
				Act.SPEED_SHOT, Act.FIRE, Act.BLOCK, Act.NEXT_KIT, Act.RELOAD, Act.LEAN_LEFT], _furthest_step(), _player.abilities.gun_tuning.blink_distance + 2.0)
		_place(Vector3(0, 0.02, 29))
		_hold(200, NONE)
		_check("and stands still after", _state("Ground") and _speed() < 0.01 and _data().harpoon == AbilityData.Harpoon.STOWED, _player.motor.state_name())


# --- Presets ---

func _open(blocks: Array[GrayboxBlock] = []) -> void:
	var all: Array[GrayboxBlock] = [_box(Vector3(0, -1, 0), Vector3(900, 1, 900))]
	all.append_array(blocks)
	await _new_world(all, Vector3(0, 0.02, 0))


## Holds jump and swings the view from side to side while strafing that way.
func _hop_and_strafe(ticks: int, buttons: int = 0) -> float:
	var yaw := 0.0
	var side := 1.0
	var best := 0.0
	for i: int in ticks:
		if i % 45 == 0:
			side = -side
		yaw -= side * deg_to_rad(120.0) * Ticks.DELTA
		_step(Vector2(side, 0), JUMP | buttons, yaw)
		best = maxf(best, _speed())
	return best


func _top(ticks: int = 200, move: Vector2 = NONE) -> float:
	var top := _player.global_position.y
	for i: int in ticks:
		_step(move)
		top = maxf(top, _player.global_position.y)
	return top


func _presets() -> void:
	for title: String in AvatarPresets.ALL:
		await _open()
		_become(AvatarPresets.make(title))
		_hold(60, FORWARD, 0 if title == "Speed demon" else Act.SPRINT)
		var run := _speed()
		var fastest := _hop_and_strafe(420)
		var has := _player.abilities.mobility
		var wanted: float = 25.0 if title in ["Bunny hopper", "Speed demon"] else 20.0 if title == "Everything" else 7.5
		_check("%s: runs %.1f, hops up to" % [title, run], fastest > wanted and run > 7.9, "%.1f m/s" % fastest)
		_place(Vector3(0, 0.02, 0))
		_hold(5, NONE)
		for name: String in ["dash", "updraft", "blink"]:
			_ready_again()
			var seen := _count({"dash": "dashed", "updraft": "updrafted", "blink": "blinked"}[name])
			_step(FORWARD, SECOND[name])
			_check("%s: %s is %s" % [title, name, has.get(name)], (_count({"dash": "dashed", "updraft": "updrafted", "blink": "blinked"}[name]) > seen) == has.get(name), "")
			_hold(120, NONE)
	# The copies of real classes must play like them.
	var heights: Array[float] = []
	var pulls: Array[Vector3] = []
	for real: bool in [true, false]:
		await _open([_box(Vector3(0, 9, -20), Vector3(1.5, 1, 1.5))])
		if real:
			_player.set_class(load("res://classes/falcon.tres"))
			_hold(26, NONE)
		else:
			_become(AvatarPresets.make("Falcon"))
		_step(NONE, Act.DASH if real else Act.UPDRAFT)
		heights.append(_top())
		_hold(10, NONE)
		_step(FORWARD, Act.GRAPPLE, 0.0, 0.41)
		_hold(70, FORWARD)
		pulls.append(_player.global_position)
	_check("Falcon's updraft is the same", absf(heights[0] - heights[1]) < 0.01, heights)
	_check("and the grapple", pulls[0].distance_to(pulls[1]) < 0.05 and pulls[0].z < -15.0, pulls)

	await _open([_box(Vector3(0, 0, -14), Vector3(30, 12, 1))])
	_become(AvatarPresets.make("Junkrat"))
	_hold(20, FORWARD)
	_step(FORWARD, Act.SATCHEL, 0.0, -1.4)
	_hold(10, FORWARD)
	_step(FORWARD, Act.SATCHEL)
	for i: int in 60:
		_step(FORWARD)
	_check("Junkrat: a satchel into a wall kick", _count("wall_kicked") >= 1, _seen)

	await _range(3.0)
	_become(AvatarPresets.make("Katana"))
	_step(FORWARD, Act.DASH)
	_hold(20, FORWARD)
	_check("Katana: the dash cuts", _dummy().get_node(^"Health").current < 100.0, _dummy().get_node(^"Health").current)


# --- Weapons ---

func _weapons() -> void:
	await _range(8.0)
	_become(AvatarBuild.new())
	var weapon := _player.weapons
	var ammo: Dictionary[int, int] = {}
	for take: int in WEAPONS:
		_step(NONE, take)
		_hold(25, NONE)
		var shots := [0]
		var count := func(_a: Variant = null) -> void: shots[0] += 1
		for title: String in ["fired", "volley_fired", "swung", "projectile_launched"]:
			weapon.connect(title, count)
		_hold(50, NONE, Act.FIRE)
		_hold(60, NONE)
		for title: String in ["fired", "volley_fired", "swung", "projectile_launched"]:
			weapon.disconnect(title, count)
		_check("%s fires" % weapon.kit_name(), shots[0] > 0 and weapon.data.kit == WeaponHolder.TAKE_ACTIONS[take], shots[0])
		if weapon.holds_gun():
			ammo[weapon.data.kit] = weapon.data.ammo
			_check("and used ammo", weapon.data.ammo < weapon.gun().tuning.magazine_size, weapon.data.ammo)
		_hold(20, NONE, Act.BLOCK)
		_check("the block key does its thing", weapon.data.kit in [WeaponHolder.Kit.BOW, WeaponHolder.Kit.LAUNCHER] or weapon.data.aim > 0.5
				or weapon.data.blocking or weapon.data.push_used, weapon.data.aim)
		if weapon.holds_shotgun():
			ammo[weapon.data.kit] = weapon.data.ammo
		_hold(60, NONE)
	var random := RandomNumberGenerator.new()
	random.seed = 4
	var wrong := ""
	for i: int in 60:
		_step(NONE, (WEAPONS + ([Act.NEXT_KIT, Act.LAST_KIT, Act.SWAP_KIT] as Array[int]))[random.randi() % 10])
		_hold(20 if i % 3 else 3, NONE)
		if ammo.has(weapon.data.kit) and weapon.data.ammo != ammo[weapon.data.kit]:
			wrong = "%s has %d, not %d" % [weapon.kit_name(), weapon.data.ammo, ammo[weapon.data.kit]]
			break
	_check("every gun keeps its ammo through 60 swaps", wrong.is_empty(), wrong if wrong else ammo)
	for take: int in [Act.TAKE_GUN, Act.TAKE_SHOTGUN, Act.TAKE_SNIPER, Act.TAKE_SNIPER_SHOTGUN]:
		_step(NONE, take)
		_hold(25, NONE)
		_step(NONE, Act.RELOAD)
		_hold(170, NONE)
		_check("%s reloads" % weapon.kit_name(), weapon.data.ammo == weapon.gun().tuning.magazine_size, weapon.data.ammo)
	_step(NONE, Act.TAKE_GUN)
	_hold(25, NONE)
	_hold(20, NONE, Act.LEAN_LEFT)
	_check("the rifle leans", _move().lean == -1.0, _move().lean)
	_hold(20, NONE)

	await _range(2.0)
	_become(AvatarBuild.new())
	_step(NONE, Act.TAKE_SWORD)
	_hold(25, NONE)
	_step(NONE, Act.GRAPPLE)
	_hold(20, NONE)
	_check("the grapple key stabs up close", _count("grapple_fired") == 0 and _dummy().get_node(^"Health").current <= 50.0, _dummy().get_node(^"Health").current)
	await _range(3.0)
	_become(AvatarBuild.new())
	_step(NONE, Act.TAKE_SWORD)
	_hold(25, NONE)
	_step(FORWARD, Act.DASH)
	_hold(16, FORWARD)
	_check("a dash with the katana cuts", _dummy().get_node(^"Health").current == 70.0, _dummy().get_node(^"Health").current)


# --- Chains ---

func _chains() -> void:
	await _open()
	_become(AvatarBuild.new())
	_hold(40, FORWARD, Act.SPRINT)
	var log: Array = [snappedf(_speed(), 0.1)]
	_hold(3, FORWARD, CROUCH | Act.SPRINT)
	log.append(snappedf(_speed(), 0.1))
	_hold(8, FORWARD, CROUCH | Act.SPRINT)
	_step(FORWARD, JUMP | Act.SPRINT)
	log.append(snappedf(_speed(), 0.1))
	for i: int in 5:
		var hops := _count("bunny_hopped")
		for t: int in 60:
			_step(FORWARD, JUMP | Act.SPRINT)
			if _count("bunny_hopped") > hops:
				break
		log.append(snappedf(_speed(), 0.1))
	var rising := true
	for i: int in range(1, log.size()):
		rising = rising and log[i] >= log[i - 1] - 0.6
	_check("sprint, power slide, slide jump, five hops keeps getting faster", rising and log[-1] > 19.0 and _count("slide_jumped") == 1, log)

	await _open([_box(Vector3(0, 20, -25), Vector3(2, 1, 2))])
	_become(AvatarBuild.new())
	_step(FORWARD, Act.GRAPPLE, 0.0, 0.64)
	var steps: Array = [_until("Grapple", 40, FORWARD, 0, 0.0, 0.64)]
	for i: int in 60:
		if not _state("Grapple"):
			break
		_step(FORWARD)
	if _state("Grapple"):
		_step(FORWARD, JUMP)  # Lets go early.
	log = ["release %.1f" % _speed()]
	_hold(5, FORWARD)
	_step(FORWARD, JUMP)
	steps.append(_count("air_jumped") == 1)
	log.append("air jump %.1f" % _speed())
	steps.append(_until("Glide", 100, FORWARD, JUMP))
	_hold(20, FORWARD, JUMP, 0.0, -0.5)
	log.append("glide %.1f at %.1f m" % [_speed(), _player.global_position.y])
	_step(FORWARD, Act.POUND | CROUCH)
	steps.append(_state("Pound"))
	steps.append(_until("Slide", 90, FORWARD, CROUCH))
	log.append("slide %.1f" % _speed())
	_check("grapple, release, air jump, glide, pound, slide", not steps.has(false) and _speed() > 14.0, "%s %s" % [steps, log])

	await _open([_box(Vector3(0, 0, -10), Vector3(30, 5, 12))])
	_become(AvatarBuild.new())
	_hold(8, FORWARD)
	_step(FORWARD, JUMP)
	steps = [_until("Wall Climb", 60, FORWARD, JUMP), _until("Mantle", 90, FORWARD, JUMP)]
	for i: int in 60:
		if not _state("Mantle"):
			break
		_step(FORWARD)
	_step(FORWARD)
	var speed := _speed()
	_step(FORWARD, Act.UPDRAFT)
	steps.append(_count("updrafted") == 1)
	var top := _top(60, FORWARD)
	_check("wall climb, mantle, updraft", not steps.has(false) and top > 12.0, "%s, %.1f m/s on top, then %.1f m up" % [steps, speed, top])

	await _open()
	_become(AvatarBuild.new())
	_step(NONE, Act.SATCHEL, 0.0, -1.5)
	_hold(12, NONE)
	_step(FORWARD, Act.SATCHEL)
	log = [snappedf(_speed(), 0.1)]
	for i: int in 200:
		_step(FORWARD, JUMP)
		if _count("hopped") > 0:
			break
	log.append(snappedf(_speed(), 0.1))
	log.append(snappedf(_hop_and_strafe(180), 0.1))
	_check("satchel, boosted hop, air strafes", _count("hopped") == 1 and log[2] > log[1] + 2.0, log)


	# Holding jump all the way: jump, air jump, hover until the fuel is gone, glide.
	await _open()
	_become(AvatarBuild.new())
	_hold(20, FORWARD)
	_step(FORWARD, JUMP)
	_hold(12, FORWARD)
	_step(FORWARD, JUMP)
	_hold(12, FORWARD)
	steps = [_count("air_jumped") == 1, _until("Hover", 5, FORWARD, JUMP)]
	steps.append(_until("Glide", 200, FORWARD, JUMP))
	_check("jump, air jump, hover, glide", not steps.has(false), steps)

	# Everything at once: one move happens and nothing breaks.
	await _open()
	_become(AvatarBuild.new())
	_hold(20, FORWARD)
	_step(FORWARD, JUMP)
	_hold(20, FORWARD)
	_step(FORWARD, JUMP | CROUCH | Act.DASH | Act.BLINK | Act.UPDRAFT | Act.GRAPPLE | Act.POUND | Act.SATCHEL | Act.SPEED_SHOT | Act.FIRE | Act.BLOCK | Act.NEXT_KIT)
	_check("all keys on one tick", _move().velocity.is_finite(), [_seen, _player.motor.state_name(), _move().velocity])
	_hold(300, NONE)
	_check("and it all ends", _state("Ground") and _speed() < 0.01 and _move().body_height == 1.8, _player.motor.state_name())
