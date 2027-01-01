class_name DeathReplay
extends Node3D
## Whoever is killed in a match sees their last seconds once more, through the
## eyes of the killer, and can buy abilities beside it meanwhile. The match goes
## on: copies of the players act it out from the MatchRecord, and the real ones
## are hidden on this screen. Ends when the host brings the player back.

## Seconds before the death, and at most this share of MatchTuning.replay_time. The
## rest of that comes after it.
const BEFORE: float = 4.0
const BEFORE_SHARE: float = 0.8
## The same when it ends with the bullet, see KillCamera.play_quick().
const BULLET_TIME: float = KillCamera.QUICK.x + KillCamera.QUICK.y
## With less than this before it there is no bullet camera.
const LEAST_BEFORE_BULLET: float = 0.8
## Give up if the host does not bring the player back.
const MOST_WAIT: float = 4.0
## Seconds between making the copies, so that nobody notices.
const MAKE_EVERY: float = 0.4
## Parts of the screen that are about the real player.
const OWN_PARTS: Array[NodePath] = [^"Hud", ^"DamageNumbers", ^"HealthBar", ^"AbilityBar", ^"AmmoCounter"]
const SHOP_SIZE: Vector2 = Vector2(300, 420)

static var playing: bool = false

@export var player: Player
@export var hud: CanvasLayer
@export var kill_camera: KillCamera

## Copies of the players as others see them, by peer id.
var _copies: Dictionary[int, Player] = {}
## The copy that you look out of.
var _eyes: Player
var _make_in: float = 1.0
var _killer: int = 0
var _died_at: int = 0
## How many ticks ago the killer saw everyone else.
var _lag: int = 0
## Where the bullet came from, where it hit and where you stood, or nothing.
var _bullet: PackedVector3Array = []
var _now: int = 0
var _until: int = 0
var _time: float = 0.0
## Peer id to the last tick whose events were shown.
var _shown_to: Dictionary[int, int] = {}
## Peer id to [yaw and pitch before, now].
var _looks: Dictionary[int, Array] = {}
var _hidden: Array[Node3D] = []
var _stopped: Array[Node] = []
var _before: Camera3D
var _screen: Control = Control.new()
var _aim: Hud
var _title: Label
var _count: Label
var _shop: ShopCards = ShopCards.new()
var _panel: PanelContainer = PanelContainer.new()
var _note: Label


func _ready() -> void:
	Net.match_.killed.connect(play)
	Net.match_.respawned.connect(finish)
	Net.roster_changed.connect(_fill_shop)
	_build_screen.call_deferred()


func _exit_tree() -> void:
	playing = false


# --- The copies ---

func _make_copies(delta: float) -> void:
	_make_in -= delta
	if _make_in > 0.0 or not Net.is_online() or not Net.match_.running:
		return
	_make_in = MAKE_EVERY
	for id: int in _copies.keys():
		if not Net.match_.players.has(id):
			_copies[id].queue_free()
			_copies.erase(id)
	if Net.match_.players.size() < 2:
		return
	if _eyes == null:
		_eyes = _make(0)
		return
	for id: int in Net.match_.players:
		if not _copies.has(id):
			_copies[id] = _make(id)
			return


## With 0 for the one to look out of.
func _make(id: int) -> Player:
	var copy := NetMatch.PLAYER.instantiate() as Player
	copy.name = "Copy%d" % id if id else "Eyes"
	(copy.get_node(^"PlayerView/Camera3D") as Camera3D).current = false
	if id:
		RemotePlayer.dress(copy, id)
	else:
		copy.add_child(OwnShadow.new())
	copy.collision_layer = 0
	copy.collision_mask = 0
	copy.position = Vector3(0, -50, 0)
	add_child(copy)
	copy.set_slow_pace(player.slow_pace)
	copy.remove_from_group(&"players")
	copy.set_physics_process(false)
	copy.health.authority = false
	for part: Node in [copy.input, copy.get_node(^"PlayerView/Camera3D/WeaponView")]:
		part.set_process_unhandled_input(false)
	_rest(copy)
	return copy


func _rest(copy: Player) -> void:
	copy.hide()
	copy.process_mode = Node.PROCESS_MODE_DISABLED


# --- Playing ---

