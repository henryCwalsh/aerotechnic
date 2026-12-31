class_name BotInput
extends PlayerInput
## Plays by simple orders instead of a keyboard, for network tests.
## Orders: move, hold, tap (a button pressed every other tick), aim (peer id),
## press and press_every (a button pressed once every so many ticks),
## free (random moves of an Avatar too), at (a point), yaw, pitch, random (seed), strafe (ticks each way).

var orders: Dictionary = {}
var view_model_aim: Vector3 = Vector3.ZERO
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _count: int = 0


func give(new_orders: Dictionary) -> void:
	orders = new_orders
	_count = 0
	_random.seed = orders.get("random", 0)


func sample(tick: int) -> InputCommand:
	_count += 1
	var player := get_parent() as Player
	var command := InputCommand.new()
	command.tick = tick
	command.move = orders.get("move", Vector2.ZERO)
	command.buttons = orders.get("hold", 0)
	if _count % 2 == 0:
		command.buttons |= orders.get("tap", 0)
	if orders.has("press_every") and _count % int(orders.press_every) == 0:
		command.buttons |= orders.press
	if orders.has("strafe"):
		command.move.x = 1.0 if (_count / int(orders.strafe)) % 2 == 0 else -1.0
	if orders.has("random"):
		if _count % 10 == 1:
			orders.yaw = yaw + _random.randf_range(-0.9, 0.9)
			orders.pitch = _random.randf_range(-0.4, 0.5)
			orders.move = Vector2(_random.randf_range(-0.6, 0.6), 1)
			orders.hold = 0
			for button: int in [InputCommand.Action.JUMP, InputCommand.Action.CROUCH, InputCommand.Action.DASH,
					InputCommand.Action.FIRE, InputCommand.Action.GRAPPLE, InputCommand.Action.BLOCK,
					InputCommand.Action.SATCHEL, InputCommand.Action.LEAN_LEFT, InputCommand.Action.LEAN_RIGHT,
					InputCommand.Action.SPEED_SHOT]:
				orders.hold |= button if _random.randf() < 0.25 else 0
			if orders.get("free", false):
				for button: int in [InputCommand.Action.SPRINT, InputCommand.Action.BLINK, InputCommand.Action.UPDRAFT,
						InputCommand.Action.POUND, InputCommand.Action.NEXT_KIT, InputCommand.Action.SWAP_KIT]:
					orders.hold |= button if _random.randf() < 0.2 else 0
			elif _random.randf() < 0.05:
				orders.hold |= [InputCommand.Action.TAKE_GUN, InputCommand.Action.TAKE_SWORD,
						InputCommand.Action.TAKE_BOW, InputCommand.Action.TAKE_LAUNCHER,
						InputCommand.Action.CLASS_ORIGINAL, InputCommand.Action.CLASS_JUNKRAT, InputCommand.Action.CLASS_FALCON,
						InputCommand.Action.TAKE_SNIPER, InputCommand.Action.CLASS_RIFLE, InputCommand.Action.CLASS_KATANA,
						InputCommand.Action.SWAP_KIT][_random.randi() % 11]
	var target := Vector3.INF
	if orders.has("aim"):
		var enemy: Player = player.get_node(^"/root/Net").match_.players.get(int(orders.aim))
		if enemy:
			target = enemy.global_position + Vector3.UP * float(orders.get("height", 1.0))
	if orders.has("at"):
		target = orders.at
	if target.is_finite():
		var way := target - player.motor.eye_position()
		yaw = atan2(-way.x, -way.z)
		pitch = atan2(way.y, Vector2(way.x, way.z).length()) + float(orders.get("raise", 0.0))
		if orders.get("steady", false):
			pitch -= player.weapons.data.recoil.y
			yaw -= player.weapons.data.recoil.x
	else:
		yaw = orders.get("yaw", yaw)
		pitch = orders.get("pitch", pitch)
	if orders.has("random"):
		command.buttons |= take_over_recoil()
	command.yaw = yaw
	command.pitch = pitch
	return command
