class_name WorldSounds
extends Node3D
## What you hear of the map: its air, bullets that land or pass close, and how
## the space around you and the walls in between change every other sound.
## Also the volume settings. Only listens to the match, never changes it.

## At most this many bullets and cases at once. Then the furthest gives way.
const VOICES: int = 18
const LOOKS_PER_SECOND: float = 10.0
## Behind a wall: what is left above this many Hz is cut, and how loud it stays.
const MUFFLED_HZ: float = 1200.0
const CLEAR_HZ: float = 5000.0
const MUFFLED_CUT: float = -46.0
const CLEAR_CUT: float = -24.0
const REMOTE_SIZE: float = 10.0
## Twice as near for the same loudness is 6 dB less.
const MUFFLED_SIZE: float = 5.0
## From here on guns of others sound from afar, in metres.
const FAR_FROM: float = 28.0
## A bullet this close to your head is heard passing.
const WHIZ: float = 2.4
const HEART_TIME: float = 1.05
## Wet share, size and damping of the room around you.
const OUTSIDE: Vector3 = Vector3(0.035, 0.4, 0.75)
const ROOM: Vector3 = Vector3(0.12, 0.3, 0.55)
const HALL: Vector3 = Vector3(0.17, 0.62, 0.45)
const HALL_FROM: float = 450.0  # Cubic metres.
## The rain from under a roof: what is left above this many Hz is cut, and how
## much quieter it gets. Beside an open edge it is half of that.
const DRY_HZ: float = 900.0
const OPEN_HZ: float = 16000.0
const DRY_QUIETER: float = -7.0

static var here: WorldSounds

@export var player: Player
@export var atmosphere: Atmosphere

var _voices: Array[AudioStreamPlayer3D] = []
var _told: Array[AudioStreamPlayer] = []
var _air: AudioStreamPlayer = AudioStreamPlayer.new()
var _rope: AudioStreamPlayer = AudioStreamPlayer.new()
var _rope_share: float = 0.0
var _space: Vector3 = OUTSIDE
## 0 in the rain to 1 in a room.
var _sheltered: float = 0.0
var _wait: float = 0.0
var _heart: float = 0.0
## 0 in the open to 1 behind a wall, for each other player.
var _behind: Dictionary[int, float] = {}


func _ready() -> void:
	here = self
	for i: int in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = Sounds.EFFECTS
		voice.max_distance = 70.0
		add_child(voice)
		_voices.append(voice)
	for i: int in 4:
		var told := AudioStreamPlayer.new()
		add_child(told)
		_told.append(told)
	add_child(_air)
	add_child(_rope)
	_rope.bus = Sounds.MOVEMENT
	_rope.stream = Sounds.loop(&"rope")
	if atmosphere and atmosphere.mood and atmosphere.mood.ambience:
		_air.stream = Sounds.loop(StringName("ambience/" + atmosphere.mood.ambience))
		_air.volume_db = atmosphere.mood.ambience_volume
		_air.bus = Sounds.AMBIENCE
		if _air.stream:
			_air.play()
	_hear_rain(0.0, true)
	_follow_volume()


func _exit_tree() -> void:
	if here == self:
		here = null


