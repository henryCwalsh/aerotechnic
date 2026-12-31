extends GameTest
## Checks the Avatar's moves in the air: double jump, ground pound, glide and wall climb.
## Also that a build can change at any moment.
## Groups: jump pound power glide climb off mixed change refill classes chaos

const POUND: int = InputCommand.Action.POUND
const DASH: int = InputCommand.Action.DASH
const GRAPPLE: int = InputCommand.Action.GRAPPLE
const UPDRAFT: int = InputCommand.Action.UPDRAFT
const BLINK: int = InputCommand.Action.BLINK
const FLOOR_SIZE: Vector3 = Vector3(400, 1, 400)

## Signal name to how often it came.
var _seen: Dictionary[String, int] = {}
## Whose signals are counted.
var _watched: Player


func _groups() -> Dictionary[String, Callable]:
	return {"jump": _jump, "pound": _pound, "power": _power, "glide": _glide, "climb": _climb_wall, "off": _off, "mixed": _mixed,
			"change": _change, "refill": _refill, "classes": _classes, "chaos": _chaos}


## Only the listed moves, or all of them.
func _become(only: Array = [], numbers: Dictionary = {}) -> void:
	_seen.clear()
	for title: String in ["air_jumped", "pound_started", "pounded", "pound_bounced", "wall_kicked"]:
		if not _player.abilities.get_signal_connection_list(title).is_empty() and _watched == _player:
			continue
		_player.abilities.connect(title, func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
			_seen[title] = _seen.get(title, 0) + 1)
	_watched = _player
	_step(NONE, InputCommand.Action.CLASS_AVATAR)
	var build := AvatarBuild.new()
	if not only.is_empty():
		for line: Array in AvatarBuild.SWITCHES:
			build.switches[line[0]] = StringName(line[0]) in only
	for line: Array in AvatarBuild.SLIDERS:
		if numbers.has(String(line[1])):
			build.set_number(line, numbers[String(line[1])])
	_player.use_build(build)
	_steps(25, NONE)


func _data() -> AbilityData:
	return _player.abilities.data


func _up() -> float:
	return _player.motor.data.velocity.y


func _tuning() -> AvatarTuning:
	return _player.abilities.avatar_tuning


func _drop_from(height: float, velocity: Vector3 = Vector3.ZERO) -> void:
	_player.motor.teleport(Vector3(0, height, 0))
	_player.motor.data.velocity = velocity
	_data().air_jumps_used = 0  # As if from the ground.
	_data().climb_used = false
	_data().air_updraft_used = false
	_step(NONE)


func _until(state: String, most: int, move: Vector2, buttons: int = 0, pitch: float = 0.0) -> int:
	for i: int in most:
		if _state(state):
			return i
		_step(move, buttons, 0.0, pitch)
	return most if _state(state) else -1


func _top(move: Vector2 = NONE, buttons: int = 0) -> float:
	var top := _player.global_position.y
	for i: int in 300:
		_step(move, buttons)
		top = maxf(top, _player.global_position.y)
		if _player.motor.data.grounded:
			break
	return top


func _open_world() -> void:
	await _new_world([_box(Vector3(0, -1, 0), FLOOR_SIZE)], Vector3(0, 0.02, 0))


func _jump() -> void:
	await _open_world()
	_become()
	_step(NONE, JUMP)
	_steps(15, NONE)
	var from := _player.global_position.y
	_step(NONE, JUMP)
	var top := _top()
	_check("jumps again in the air", _seen.get("air_jumped", 0) == 1 and absf(top - from - 1.6) < 0.1, "%.2f m higher" % (top - from))
	_step(NONE, JUMP)
	_steps(12, NONE)
	_step(NONE, JUMP)
	_steps(4, NONE)
	_step(NONE, JUMP)
	_check("once, and then hovers", _seen.air_jumped == 2 and _state("Hover"), _player.motor.state_name())

	_drop_from(30.0, Vector3(0, -10, -14))
	_step(Vector2(1, 0), JUMP)
	var velocity := _player.motor.data.velocity
	_check("turns without losing speed", velocity.x > 8.0 and _speed() > 13.9 and _up() > 7.0, velocity)

	_drop_from(0.6, Vector3(0, -6, -10))
	_step(FORWARD, JUMP)
	var early: int = _seen.air_jumped
	_until("Ground", 20, FORWARD)
	_check("just before landing it is an early jump instead", early == 3, early)

	_become([&"air_jump", &"sword"], {"air_jump_count": 3})
	_drop_from(20.0)
	for i: int in 6:
		_step(NONE, JUMP)
		_steps(5, NONE)
	_check("as many as the build says", _seen.air_jumped == 3, _seen)


