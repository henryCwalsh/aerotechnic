class_name NetState
## Turns simulation state into plain values for the network and back.
## New variables in MoveData, WeaponData or AbilityData are picked up by themselves.

## What signals may carry over the network.
static var event_types: Array[Script] = [ShotResult, MeleeHit, ProjectileHit]
const COMMAND_SIZE: int = 32

## Players have different instance ids on every computer, so ids are sent as peer ids.
static var peer_of: Dictionary[int, int] = {}
static var instance_of: Dictionary[int, int] = {}

static var _names: Dictionary[Script, Array] = {}


static func pack(data: Object) -> Array:
	var values: Array = []
	for name: StringName in _names_of(data):
		values.append(_to_wire(name, data.get(name)))
	return values


static func unpack(values: Array, into: Object) -> Object:
	var names := _names_of(into)
	if values.size() != names.size():
		return into
	for i: int in names.size():
		_from_wire(into, names[i], values[i])
	return into


## Everything that decides what a player does next, except health.
static func save(player: Player) -> Array:
	return [pack(player.motor.data), pack(player.weapons.data), pack(player.abilities.data),
			player.stamina.current, player.stamina.regen_delay_ticks]


static func restore(player: Player, state: Array) -> void:
	player.motor.restore(unpack(state[0], MoveData.new()) as MoveData)
	player.weapons.data = unpack(state[1], WeaponData.new()) as WeaponData
	player.abilities.data = unpack(state[2], AbilityData.new()) as AbilityData
	player.stamina.current = state[3]
	player.stamina.regen_delay_ticks = state[4]
	player.follow_loadout()


## True if two saved states match, apart from tiny rounding differences.
static func same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	match typeof(a):
		TYPE_ARRAY:
			if a.size() != b.size():
				return false
			for i: int in a.size():
				if not same(a[i], b[i]):
					return false
			return true
		TYPE_FLOAT:
			return absf(a - b) < 0.002
		TYPE_VECTOR3, TYPE_VECTOR2:
			return a.distance_squared_to(b) < 0.000004
	return a == b


## The arguments of a signal. Each is a plain value, one of event_types, or a
## shotgun's list of ShotResults.
static func pack_event(arguments: Array) -> Array:
	return arguments.map(func(argument: Variant) -> Variant:
		if argument is Array:
			return [-1, (argument as Array).map(func(shot: ShotResult) -> Array: return pack(shot))]
		if argument is Object:
			return [event_types.find((argument as Object).get_script()), pack(argument)]
		return argument)


static func unpack_event(wire: Array) -> Array:
	return wire.map(func(argument: Variant) -> Variant:
		if not argument is Array:
			return argument
		if argument[0] >= 0:
			return unpack(argument[1], event_types[argument[0]].new())
		var shots: Array[ShotResult] = []
		for values: Array in argument[1]:
			shots.append(unpack(values, ShotResult.new()))
		return shots)


# --- Commands. A fixed size, and nothing in them is trusted. ---

static func write_command(to: StreamPeerBuffer, command: InputCommand, view_tick: float) -> void:
	to.put_u32(command.tick)
	to.put_float(command.yaw)
	to.put_float(command.pitch)
	to.put_float(command.move.x)
	to.put_float(command.move.y)
	to.put_u64(command.buttons)
	to.put_float(view_tick)


## Returns [command, view tick], or nothing if the numbers make no sense.
static func read_command(from: StreamPeerBuffer) -> Array:
	var command := InputCommand.new()
	command.tick = from.get_u32()
	command.yaw = from.get_float()
	command.pitch = clampf(from.get_float(), -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	command.move = Vector2(from.get_float(), from.get_float())
	command.buttons = from.get_u64()
	var view_tick := from.get_float()
	if not (is_finite(command.yaw) and is_finite(command.pitch) and command.move.is_finite() and is_finite(view_tick)):
		return []
	command.move = command.move.limit_length(1.0)
	return [command, view_tick]


## The same rounding the network causes, so prediction and host agree exactly.
static func as_sent(command: InputCommand) -> InputCommand:
	var buffer := StreamPeerBuffer.new()
	write_command(buffer, command, 0.0)
	buffer.seek(0)
	return read_command(buffer)[0]


static func _names_of(data: Object) -> Array:
	var script: Script = data.get_script()
	if not _names.has(script):
		var names: Array = []
		for property: Dictionary in script.get_script_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				names.append(StringName(property.name))
		_names[script] = names
	return _names[script]


static func _to_wire(name: StringName, value: Variant) -> Variant:
	match name:
		&"grapple_enemy":
			return peer_of.get(value, 0)
		&"swing_hits", &"dash_hits", &"dagger_hits":
			return (value as Array).map(func(id: int) -> int: return peer_of.get(id, 0))
		&"projectiles":
			return (value as Array).map(func(one: ProjectileData) -> Array: return pack(one))
	# Or what is remembered would change along with the player.
	return (value as PackedInt32Array).duplicate() if value is PackedInt32Array else value


static func _from_wire(into: Object, name: StringName, value: Variant) -> void:
	match name:
		&"grapple_enemy":
			into.set(name, instance_of.get(value, 0))
		&"swing_hits", &"dash_hits", &"dagger_hits":
			(into.get(name) as Array).assign((value as Array).map(func(id: int) -> int: return instance_of.get(id, 0)))
		&"projectiles":
			(into.get(name) as Array).assign((value as Array).map(
					func(one: Array) -> ProjectileData: return unpack(one, ProjectileData.new())))
		_:
			into.set(name, (value as PackedInt32Array).duplicate() if value is PackedInt32Array else value)