## The local player was just killed. lag is how far behind the host the killer
## saw everyone else, in ticks.
func play(killer: int, at_tick: int, lag: int, bullet: PackedVector3Array) -> void:
	var match_ := Net.match_
	if playing or not match_.players.has(killer) or killer == match_.local_id:
		return
	if match_.record.state_of(killer, at_tick - 1).is_empty():
		return
	kill_camera.finish()
	playing = true
	_killer = killer
	_died_at = at_tick
	_lag = lag
	_bullet = bullet if GameSettings.choice(GameSettings.BULLET_CAMERA) != GameSettings.BulletCamera.OFF else PackedVector3Array()
	_time = 0.0
	var length := match_.rules.tuning.replay_time
	if length - BULLET_TIME < LEAST_BEFORE_BULLET:
		_bullet = PackedVector3Array()
	var before := length - BULLET_TIME if _bullet else minf(BEFORE, length * BEFORE_SHARE)
	_now = at_tick - Ticks.from_seconds(before)
	_until = at_tick if _bullet else at_tick + Ticks.from_seconds(length - before)
	# Someone who just joined has less to show.
	if not match_.record.states.is_empty():
		_now = maxi(_now, match_.record.states.keys()[0] + lag)
	_hide_real()
	if _eyes == null:
		_eyes = _make(0)
	_shown_to.clear()
	_looks.clear()
	for id: int in match_.players:
		if id != killer and not _copies.has(id):
			_copies[id] = _make(id)
		var copy := _copy_of(id)
		copy.show_build(match_.players[id].build)
		copy.process_mode = Node.PROCESS_MODE_INHERIT
		_looks[id] = [Vector2.ZERO, Vector2.ZERO]
		_shown_to[id] = _time_of(id)
		# Twice, so that nothing slides in from where it was last.
		_pose(id)
		_pose(id)
	_before = get_viewport().get_camera_3d()
	(_eyes.get_node(^"PlayerView/Camera3D") as Camera3D).current = true
	player.input.is_still = true
	_show_screen()


func _copy_of(id: int) -> Player:
	return _eyes if id == _killer else _copies[id]


## What the killer saw of the others was a little old. But whoever died is dead
## at the same moment as the shot.
func _time_of(id: int) -> int:
	if id == _killer or (id == Net.match_.local_id and _now >= _died_at):
		return _now
	return _now - _lag


func finish() -> void:
	if not playing:
		return
	kill_camera.finish()
	playing = false
	for one: Node in _stopped:
		if is_instance_valid(one):
			one.process_mode = Node.PROCESS_MODE_INHERIT
	_stopped.clear()
	for one: Variant in _hidden:
		if is_instance_valid(one):
			(one as Node3D).show()
	_hidden.clear()
	for id: int in Net.match_.players:
		if Net.match_.players[id].has_node(^"Body"):
			(Net.match_.players[id].get_node(^"Body") as RemoteBody).covered = false
	for copy: Player in _copies.values() + [_eyes]:
		_rest(copy)
	if is_instance_valid(_before):
		_before.current = true
	player.input.is_still = false
	_screen.hide()
	_aim.process_mode = Node.PROCESS_MODE_DISABLED
	for part: NodePath in OWN_PARTS:
		(hud.get_node(part) as Control).show()
	(hud.get_node(^"MatchHud") as MatchHud).shows_markers = true
	if not _other_screen_open():
		player.input.capture_mouse()


func _other_screen_open() -> bool:
	return (hud.get_node(^"MultiplayerMenu") as MultiplayerMenu).is_open() or (hud.get_node(^"LoadoutScreen") as Control).visible \
			or (hud.get_node(^"BuyScreen") as Control).visible


## The real players go on without being seen or heard here.
func _hide_real() -> void:
	for id: int in Net.match_.players:
		var one := Net.match_.players[id]
		_hide(one)
		_stop(one.get_node(^"PlayerView"))
		if one.has_node(^"Body"):
			_stop(one.get_node(^"Body"))
			(one.get_node(^"Body") as RemoteBody).covered = true
	for fallen: Node3D in get_tree().get_nodes_in_group(&"fallen"):
		_hide(fallen)
	for child: Node in Net.match_.points.get_children():
		if child is Node3D and (child.get_script() as Script) and (child.get_script() as Script).resource_path in ["res://world/core_view.gd", "res://world/bomb_view.gd"]:
			_hide(child as Node3D)  # Where it is now, not where it was.


func _hide(one: Node3D) -> void:
	if one.visible:
		one.hide()
		_hidden.append(one)


## A sound that is cut off here would go on after the replay.
func _stop(one: Node) -> void:
	for sound: Node in one.find_children("*", "", true, false):
		if (sound is AudioStreamPlayer or sound is AudioStreamPlayer3D) and sound.get(&"playing"):
			sound.call(&"stop")
	one.process_mode = Node.PROCESS_MODE_DISABLED
	_stopped.append(one)


func _physics_process(_delta: float) -> void:
	if not playing or kill_camera.is_playing():
		return
	if _now < _until:
		_now += 1
	for id: int in _looks:
		if Net.match_.players.has(id) or id == _killer:
			_pose(id)
			_show_events(id)
	if _bullet and _now >= _died_at:
		_follow_bullet.call_deferred()  # After the flash and the sound of the shot.


