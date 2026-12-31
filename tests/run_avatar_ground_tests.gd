extends GameTest
## Checks what the Avatar does on foot: sprinting, slides, jumps and hops.
## Groups: sprint slide leap charge hops strafe others

const SPRINT: int = InputCommand.Action.SPRINT
const AIM: int = InputCommand.Action.BLOCK
const RIGHT: Vector2 = Vector2(1, 0)


func _groups() -> Dictionary[String, Callable]:
	return {"sprint": _sprint, "slide": _slide, "leap": _leap, "charge": _charge, "hops": _hops, "strafe": _strafe, "others": _others}


## An Avatar with some switches and numbers changed.
func _become(switches: Dictionary = {}, numbers: Dictionary = {}) -> void:
	await _flat_world()
	var build := AvatarBuild.new()
	for name: StringName in switches:
		build.switches[name] = switches[name]
	for key: StringName in numbers:
		build.numbers[key] = numbers[key]
	_player.use_build(build)
	_step(NONE, InputCommand.Action.CLASS_AVATAR)
	_steps(30, NONE)


func _ability() -> AbilityData:
	return _player.abilities.data


func _heard(signal_name: StringName) -> Array:
	var count := [0]
	_player.abilities.connect(signal_name, func() -> void: count[0] += 1)
	return count


## Highest point of the feet until landing.
func _top(move: Vector2 = NONE, buttons: int = 0) -> float:
	var top := 0.0
	for i: int in 300:
		_step(move, buttons)
		top = maxf(top, _player.global_position.y)
		if _player.motor.data.grounded:
			break
	return top


func _sprint() -> void:
	await _become()
	_steps(60, FORWARD)
	_check("runs at 8", absf(_speed() - 8.0) < 0.05, _speed())
	_steps(40, FORWARD, SPRINT)
	_check("sprints at 11.5", absf(_speed() - 11.5) < 0.05, _speed())
	_steps(40, Vector2(1, 1), SPRINT)
	_check("also diagonally", absf(_speed() - 11.5) < 0.1, _speed())
	_steps(80, RIGHT, SPRINT)
	_check("slower sideways", absf(_speed() - 9.4) < 0.1, _speed())
	_steps(120, FORWARD, SPRINT | AIM)
	_check("aiming stops it", _speed() < 8.0, _speed())
	await _become()
	_steps(40, FORWARD, SPRINT)
	_step(FORWARD, SPRINT | JUMP)
	_steps(20, FORWARD, SPRINT)
	_check("a jump keeps it", absf(_speed() - 11.5) < 0.05, _speed())
	await _become({&"sprint": false})
	_steps(60, FORWARD, SPRINT)
	_check("off: no sprint", absf(_speed() - 8.0) < 0.05, _speed())
	await _become({&"always_sprint": true})
	_steps(60, FORWARD)
	var without := _speed()
	_steps(120, FORWARD, SPRINT)
	_check("always sprint, and the key runs", without > 11.4 and absf(_speed() - 8.0) < 0.05, [without, _speed()])
	await _become()
	_steps(120, FORWARD, SPRINT | CROUCH)
	_check("no sprinting while crouched", _speed() < 3.6, _speed())


## How far a slide goes, and its best speed.
func _slide_out(hold: int) -> Array:
	_steps(60, FORWARD, hold)
	var start := _player.global_position
	var best := 0.0
	for i: int in 400:
		_step(FORWARD, hold | CROUCH)
		best = maxf(best, _speed())
		if i > 2 and not _state("Slide"):
			break
	return [start.distance_to(_player.global_position), best]