func _pound() -> void:
	await _open_world()
	_become()
	_step(NONE, POUND)
	_check("needs air below", not _state("Pound"), _player.motor.state_name())
	_drop_from(10.0, Vector3(5, 5, 0))
	_step(NONE, POUND)
	var hang := 0
	while _state("Pound") and _up() > -1.0:
		_step(NONE)
		hang += 1
	var ticks := _until("Ground", 60, NONE)
	_check("hangs, then slams down", hang in [6, 7] and ticks > 5 and ticks < 20 and _seen.pounded == 1, "%d ticks, then %d" % [hang, ticks])
	_check("measures the fall", absf(_data().pound_fallen - 10.0) < 0.4, _data().pound_fallen)
	_step(NONE, JUMP)
	var top := _top()
	_check("jump bounces", _seen.pound_bounced == 1 and absf(top - 1.2 - 0.6 * _data().pound_fallen) < 0.15, "%.2f m" % top)

	_steps(60, NONE)
	_drop_from(10.0)
	_step(NONE, POUND)
	_until("Ground", 60, NONE)
	_steps(25, NONE)
	_step(NONE, JUMP)
	_check("not after the window", _seen.pound_bounced == 1 and _up() < 8.0, _up())
	_steps(60, NONE)

	_drop_from(10.0)
	_step(NONE, POUND)
	_until("Slide", 60, Vector2(1, 0), CROUCH)
	_check("crouch slides out the way you steer", _state("Slide") and _player.motor.data.velocity.x > 17.0, _player.motor.data.velocity)

	for floor_height: float in [0.05, 0.3]:
		await _new_world([_box(Vector3(0, -20, 0), FLOOR_SIZE), _box(Vector3(0, -floor_height, 0), Vector3(20, floor_height, 20))], Vector3(0, 0.02, 0))
		_become([], {"pound_speed": 80.0})
		var held := true
		for i: int in 8:
			_drop_from(12.0 + 0.17 * i)
			_step(NONE, POUND)
			_until("Ground", 90, NONE)
			held = held and absf(_player.global_position.y) < 0.02
		_check("80 m/s stops on a %.2f m floor" % floor_height, held, _player.global_position.y)

	# 68 degrees, too steep to stand on.
	await _ramp_world(10.0, 4.0, true)
	_become()
	_player.motor.teleport(Vector3(0, 16, -5.5))
	_step(NONE)
	_step(NONE, POUND)
	ticks = _until("Ground", 120, NONE)
	_check("slips off a steep slope and lands below", ticks > 0 and _player.global_position.y < 0.1 and _seen.pounded == 1, "%d ticks, %s" % [ticks, _player.global_position])