func _follow_bullet() -> void:
	var you := Net.match_.local_id
	if not playing or _bullet.is_empty() or not _looks.has(you):
		return
	var others: Array[Node] = []
	for id: int in _looks:
		for part: NodePath in [^"PlayerView", ^"Body"]:
			if _copy_of(id).has_node(part):
				others.append(_copy_of(id).get_node(part))
	kill_camera.play_quick(_eyes, Net.color_of(_killer), _copies[you].get_node(^"Body") as RemoteBody, _bullet[0], _bullet[1], _bullet[2], others)
	_bullet.clear()
	_aim.hide()


## Puts a copy where the player was.
func _pose(id: int) -> void:
	var copy := _copy_of(id)
	var state := Net.match_.record.state_of(id, _time_of(id))
	copy.visible = not state.is_empty()
	if copy.visible:
		NetMatch.pose(copy, _looks[id], state[0], state[1], state[2])
		copy.collision_layer = 0


func _show_events(id: int) -> void:
	var copy := _copy_of(id)
	var until := _time_of(id)
	for tick: int in range(_shown_to[id] + 1, until + 1):
		for event: Array in Net.match_.record.events.get(tick, []):
			if event[0] == id:
				NetMatch.act_out(copy, event)
	_shown_to[id] = maxi(_shown_to[id], until)


func _process(delta: float) -> void:
	if not playing:
		_make_copies(delta)
		return
	_time += delta
	var length: float = Net.match_.rules.tuning.replay_time
	var comes_back := Net.match_.rules.comes_back()
	if not Net.match_.running or _time > length + (MOST_WAIT if comes_back else 0.0):
		finish()
		return
	_count.text = "Back in %d" % maxi(1, ceili(length - _time)) if comes_back else "You are back next round"
	if kill_camera.is_playing():
		return
	var share := Engine.get_physics_interpolation_fraction()
	for id: int in _looks:
		var copy := _copy_of(id)
		copy.input.yaw = lerp_angle(_looks[id][0].x, _looks[id][1].x, share)
		copy.input.pitch = lerpf(_looks[id][0].y, _looks[id][1].y, share)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- The screen ---

func _build_screen() -> void:
	_screen.theme = MenuStyle.theme()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Or a click beside the shop would catch the mouse.
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen.hide()
	hud.add_child(_screen)
	hud.move_child(_screen, hud.get_node(^"MatchHud").get_index())
	_title = MenuStyle.title(_screen, "", 30)
	_count = MenuStyle.text(_screen, "", 18, 0.8)
	for label: Label in [_title, _count]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var back := MenuStyle.plate(false, false, 18)
	back.skew = Vector2.ZERO
	back.bg_color = HealthBar.BACK
	_panel.add_theme_stylebox_override(&"panel", back)
	_panel.size = SHOP_SIZE
	_screen.add_child(_panel)
	var rows := VBoxContainer.new()
	_panel.add_child(rows)
	rows.add_child(_shop)
	_note = MenuStyle.text(rows, "", 14, 0.8)
	_shop.wanted.connect(_buy)
	_screen.resized.connect(_fit)
	_fit()


## Laid out for a screen 900 high, like the rest.
func _fit() -> void:
	var zoom := _screen.size.y / 900.0
	if zoom <= 0.0:
		return
	_panel.scale = Vector2.ONE * zoom
	_panel.position = Vector2(_screen.size.x - (SHOP_SIZE.x + 36.0) * zoom, _screen.size.y * 0.5 - SHOP_SIZE.y * 0.5 * zoom)
	for line: Array in [[_title, 732.0], [_count, 778.0]]:
		var label: Label = line[0]
		label.scale = Vector2.ONE * zoom
		label.position = Vector2(0.0, line[1] * zoom)
		label.size.x = _screen.size.x / zoom


func _show_screen() -> void:
	if _aim == null:
		_aim = Hud.new()
		_aim.player = _eyes
		_aim.shows_speed = false
		_aim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_aim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_screen.add_child(_aim)
		_screen.move_child(_aim, 0)
	_aim.process_mode = Node.PROCESS_MODE_INHERIT
	_aim.show()
	var buying := hud.get_node(^"BuyScreen") as BuyScreen
	if buying.visible:
		buying.put_away()
	for part: NodePath in OWN_PARTS:
		(hud.get_node(part) as Control).hide()
	(hud.get_node(^"MatchHud") as MatchHud).shows_markers = false
	_panel.visible = not player.slow_pace  # Nothing is for sale there.
	_title.text = ("Killed by %s" % Net.name_of(_killer)).to_upper()
	_note.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_screen.show()
	_fit()
	_fill_shop()


func _fill_shop() -> void:
	if playing:
		_shop.show_build(player.build, Net.earned())


func _buy(what: StringName) -> void:
	var build := player.build.copy()
	_note.text = AbilityShop.trade(build, what, Net.earned())
	if _note.text.is_empty():
		player.use_build(build)
	_fill_shop()