func _slide() -> void:
	await _become()
	var heard := _heard(&"power_slid")
	var plain := _slide_out(0)
	_check("a slide out of a run is a normal one", heard[0] == 0 and absf(plain[1] - 11.0) < 0.2, plain)
	await _become()
	heard = _heard(&"power_slid")
	var power := _slide_out(SPRINT)
	_check("out of a sprint it goes much further", heard[0] == 1 and power[0] > plain[0] * 2.0 and power[1] > 15.0, power)
	_check("and ends", not _ability().power_sliding and not _state("Slide"), _player.motor.state_name())
	await _become({&"power_slide": false})
	var off := _slide_out(SPRINT)
	_check("off: a normal slide", off[0] < power[0] * 0.7 and not _ability().power_sliding, off)


func _leap() -> void:
	for on: bool in [true, false]:
		await _become({&"slide_jump": on})
		var heard := _heard(&"slide_jumped")
		_steps(60, FORWARD, SPRINT)
		_steps(20, FORWARD, SPRINT | CROUCH)
		var before := _speed()
		_step(FORWARD, SPRINT | CROUCH | JUMP)
		var after := _speed()
		var top := _top(FORWARD, SPRINT)
		_check("slide jump %s" % on, (after > before + 2.0 and top > 1.5 and heard[0] == 1) if on
				else (after < before + 0.1 and top < 1.3 and heard[0] == 0), "%.1f -> %.1f m/s, %.2f m high" % [before, after, top])
	# Again and again must stay within its limit.
	await _become()
	var best := 0.0
	for i: int in 1500:
		var grounded := _player.motor.data.grounded
		_step(FORWARD, SPRINT | CROUCH | (JUMP if grounded and i % 12 == 0 else 0))
		best = maxf(best, _speed())
	_check("sliding and jumping forever stays within the caps", best < 22.1, best)


func _charge() -> void:
	for case: Array in [[60, 5.9, 6.1, 1], [21, 2.8, 4.2, 0], [0, 1.1, 1.3, 0]]:
		await _become()
		var heard := _heard(&"charge_jumped")
		_steps(case[0], NONE, CROUCH)
		_step(NONE, (CROUCH if case[0] else 0) | JUMP)
		var top := _top()
		_check("%d ticks of charge" % case[0], top > case[1] and top < case[2] and heard[0] == case[3], "%.2f m" % top)
	await _become({&"charge_jump": false})
	_steps(60, NONE, CROUCH)
	_step(NONE, CROUCH | JUMP)
	var plain := _top()
	_check("off: a normal jump", plain < 1.3, "%.2f m" % plain)
	await _become()
	_steps(60, FORWARD, SPRINT)
	_steps(30, FORWARD, SPRINT | CROUCH)
	_check("sliding does not charge", _state("Slide") and _ability().charge_ticks == 0, _ability().charge_ticks)


## Speed after each hop with jump held all the time.
func _hold_jump(count: int, move: Vector2 = FORWARD, more: int = SPRINT) -> Array[float]:
	_steps(60, FORWARD, more)
	var speeds: Array[float] = []
	var hops := [0]
	_player.abilities.bunny_hopped.connect(func() -> void: hops[0] += 1)
	for i: int in count * 60:
		var before: int = hops[0]
		if _player.global_position.z < -80.0:  # Not off the edge of the world.
			_player.motor.set_body_position(_player.global_position + Vector3(0, 0, 150))
		_step(move, more | JUMP)
		if hops[0] > before:
			speeds.append(snappedf(_speed(), 0.01))
			if speeds.size() == count:
				break
	return speeds