func _process(delta: float) -> void:
	_follow_volume()
	_hear_space(delta)
	_hear_rope(delta)
	_hear_heart(delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0 / LOOKS_PER_SECOND
		_hear_walls()


# --- For others to call. Nothing happens where there is no map ---

## A sound at a place in the world.
static func at(sound: AudioStream, place: Vector3, volume: float, size: float = 6.0, pitch: float = 1.0) -> void:
	if not is_instance_valid(here) or sound == null:
		return
	var voice := here._free_voice(place)
	if voice == null:
		return
	voice.stream = sound
	voice.volume_db = volume
	voice.unit_size = size
	voice.pitch_scale = pitch
	voice.global_position = place
	voice.play()


## A sound for you alone.
static func tell(title: StringName, volume: float, pitch: float = 1.0, channel: StringName = Sounds.FEEDBACK) -> void:
	if not is_instance_valid(here):
		return
	var sound := Sounds.of(title)
	for told: AudioStreamPlayer in here._told:
		if sound and not told.playing:
			told.stream = sound
			told.volume_db = volume
			told.pitch_scale = pitch
			told.bus = channel
			told.play()
			return


## A bullet landed on something or went past your head.
static func bullet(muzzle: Vector3, shot: ShotResult, kind: Surfaces.Kind) -> void:
	if not is_instance_valid(here):
		return
	var camera := here.get_viewport().get_camera_3d()
	if camera == null:
		return
	if shot.hit_something and shot.damage <= 0.0 and not shot.blocked and shot.victim == null:
		at(Sounds.on("hit", kind), shot.to, -7.0, 5.0)
	var ear := camera.global_position
	if muzzle.distance_to(ear) < 4.0 or shot.victim == here.player:
		return
	var near := Geometry3D.get_closest_point_to_segment(ear, muzzle, shot.to)
	var miss := near.distance_to(ear)
	if miss < WHIZ and near.distance_to(shot.to) > 0.3 and near.distance_to(muzzle) > 1.0:
		at(Sounds.of(&"whiz"), near, lerpf(1.0, -9.0, miss / WHIZ), 3.0)


## An empty case reaches the floor.
static func case_drops(place: Vector3) -> void:
	if not is_instance_valid(here):
		return
	here.get_tree().create_timer(randf_range(0.38, 0.5)).timeout.connect(func() -> void:
		at(Sounds.of(&"casing"), place + Vector3.DOWN * 1.2, -20.0, 3.0))


# --- The space around you ---

func _hear_space(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var wanted := OUTSIDE
	var in_room := false
	if atmosphere and atmosphere.light:
		for room: AABB in atmosphere.light.rooms:
			if room.has_point(camera.global_position):
				in_room = true
				wanted = HALL if room.get_volume() > HALL_FROM else ROOM
		if atmosphere.mood.rain > 0.0:
			var shelter := 1.0 if in_room else 0.5 if atmosphere.light.is_covered(camera.global_position) else 0.0
			_hear_rain(lerpf(_sheltered, shelter, 1.0 - exp(-6.0 * delta)))
	var before := _space
	_space = _space.lerp(wanted, 1.0 - exp(-5.0 * delta))
	if before.is_equal_approx(_space):
		return
	var bus := AudioServer.get_bus_index(Sounds.EFFECTS)
	if bus >= 0 and AudioServer.get_bus_effect_count(bus) > 0:
		var echo := AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb
		echo.wet = _space.x
		echo.room_size = _space.y
		echo.damping = _space.z


## Duller and quieter under a roof. The filter is off on maps without rain.
func _hear_rain(share: float, starting: bool = false) -> void:
	if not starting and is_equal_approx(share, _sheltered):
		return
	_sheltered = share
	var rainy := atmosphere != null and atmosphere.mood != null and atmosphere.mood.rain > 0.0
	var bus := AudioServer.get_bus_index(Sounds.AMBIENCE)
	if bus >= 0 and AudioServer.get_bus_effect_count(bus) > 1:
		AudioServer.set_bus_effect_enabled(bus, 1, rainy)
		# Evenly for the ear.
		(AudioServer.get_bus_effect(bus, 1) as AudioEffectFilter).cutoff_hz = OPEN_HZ * pow(DRY_HZ / OPEN_HZ, share)
	if rainy:
		_air.volume_db = atmosphere.mood.ambience_volume + DRY_QUIETER * share


## Others behind a wall are duller and quieter, and guns far away sound like it.
func _hear_walls() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var ear := camera.global_position
	for other: Player in get_tree().get_nodes_in_group(&"players"):
		var view := other.get_node_or_null(^"PlayerView") as PlayerView
		if view == null or not view.is_remote:
			continue
		var id := other.get_instance_id()
		var goal := 1.0 if is_behind(ear, other.global_position) else 0.0
		var share := move_toward(_behind.get(id, goal), goal, 0.34)
		_behind[id] = share
		var far := ear.distance_to(other.global_position) > FAR_FROM
		_muffle(view, share)
		_change_guns(view, far)


## Neither the head nor the hips can be seen from here.
func is_behind(ear: Vector3, feet: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	for height: float in [1.6, 0.9]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(ear, feet + Vector3.UP * height, Projectiles.WORLD_MASK)).is_empty():
			return false
	return true


static func _muffle(view: Node, share: float) -> void:
	for sound: Node in _placed(view):
		var placed := sound as AudioStreamPlayer3D
		placed.attenuation_filter_cutoff_hz = lerpf(CLEAR_HZ, MUFFLED_HZ, share)
		placed.attenuation_filter_db = lerpf(CLEAR_CUT, MUFFLED_CUT, share)
		placed.unit_size = lerpf(REMOTE_SIZE, MUFFLED_SIZE, share)


## Found once and kept with the player.
static func _placed(view: Node) -> Array:
	if not view.has_meta(&"placed_sounds"):
		view.set_meta(&"placed_sounds", view.find_children("*", "AudioStreamPlayer3D", true, false))
	return (view.get_meta(&"placed_sounds") as Array).filter(func(one: Variant) -> bool: return is_instance_valid(one))


static func _change_guns(view: Node, far: bool) -> void:
	for gun: Array in [[^"Camera3D/WeaponView/Shot", &"rifle"], [^"Camera3D/WeaponView/Sniper/Shot", &"sniper"],
			[^"Camera3D/DemolitionView/Shotgun", &"shotgun"], [^"Camera3D/DemolitionView/Flint", &"flint"], [^"Camera3D/WeaponView/NewGuns/DeagleShot", &"deagle"],
			[^"Camera3D/WeaponView/NewGuns/GoldenShot", &"golden"], [^"Camera3D/WeaponView/NewGuns/RailgunShot", &"railgun"],
			[^"Camera3D/WeaponView/NewGuns/UziShot", &"uzi"]]:
		var sound := view.get_node_or_null(gun[0]) as AudioStreamPlayer3D
		var wanted := Sounds.of(StringName(gun[1] + "_far") if far else gun[1])
		# A new file would cut off the one that plays.
		if sound and wanted and sound.stream != wanted and not sound.playing:
			sound.stream = wanted


# --- You ---

func _hear_rope(delta: float) -> void:
	if player == null or player.abilities == null or player.abilities.data == null or _rope.stream == null:
		return
	var data := player.abilities.data
	var held := data.harpoon in [AbilityData.Harpoon.STUCK, AbilityData.Harpoon.PULLING] and player.can_process()
	var speed := player.motor.data.velocity.length()
	var wanted := clampf(inverse_lerp(4.0, 26.0, speed), 0.12, 1.0) if held else 0.0
	_rope_share = lerpf(_rope_share, wanted, 1.0 - exp(-10.0 * delta))
	var on := _rope_share > 0.02
	if on != _rope.playing:
		_rope.playing = on
	_rope.volume_db = linear_to_db(maxf(_rope_share, 0.001)) - 17.0
	_rope.pitch_scale = 0.8 + 0.5 * _rope_share


## A quiet pulse while the next hit could be the last.
func _hear_heart(delta: float) -> void:
	_heart -= delta
	if player == null or not player.health.is_alive() or player.health.current > 1.0 or not player.can_process():
		return
	if _heart <= 0.0:
		_heart = HEART_TIME
		tell(&"heart", -11.0)


func _follow_volume() -> void:
	for line: Array in [[&"Master", GameSettings.VOLUME], [Sounds.EFFECTS, GameSettings.EFFECTS_VOLUME], [Sounds.AMBIENCE, GameSettings.AMBIENCE_VOLUME]]:
		var bus := AudioServer.get_bus_index(line[0])
		if bus >= 0:
			var share := GameSettings.value(line[1]) / 100.0
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(share * share, 0.0001)))
			AudioServer.set_bus_mute(bus, share <= 0.0)


## The furthest one gives way if all are busy, unless this is further still.
func _free_voice(place: Vector3) -> AudioStreamPlayer3D:
	var camera := get_viewport().get_camera_3d()
	var ear := camera.global_position if camera else Vector3.ZERO
	var worst: AudioStreamPlayer3D = null
	var furthest := place.distance_squared_to(ear)
	for voice: AudioStreamPlayer3D in _voices:
		if not voice.playing:
			return voice
		var away := voice.global_position.distance_squared_to(ear)
		if away > furthest:
			furthest = away
			worst = voice
	return worst