## A dummy beside the landing, then one right underneath, then behind a wall.
func _power() -> void:
	var hurt: Array[float] = []
	for case: Array in [[2.0, 12.0], [2.0, 3.0], [4.0, 12.0], [9.0, 12.0], [0.0, 12.0]]:
		await _range(case[0])
		_become()
		_drop_from(case[1])
		_step(NONE, POUND)
		_until("Ground", 60, NONE)
		hurt.append(5.0 - _dummy().get_node(^"Health").current)
	_check("hurts people nearby", hurt[0] >= 1.0 and hurt[0] <= 2.0, hurt)
	_check("less from lower down, and less further away", hurt[1] < hurt[0] and hurt[1] > 0.0 and hurt[2] < hurt[0] and hurt[2] > 0.0, hurt)
	_check("not out of reach", hurt[3] == 0.0, hurt[3])
	_check("most right underneath", hurt[4] >= hurt[0], hurt[4])
	_check("never yourself", _player.health.current == 5.0, _player.health.current)
	var wall: Array[GrayboxBlock] = [_box(Vector3(0, 0, -1.2), Vector3(10, 4, 0.3))]
	await _range(2.5, wall)
	_become()
	_drop_from(12.0)
	_step(NONE, POUND)
	_until("Ground", 60, NONE)
	_check("walls block it", _dummy().get_node(^"Health").current == 5.0, _dummy().get_node(^"Health").current)

	await _open_world()
	var other := (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	other.position = Vector3(2, 0.02, 0)
	_world.add_child(other)
	other.set_physics_process(false)
	await physics_frame
	await physics_frame
	for i: int in 5:
		_drive(other, NONE, 0, 0.0)
	_become()
	_drop_from(12.0)
	_step(NONE, POUND)
	_until("Ground", 60, NONE)
	_check("throws other players up", other.motor.data.velocity.y > 7.0 and other.motor.data.velocity.x > 2.0 and other.health.current < 5.0, other.motor.data.velocity)


func _glide() -> void:
	await _open_world()
	_become([&"glide", &"sword"])
	_drop_from(60.0)
	var began := _until("Glide", 60, NONE, JUMP)
	_steps(120, NONE, JUMP)
	_check("holding jump glides", began > 0 and _state("Glide") and absf(_up() + 2.2) < 0.1, "after %d ticks, %.2f m/s" % [began, _up()])
	_check("and gets up to speed", absf(_speed() - 12.0) < 0.3, "%.1f m/s" % _speed())
	for i: int in 90:
		_step(NONE, JUMP, 0.0, -0.9)
	_check("diving builds speed", _speed() > 20.0 and _up() < -10.0, _player.motor.data.velocity)
	var low := _player.global_position.y
	var fast := _speed()
	var top := low
	for i: int in 120:
		_step(NONE, JUMP, 0.0, 0.7)
		top = maxf(top, _player.global_position.y)
	_check("looking up turns speed into height", top > low + 3.0 and _speed() < fast, "%.1f m up, %.1f to %.1f m/s" % [top - low, fast, _speed()])
	_step(NONE)
	_check("letting go falls", _state("Air"), _player.motor.state_name())

	# Every way of looking up and down in turns must lose height.
	var worst := 1000.0
	for period: int in [20, 45, 90, 180]:
		for steep: float in [0.5, 1.2]:
			_drop_from(300.0, Vector3(0, 0, -28))
			_until("Glide", 60, NONE, JUMP)
			for i: int in 360:
				_step(NONE, JUMP, 0.0, steep if (i / period) % 2 else -steep)
			var from := _player.global_position.y
			for i: int in 720:
				_step(NONE, JUMP, 0.0, steep if (i / period) % 2 else -steep)
			worst = minf(worst, from - _player.global_position.y)
	_check("nobody climbs forever", worst > 5.0, "loses at least %.1f m in 12 s" % worst)

	_drop_from(60.0)
	_until("Glide", 60, NONE, JUMP)
	_steps(60, NONE, JUMP)
	for i: int in 60:
		_step(NONE, JUMP, PI / 2)
	_check("turns to where you look", _player.motor.data.velocity.x < -11.0, _player.motor.data.velocity)

	await _open_world()
	_become()
	_until("Air", 5, FORWARD, JUMP)
	var glided := false
	for i: int in 200:
		_step(FORWARD, JUMP)
		glided = glided or _state("Glide")
	_check("hopping with jump held never glides", not glided, _player.motor.state_name())


func _wall_ahead(height: float) -> void:
	await _new_world([_box(Vector3(0, -1, 0), FLOOR_SIZE), _box(Vector3(0, 0, -3), Vector3(20, height, 1))], Vector3(0, 0.02, 0))


func _climb_wall() -> void:
	await _wall_ahead(20.0)
	_become([&"wall_climb", &"sword"])
	var ticks := _until("Wall Climb", 60, FORWARD, JUMP)
	var from := _player.global_position.y
	var climbed := 0
	while _state("Wall Climb") and climbed < 100:
		_step(FORWARD, JUMP)
		climbed += 1
	var rise := _player.global_position.y - from
	_check("runs up a wall", ticks > 0 and climbed in range(46, 50) and rise > 5.0 and rise < 6.5, "%.1f m in %d ticks" % [rise, climbed])
	var again := false
	for i: int in 40:
		_step(FORWARD, JUMP)
		again = again or _state("Wall Climb")
	_check("only once", not again and not _data().glide_armed, _player.motor.state_name())
	_until("Ground", 200, NONE)
	_steps(3, NONE)
	_until("Wall Climb", 60, FORWARD, JUMP)
	_steps(10, FORWARD, JUMP)
	_step(FORWARD)
	_check("and again after landing, until jump is let go", _state("Air"), _player.motor.state_name())

	await _wall_ahead(20.0)
	_become([&"wall_climb", &"sword"])
	_until("Wall Climb", 60, FORWARD, JUMP)
	_steps(10, FORWARD, JUMP)
	_step(FORWARD, JUMP | CROUCH)
	_check("crouch drops", _state("Air"), _player.motor.state_name())

	await _wall_ahead(5.0)
	_become([&"wall_climb", &"sword"])
	_until("Wall Climb", 60, FORWARD, JUMP)
	ticks = _until("Mantle", 60, FORWARD, JUMP)
	_until("Ground", 60, FORWARD)
	_check("climbs onto the ledge", ticks > 0 and absf(_player.global_position.y - 5.0) < 0.1, _player.global_position)

	# Fast into the wall: held jump climbs, otherwise it kicks.
	for held: int in [0, JUMP]:
		await _wall_ahead(20.0)
		_become([&"wall_climb", &"wall_kick", &"sword"])
		_player.motor.teleport(Vector3(0, 3, 0))
		_player.motor.data.velocity = Vector3(0, 0, -15)
		var climbs := false
		for i: int in 20:
			_step(FORWARD, held)
			climbs = climbs or _state("Wall Climb")
		_check("fast into a wall, jump %s" % ("held: climbs" if held else "not held: kicks"),
				climbs == (held != 0) and _seen.get("wall_kicked", 0) == (0 if held else 1), _seen)

	# Beside the wall it is a wall run.
	await _new_world([_box(Vector3(0, -1, 0), FLOOR_SIZE), _box(Vector3(1.1, 0, -40), Vector3(1, 8, 100))], Vector3(0, 0.02, 0))
	_become()
	_steps(15, FORWARD)
	var ran := _until("Wall Run", 60, FORWARD, JUMP)
	_check("along a wall runs", ran > 0, _player.motor.state_name())


## Each move, with everything else on and its own switch off.
func _off() -> void:
	for case: Array in [[&"air_jump", "air_jumped"], [&"ground_pound", "pound_started"], [&"glide", "Glide"], [&"wall_climb", "Wall Climb"]]:
		var all := AvatarBuild.SWITCHES.map(func(line: Array) -> StringName: return line[0])
		for on: bool in [true, false]:
			await _wall_ahead(30.0)
			var list := all.duplicate()
			# The hover would take over the press.
			list.erase(&"hover")
			if not on:
				list.erase(case[0])
			_become(list)
			var states := {}
			_player.motor.teleport(Vector3(0, 25, 5))
			_step(NONE)
			_step(NONE, JUMP)
			for i: int in 60:
				_step(NONE, JUMP)
				states[_player.motor.state_name()] = true
			_step(NONE, POUND)
			_until("Ground", 200, NONE)
			_steps(5, NONE)
			for i: int in 90:
				_step(FORWARD, JUMP)
				states[_player.motor.state_name()] = true
			_check("%s is %s" % [case[0], "on" if on else "off"], (states.has(case[1]) or _seen.has(case[1])) == on, "%s %s" % [states.keys(), _seen])

	await _open_world()
	_player.set_class(load("res://classes/falcon.tres"))
	_drop_from(20.0)
	_step(NONE, POUND)
	_steps(30, NONE, JUMP)
	_check("other classes have none of them", _state("Air") and _data().air_jumps_used == 0, _player.motor.state_name())


func _mixed() -> void:
	await _open_world()
	_become()
	_drop_from(14.0)
	_step(NONE, POUND)
	_until("Slide", 60, FORWARD, CROUCH)
	var sliding := _speed()
	_step(FORWARD, CROUCH | JUMP)
	_steps(3, FORWARD, JUMP)
	_check("pound, slide, bounce keeps the speed", sliding > 18.0 and _speed() > 17.0 and _up() > 14.0 and _seen.get("pound_bounced", 0) == 1, "%.1f, then %s" % [sliding, _player.motor.data.velocity])
	_steps(20, FORWARD)
	_step(FORWARD, JUMP)
	var ticks := _until("Glide", 120, FORWARD, JUMP)
	_check("then double jump into a glide", ticks > 0 and _seen.get("air_jumped", 0) == 1, "%d ticks, %s" % [ticks, _player.motor.data.velocity])
	_steps(20, FORWARD, JUMP)
	_step(FORWARD, POUND)
	_check("pound out of a glide", _state("Pound"), _player.motor.state_name())

	_become([&"hover", &"glide", &"sword"])
	_drop_from(50.0)
	_step(FORWARD, JUMP)
	var hovered := _state("Hover")
	ticks = _until("Glide", 300, FORWARD, JUMP)
	_check("hover runs out into a glide", hovered and ticks > 90, "%d ticks" % ticks)

	for case: Array in [["dash", DASH, "Dash"], ["blink", BLINK, "Air"], ["updraft", UPDRAFT, "Air"]]:
		_become()
		_data().dash_cooldown_ticks = 0
		_data().blink_cooldown_ticks = 0
		_data().updraft_cooldown_ticks = 0
		if case[0] == "updraft":
			_become([&"ground_pound", &"updraft", &"sword"])
		_drop_from(40.0)
		_step(FORWARD, POUND)
		_steps(10, FORWARD)
		_step(FORWARD, case[1])
		_check("%s cancels a pound" % case[0], _state(case[2]) and _seen.get("pounded", 0) == 0, _player.motor.state_name())

	# Once in the air, and again after landing.
	_become([&"updraft"])
	_data().updraft_cooldown_ticks = 0
	_drop_from(40.0)
	_step(NONE, UPDRAFT)
	_check("the updraft works in the air", _player.motor.data.velocity.y > 10.0, _player.motor.data.velocity.y)
	_data().updraft_cooldown_ticks = 0
	_steps(20, NONE)
	var before := _player.motor.data.velocity.y
	_step(NONE, UPDRAFT)
	_check("but only once", _player.motor.data.velocity.y < before, _player.motor.data.velocity.y)
	_drop_from(1.0)
	_steps(60, NONE)
	_data().updraft_cooldown_ticks = 0
	_step(NONE, UPDRAFT)
	_check("from the ground after landing", _player.motor.data.velocity.y > 10.0, _player.motor.data.velocity.y)
	_data().updraft_cooldown_ticks = 0
	_steps(20, NONE)
	before = _player.motor.data.velocity.y
	_step(NONE, UPDRAFT)
	_check("and once more on the way", _player.motor.data.velocity.y > before, _player.motor.data.velocity.y)

	# Hook a block, let go, jump again.
	await _new_world([_box(Vector3(0, -1, 0), FLOOR_SIZE), _box(Vector3(0, 14, -20), Vector3(1.5, 1, 1.5))], Vector3(0, 0.02, 0))
	_become()
	_drop_from(6.0)
	_step(FORWARD, JUMP)
	_steps(3, FORWARD)
	_step(FORWARD, GRAPPLE, 0.0, atan2(14.5 - _player.motor.eye_position().y, 19.0))
	ticks = _until("Grapple", 60, FORWARD)
	_steps(5, FORWARD)
	_step(FORWARD, JUMP)
	var fast := _speed()
	_steps(2, FORWARD)
	_step(FORWARD, JUMP)
	_check("a hook gives the double jump back", ticks > 0 and _seen.get("air_jumped", 0) == 2 and _speed() >= fast - 0.5, "%s, %.1f m/s" % [_seen, _speed()])
	_drop_from(9.0)
	_step(FORWARD, POUND)
	_data().harpoon = AbilityData.Harpoon.STOWED
	_data().grapple_cooldown_ticks = 0
	_step(FORWARD, GRAPPLE, 0.0, atan2(14.5 - _player.motor.eye_position().y, 19.0 + _player.global_position.z))
	ticks = _until("Grapple", 20, FORWARD)
	_check("a hook cancels a pound", ticks >= 0, _player.motor.state_name())

	await _wall_ahead(20.0)
	_become()
	_until("Wall Climb", 60, FORWARD, JUMP)
	_steps(20, FORWARD, JUMP)
	_step(FORWARD)
	_until("Ground", 200, NONE)
	_steps(2, NONE)
	_until("Wall Climb", 60, FORWARD, JUMP)
	_steps(20, FORWARD, JUMP)
	# Let go and press again within the same tick pair, as a quick tap does.
	_player.motor.data.previous_buttons = 0
	_step(FORWARD, JUMP)
	_check("jumps off a climb", _player.motor.data.velocity.z > 6.0 and _up() > 6.0, _player.motor.data.velocity)


## The player's build with some lines changed.
func _changed(switches: Dictionary, numbers: Dictionary = {}) -> AvatarBuild:
	var build := _player.build.copy()
	build.switches.merge(switches, true)
	for line: Array in AvatarBuild.SLIDERS:
		if numbers.has(line[1]):
			build.set_number(line, numbers[line[1]])
	return build


func _hook_a_block() -> void:
	await _new_world([_box(Vector3(0, -1, 0), FLOOR_SIZE), _box(Vector3(0, 14, -20), Vector3(1.5, 1, 1.5))], Vector3(0, 0.02, 0))


func _grapple_it() -> void:
	_drop_from(6.0)
	_step(NONE, GRAPPLE, 0.0, atan2(14.5 - _player.motor.eye_position().y, 19.0))
	_until("Grapple", 60, NONE)
	_steps(4, NONE)


func _change() -> void:
	# The two grapples pull in different ways, so a change must let go.
	for fast: bool in [false, true]:
		await _hook_a_block()
		_become()
		_player.use_build(_changed({&"fast_harpoon": fast}))
		_grapple_it()
		var hooked := _state("Grapple")
		_player.use_build(_changed({&"fast_harpoon": not fast}))
		_step(NONE)
		_check("changing the grapple lets go (%s)" % fast, hooked and _state("Air") and _data().harpoon != AbilityData.Harpoon.PULLING, _player.motor.state_name())

	await _hook_a_block()
	_step(NONE, InputCommand.Action.TAKE_SWORD)
	_steps(20, NONE)
	_grapple_it()
	var by_sword := _state("Grapple")
	_step(NONE, InputCommand.Action.CLASS_AVATAR)
	_check("becoming an Avatar lets go of the katana's grapple", by_sword and _state("Air"), _player.motor.state_name())

	# A wall right behind leaves no room to blink.
	await _new_world([_box(Vector3(0, -1, 0), FLOOR_SIZE), _box(Vector3(0, 14, -20), Vector3(1.5, 1, 1.5)), _box(Vector3(0, 0, 1), Vector3(20, 60, 1))], Vector3(0, 0.02, 0))
	_become()
	_player.use_build(_changed({&"blink_any_way": false, &"wall_kick": false}))
	_drop_from(6.0)
	_step(NONE, GRAPPLE, 0.0, atan2(14.5 - _player.motor.eye_position().y, 19.0))
	_until("Grapple", 60, NONE)
	_player.motor.data.velocity = Vector3.ZERO
	var before := _state("Grapple")
	_step(NONE, BLINK)
	_check("a blink without room does not half let go", before and _data().blink_cooldown_ticks == 0
			and (_state("Grapple") == (_data().hops_left == 0)), "%s, %d hops" % [_player.motor.state_name(), _data().hops_left])

	await _open_world()
	_become()
	var weapons := _player.weapons
	for i: int in AvatarBuild.SWITCHES.size():
		var line := AvatarBuild.SWITCHES[i]
		if line[1] != "Weapons":
			break
		_player.use_build(AvatarBuild.new())
		_steps(20, NONE)
		_step(NONE, InputCommand.Action.TAKE_SNIPER)
		_steps(20, NONE)
		_step(NONE, InputCommand.Action.TAKE_SWORD)
		_steps(20, NONE)
		_player.use_build(_changed({line[0]: false}))
		_steps(20, NONE)
		var held := weapons.data.kit
		_step(NONE, InputCommand.Action.SWAP_KIT)
		_check("the swap key still swaps without the %s" % line[2], held in weapons.allowed_kits()
				and weapons.data.kit != held and weapons.data.kit in weapons.allowed_kits(), [held, weapons.data.kit])


## Nothing may come back by changing the build and changing it back.
func _refill() -> void:
	await _open_world()
	var takes: Array[int] = [InputCommand.Action.TAKE_GUN, InputCommand.Action.TAKE_SWORD, InputCommand.Action.TAKE_BOW,
		InputCommand.Action.TAKE_LAUNCHER, InputCommand.Action.TAKE_SHOTGUN, InputCommand.Action.TAKE_SNIPER]
	var weapon_lines := AvatarBuild.SWITCHES.filter(func(line: Array) -> bool: return line[1] == "Weapons")
	var problems: Array[String] = []
	for take: int in takes:
		for out: int in weapon_lines.size() + 1:
			_become()
			var ammo := {}
			for gun: Array in [[InputCommand.Action.TAKE_GUN, 7], [InputCommand.Action.TAKE_SHOTGUN, 3], [InputCommand.Action.TAKE_SNIPER, 2]]:
				_step(NONE, gun[0])
				_steps(20, NONE)
				_player.weapons.data.ammo = gun[1]
			_player.weapons.data.grenades = 1
			_step(NONE, take)
			_steps(5, NONE)
			var off := {}
			for i: int in weapon_lines.size():
				if i == out or (out == weapon_lines.size() and i != 1):
					off[weapon_lines[i][0]] = false
			_player.use_build(_changed(off))
			_steps(3, NONE)
			_player.use_build(AvatarBuild.new())
			for gun: Array in [["rifle", InputCommand.Action.TAKE_GUN], ["shotgun", InputCommand.Action.TAKE_SHOTGUN], ["sniper", InputCommand.Action.TAKE_SNIPER]]:
				_steps(20, NONE)
				_step(NONE, gun[1])
				_steps(1, NONE)
				ammo[gun[0]] = _player.weapons.data.ammo
			if ammo != {"rifle": 7, "shotgun": 3, "sniper": 2} or _player.weapons.data.grenades != 1:
				problems.append("%d without %d: %s" % [take, out, ammo])
	_check("weapons keep their ammo while they are off", problems.is_empty(), problems)

	_become()
	var most := _player.abilities.blast_tuning.satchel_charges
	_data().satchel_charges = 0
	_data().satchel_recharge_ticks = 100
	_data().fuel = 0.2
	_data().fuel_delay_ticks = 100
	_data().dash_cooldown_ticks = 100
	_data().speed_shot_cooldown_ticks = 100
	for step: int in 10:
		_player.use_build(_changed({&"satchels": step % 2 == 0, &"hover": step % 2 == 0, &"speed_shot": step % 2 == 0, &"dash": step % 2 == 0},
				{&"satchel_charges": 1.0 if step % 2 else 10.0, &"fuel_time": 0.2 if step % 2 else 8.0}))
		_step(NONE)
	_check("charges, fuel and cooldowns do not come back", most == 3 and _data().satchel_charges == 0 and _data().fuel <= 0.21
			and _data().dash_cooldown_ticks == 90 and _data().speed_shot_cooldown_ticks == 90,
			[_data().satchel_charges, _data().fuel, _data().dash_cooldown_ticks, _data().speed_shot_cooldown_ticks])


## Leaving the Avatar in the middle of any move, and coming back.
func _classes() -> void:
	var others: Array[int] = [InputCommand.Action.CLASS_ORIGINAL, InputCommand.Action.CLASS_JUNKRAT, InputCommand.Action.CLASS_FALCON]
	for other: int in others:
		var problems: Array[String] = []
		for state: int in MovementMotor.StateId.values():
			await _hook_a_block()
			var plain := [_player.motor.tuning, _player.abilities.sword_tuning, _player.abilities.gun_tuning,
					_player.abilities.blast_tuning, _player.abilities.updraft_tuning, _player.abilities.avatar_tuning]
			_become([], {"run_speed": 16.0, "gravity": 6.0})
			_grapple_it()
			if state == MovementMotor.StateId.MANTLE:
				continue  # Has a goal of its own, see the mantle tests.
			if state != MovementMotor.StateId.GRAPPLE:
				var command := InputCommand.new()
				_player.motor.change_state(state, command)
			_step(NONE, other)
			var now := [_player.motor.tuning, _player.abilities.sword_tuning, _player.abilities.gun_tuning,
					_player.abilities.blast_tuning, _player.abilities.updraft_tuning, _player.abilities.avatar_tuning]
			if now != plain:
				problems.append("%s keeps tuning" % state)
			_steps(2, NONE)
			if _player.motor.data.state not in [MovementMotor.StateId.AIR, MovementMotor.StateId.GROUND, MovementMotor.StateId.SLIDE]:
				problems.append("%s stays %s" % [state, _player.motor.state_name()])
			_steps(200, NONE)
			if not _player.motor.data.grounded:
				problems.append("%s never lands" % state)
			_step(NONE, InputCommand.Action.CLASS_AVATAR)
			if not is_equal_approx(_player.motor.tuning.run_speed, 16.0):
				problems.append("%s loses the build" % state)
		_check("leaving the Avatar in any move, to class %d" % others.find(other), problems.is_empty(), problems)

	# Tuning files that are loaded again while an Avatar.
	await _open_world()
	_become([], {"run_speed": 16.0})
	var fresh := _player._plain[&"movement"].duplicate() as MovementTuning
	fresh.stand_height = 1.9
	_player.before_new_tuning()
	_player.motor.set_tuning(fresh)
	_player.after_new_tuning()
	var kept := _player.motor.tuning.run_speed == 16.0 and _player.motor.tuning.stand_height == 1.9
	_step(NONE, InputCommand.Action.CLASS_ORIGINAL)
	_check("new tuning reaches the build and stays plain", kept and _player.motor.tuning == fresh and fresh.run_speed == 8.0, fresh.run_speed)


func _chaos() -> void:
	for map: Array in [["res://world/arena.tscn", Vector2(26, 32), 9.0], ["res://world/movement_test_room.tscn", Vector2(40, 40), 7.0]]:
		for test_seed: int in 4:
			await _load_map(map[0], Vector3(0, 0.02, 29))
			_become()
			_chaos_run(map, test_seed, [JUMP, GRAPPLE, POUND, InputCommand.Action.SPRINT], [CROUCH, DASH, BLINK, UPDRAFT, InputCommand.Action.SATCHEL,
					InputCommand.Action.SPEED_SHOT, InputCommand.Action.FIRE, InputCommand.Action.BLOCK, InputCommand.Action.NEXT_KIT], 0.95)