func _hops() -> void:
	await _become({&"hover": false, &"glide": false, &"air_jump": false})
	var speeds := _hold_jump(12)
	_check("holding jump hops every time and builds speed", speeds.size() == 12 and speeds[3] > speeds[0] + 3.0, speeds)
	_check("but not past the cap", speeds.size() == 12 and speeds[-1] > 21.9 and speeds[-1] <= 22.01, speeds.back())
	_check("hops in a row are counted", _ability().hop_chain >= 12, _ability().hop_chain)
	_steps(90, NONE)
	_check("standing ends the row", _ability().hop_chain == 0, _ability().hop_chain)
	await _become({&"auto_hop": false, &"hover": false, &"glide": false, &"air_jump": false})
	_check("off: holding does nothing", _hold_jump(3).is_empty(), _speed())
	await _become({&"bunny_hop": false})
	_check("and neither without bunny hop", _hold_jump(3).is_empty(), _speed())
	await _become({}, {&"movement/bunny_hop_late_time": 0.0, &"movement/bunny_hop_early_time": 0.0})
	_check("auto hop needs no timing window", _hold_jump(3).size() == 3, _speed())

	# Turning: running forward, then steering right on the hop.
	for turn: float in [0.0, 1.0]:
		await _become({&"air_strafe": false}, {&"avatar/hop_turn": turn, &"movement/air_acceleration": 0.0, &"movement/air_turn_degrees_per_second": 0.0})
		_steps(60, FORWARD, SPRINT)
		_step(FORWARD, SPRINT | JUMP)
		for i: int in 60:
			if _player.motor.data.grounded:
				break
			_step(RIGHT, JUMP)
		_step(RIGHT, JUMP)
		var way := _player.motor.data.velocity
		_check("hop turn %d" % turn, (way.x > 10.0) == (turn == 1.0), way)

	# The strong hop after a launch and the bunny hop must not both count.
	await _become()
	_steps(60, FORWARD, SPRINT)
	var strong := _heard(&"hopped")
	var normal := _heard(&"bunny_hopped")
	_step(FORWARD, SPRINT | JUMP)
	_steps(10, FORWARD, SPRINT | JUMP)
	_ability().hops_left = 1
	for i: int in 60:
		_step(FORWARD, SPRINT | JUMP)
		if strong[0] + normal[0] > 0:
			break
	_steps(3, FORWARD, SPRINT | JUMP)
	_check("one landing, one hop", strong[0] == 1 and normal[0] == 0 and _speed() < 14.0, [strong[0], normal[0], _speed()])


## Hops while holding right and turning right, like a player with a mouse.
func _strafe_run(degrees: float) -> float:
	_steps(60, FORWARD, SPRINT)
	_step(FORWARD, SPRINT | JUMP)
	var yaw := 0.0
	var start := _speed()
	for i: int in 30:
		yaw -= deg_to_rad(degrees) * Ticks.DELTA
		_step(RIGHT, 0, yaw)
	return _speed() - start


func _strafe() -> void:
	for degrees: float in [60.0, 120.0, 200.0]:
		await _become()
		var gain := _strafe_run(degrees)
		_check("turning %d degrees a second while strafing gains speed" % degrees, gain > 0.5 and gain < 6.0, "+%.2f m/s in half a second" % gain)
	await _become()
	_check("no turning, almost no gain", _strafe_run(0.0) < 0.2, _speed())
	await _become({&"air_strafe": false})
	_check("off: no gain", absf(_strafe_run(120.0)) < 0.01, _speed())
	await _become({&"bunny_hop": false}, {&"avatar/air_strafe_speed_cap": 12.0})
	_check("stops at the cap", _strafe_run(200.0) < 0.51, _speed())


func _others() -> void:
	for path: String in ["original", "falcon", "new_class"]:
		await _flat_world()
		_player.set_class(load("res://classes/%s.tres" % path))
		_steps(30, NONE)
		_steps(60, FORWARD, SPRINT)
		var run := _speed()
		var slide := _slide_out(SPRINT)
		_steps(60, NONE, CROUCH)
		_step(NONE, CROUCH | JUMP)
		var top := _top()
		_check("%s neither sprints, power slides nor charges" % path, absf(run - 8.0) < 0.05 and slide[1] < 11.1 and top < 1.3, [run, slide, top])
		_check("%s does not hop by holding jump" % path, _hold_jump(2).is_empty() and _ability().hop_chain == 0, _speed())
		await _flat_world()
		_player.set_class(load("res://classes/%s.tres" % path))
		_steps(30, NONE)
		_check("%s does not gain by strafing" % path, absf(_strafe_run(120.0)) < 0.01, _speed())
