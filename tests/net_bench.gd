class_name NetBench
extends Node
## Lets the host's test script steer and question the other game processes.

signal answered(id: int, answer: Dictionary)

var hits: int = 0
var kills: int = 0
var hurt: int = 0
var heads: int = 0
## Signals seen, as "peer:signal" to count.
var seen: Dictionary[String, int] = {}
var worst_step: float = 0.0
var news: Array[String] = []
## Shots that were fired in replays of a death.
var acted: int = 0
var _eyes: Player
var _last: Dictionary[int, Vector3] = {}
var _watched: Dictionary[int, Player] = {}

@onready var net: Node = get_node(^"/root/Net")


func _ready() -> void:
	net.news.connect(func(text: String) -> void: news.append(text))


## What the damage numbers would show, as [amount, headshot].
var numbers: Array = []


func _process(_delta: float) -> void:
	var game: NetMatch = net.match_
	for id: int in game.players:
		var player := game.players[id]
		if _watched.get(id) == player:
			continue
		_watched[id] = player
		if id == game.local_id:
			player.input.set_script(BotInput)
			player.weapons.hit_confirmed.connect(func(killed: bool, headshot: bool) -> void:
				hits += 1
				heads += 1 if headshot else 0
				kills += 1 if killed else 0)
			player.weapons.bullet_returned.connect(func(shot: ShotResult) -> void:
				hits += 1 if shot.damage > 0.0 else 0
				kills += 1 if shot.killed else 0)
			player.weapons.melee_hit.connect(func(hit: MeleeHit) -> void:
				hits += 1
				kills += 1 if hit.killed else 0)
			player.health.damaged.connect(func(_amount: float) -> void: hurt += 1)
			player.weapons.damage_dealt.connect(func(amount: float, headshot: bool, _place: Vector3, _victim: int) -> void: numbers.append([amount, headshot]))
		for part: Object in [player.weapons, player.abilities, player.health]:
			for one: Dictionary in part.get_script().get_script_signal_list():
				var key := "%d:%s" % [id, one.name]
				part.connect(one.name, func(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
					seen[key] = seen.get(key, 0) + 1)


func _physics_process(_delta: float) -> void:
	var eyes: Player = net.match_.local.get_node(^"../DeathReplay")._eyes if net.match_.local else null
	if eyes and eyes != _eyes:
		_eyes = eyes
		eyes.weapons.fired.connect(func(_shot: ShotResult) -> void: acted += 1)
	for id: int in net.match_.players:
		var at: Vector3 = net.match_.players[id].global_position
		if id != net.match_.local_id and _last.has(id):
			worst_step = maxf(worst_step, at.distance_to(_last[id]))
		_last[id] = at


@rpc("authority", "call_local", "reliable")
func order(orders: Dictionary) -> void:
	var player: Player = net.match_.local
	if player and player.input is BotInput:
		(player.input as BotInput).give(orders)


@rpc("authority", "call_remote", "reliable")
func switch_team() -> void:
	net.switch_team()


@rpc("authority", "call_local", "reliable")
func add_floor(at: Vector3, size: Vector3) -> void:
	var block := GrayboxBlock.new()
	block.position = at
	block.size = size
	get_tree().current_scene.add_child(block)


@rpc("authority", "call_local", "reliable")
func clear_counts() -> void:
	hits = 0
	numbers.clear()
	kills = 0
	hurt = 0
	heads = 0
	seen.clear()
	worst_step = 0.0
	net.match_.corrections = 0


## Changes lines of this player's Avatar: switches by property, numbers by "file/property".
@rpc("authority", "call_local", "reliable")
func change_build(changes: Dictionary) -> void:
	var build: AvatarBuild = net.match_.local.build.copy()
	if AbilityShop.owned(build).is_empty():  # Like somebody who bought all they can.
		for one: StringName in [&"satchels", &"grapple", &"updraft"]:
			build.switches[one] = true
		build.switches[&"wall_kick"] = true
	for key: StringName in changes:
		if build.switches.has(key):
			build.switches[key] = changes[key]
		for line: Array in AvatarBuild.SLIDERS:
			if AvatarBuild.key_of(line) == key:
				build.set_number(line, changes[key])
	if changes.has(&"kits"):
		build.kits.assign(changes[&"kits"])
	if changes.has(&"butterfly"):  # The rig passes it on.
		GameSettings.choose(GameSettings.PEN_STYLE, 1 if changes[&"butterfly"] else 0)
	if changes.has(&"recoil"):  # The same for the first gun, the rifle.
		GameSettings.slide(GameSettings.RECOIL[0], changes[&"recoil"])
	build.limit()  # Like every build that a player can make.
	AbilityShop.fit(build, net.earned())
	net.match_.local.use_build(build)


## What a broken or cheating copy of the game might send.
@rpc("authority", "call_remote", "reliable")
func send_bad_builds() -> void:
	var game: NetMatch = net.match_
	var now := game.local.current_tick
	var huge := game.local.build.to_wire()
	huge.fill(1e30)
	var broken := huge.duplicate()
	broken.fill(NAN)
	for bad: Variant in [null, 5, "x", [], [1, 2], PackedFloat32Array(), PackedFloat32Array([1, 2, 3]), broken]:
		game._change_build.rpc_id(1, now, bad)
	game._change_build.rpc_id(1, "soon", huge)
	for i: int in 500:
		game._change_build.rpc_id(1, now, huge)


## The same number on two computers if they play this Avatar in exactly the same way.
static func fingerprint(player: Player) -> int:
	var abilities := player.abilities
	var all: Array = []
	for file: Resource in [abilities.mobility, player.motor.tuning, abilities.sword_tuning, abilities.gun_tuning,
			abilities.blast_tuning, abilities.updraft_tuning, abilities.avatar_tuning]:
		for property: Dictionary in file.get_script().get_script_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				all.append(file.get(property.name))
	return hash(var_to_bytes(all))


@rpc("authority", "call_remote", "reliable")
func bad_connection(delay: Vector2, loss: float) -> void:
	net.match_.fake_delay = delay
	net.match_.fake_loss = loss


@rpc("authority", "call_remote", "reliable")
func question() -> void:
	answer.rpc_id(1, describe())


## A client that claims to be the host. Only the host may say what is played.
@rpc("authority", "call_remote", "reliable")
func send_nonsense() -> void:
	net._new_match.rpc_id(1, 0, 0, 77, 0)
	net._welcome.rpc_id(1, 0, 0, 77, -9)


@rpc("any_peer", "call_remote", "reliable")
func answer(what: Dictionary) -> void:
	answered.emit(multiplayer.get_remote_sender_id(), what)


func own_carry() -> int:
	return net.match_.local.weapons.data.carry_ticks if net.match_.local else 0


func describe() -> Dictionary:
	var game: NetMatch = net.match_
	var mood: MapMood = null
	if get_tree().current_scene:
		mood = get_tree().current_scene.get_node(^"TestRig/Atmosphere").mood
	var places := {}
	var shown := {}
	for id: int in game.players:
		var player := game.players[id]
		places[id] = player.motor.data.position
		shown[id] = {"kit": player.weapons.data.kit, "loadout": player.weapons.data.loadout,
				"shotgun": player.weapons.holds_shotgun(), "ammo": player.weapons.data.ammo,
				"satchel": player.abilities.data.satchel_stage, "health": player.health.current,
				"kits": player.weapons.allowed_kits(), "returns": player.weapons.returns_blocked,
				"blocking": player.weapons.data.blocking, "state": player.motor.data.state,
				"reloading": player.weapons.data.reload_ticks > 0,
				"moves": fingerprint(player), "stowed": player.weapons.ammo_of(WeaponHolder.Kit.GUN),
				"aim": player.weapons.data.aim, "pen_tick": player.weapons.data.pen_tick}
	var core: Object = game.rules.core
	var replay := game.local.get_node(^"../DeathReplay")
	var feed: KillFeed = game.local.get_node(^"../HudLayer/KillFeed")
	var signs: Array = game.local.get_node(^"../HudLayer/Minimap").things(game.local).map(func(thing: Object) -> Array: return [thing.icon, thing.place, thing.yaw, thing.text])
	return {"feed": feed._rows.map(func(row: KillFeed.Row) -> Array: return [row.killer, row.victim, row.icon, row.headshot, row.no_scope]), "minimap": signs, "weather": net.weather, "mood": mood.resource_path if mood else "", "replay": [replay.playing, get_viewport().get_camera_3d().global_position, -get_viewport().get_camera_3d().global_basis.z], "acted": acted, "balls": game.rules.balls().map(func(ball: Object) -> Array: return [ball.stage, ball.holder, ball.shown_place(), ball.is_loose()]), "core": [core.stage, core.holder, core.shown_place() if core.points else Vector3.ZERO, own_carry(), core.is_loose()], "map": get_tree().current_scene.scene_file_path, "rules": game.rules.pack(), "team": net.team_of(game.local_id), "news": news,
			"places": places, "shown": shown, "hits": hits, "kills": kills, "hurt": hurt, "heads": heads, "numbers": numbers, "final": game.local.get_node(^"../KillCamera").is_playing(), "seen": seen,
			"corrections": game.corrections, "roster": net.roster, "worst_step": worst_step,
			"changed": [game.local.motor.tuning.run_speed, game.local.health.maximum, game.rules.goal(), game.rules.core.tuning.throw_speed],
			"names": net.roster.values().map(func(entry: Dictionary) -> String: return entry.name),
			"tick": game.local.current_tick, "view_delay": game.tick - game._view_tick}
