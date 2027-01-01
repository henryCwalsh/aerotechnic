class_name NewGunsView
extends Node3D
## The heavy pistol, the golden gun, the railgun and the pair of machine pistols
## in the hands: recoil, moving parts, cases, flashes and sounds. What the hands do
## during a reload is in NewGunReload. WeaponView calls it every frame. Only reads
## the simulation and never changes it.

const DEAGLE: int = WeaponHolder.Kit.DEAGLE
const GOLDEN: int = WeaponHolder.Kit.GOLDEN
const RAILGUN: int = WeaponHolder.Kit.RAILGUN
const UZIS: int = WeaponHolder.Kit.UZIS
const KITS: Array[int] = [DEAGLE, GOLDEN, RAILGUN, UZIS]

## Where each gun is held while you look down its sight, in camera space. The
## places of the sights are in art/deagle.py, golden_gun.py and railgun.py.
const AT_EYE: Dictionary[int, Vector3] = {
	DEAGLE: Vector3(0.0, 0.0, -0.36) - Vector3(0.0, 0.0735, 0.046),
	GOLDEN: Vector3(0.0, 0.0, -0.38) - Vector3(0.0, 0.052, -0.003),
	RAILGUN: Vector3(0.0, 0.0, -0.21) - Vector3(0.0, 0.160, -0.052)}
## Where a gun goes during a reload, and how it turns, in degrees.
const RELOAD_PLACE: Dictionary[int, Vector3] = {
	DEAGLE: Vector3(-0.085, 0.085, 0.0), GOLDEN: Vector3(-0.105, 0.070, 0.0), RAILGUN: Vector3(-0.05, 0.055, 0.02), UZIS: Vector3.ZERO}
const RELOAD_TURN: Dictionary[int, Vector3] = {
	DEAGLE: Vector3(16.0, 16.0, -24.0), GOLDEN: Vector3(-2.0, 20.0, -14.0), RAILGUN: Vector3(12.0, 8.0, -20.0), UZIS: Vector3.ZERO}

const LEFT_SUPPORT: ArmPose = preload("res://models/arm_poses/pistol_left.tres")
const LEFT_UZI: ArmPose = preload("res://models/arm_poses/uzi_left.tres")
const LEFT_FORE_END: ArmPose = preload("res://models/arm_poses/sniper_left.tres")
const RIGHT: ArmPose = preload("res://models/arm_poses/rifle_right.tres")

const DEAGLE_PORT: Vector3 = Vector3(0.012, 0.056, -0.031)
const DEAGLE_SLIDE: float = 0.042
const DEAGLE_HAMMER: float = deg_to_rad(-42.0)
const GOLDEN_HAMMER: float = deg_to_rad(-46.0)
const UZI_PORT: Vector3 = Vector3(0.0, 0.080, -0.022)
const UZI_BOLT: float = 0.044
const UZI_MAGAZINE: Vector3 = Vector3(0.0, -0.150, 0.073)
const TRIGGER: float = 0.004
## From the right machine pistol to the left one. Closer on the body of others.
const PAIR_APART: float = 0.48
const PAIR_APART_REMOTE: float = 0.44
## How fast the light in the coils goes out after a shot, and after giving up.
const COOLS: float = 1.6
## The hum of others is easier to hear, so that there is time to react.
const HUM_REMOTE: float = 5.0
const COILS_LIGHT: float = 1.5

## In the hands right now.
var shown: bool = false
var kit: int = DEAGLE
var parts: NewGunReload = NewGunReload.new()
## 0 to 1: the left hand does something else, so its gun is put away. Set by ArmView.
var left_away: float = 0.0
## 0 to 1, how brightly the coils glow.
var charge: float = 0.0

var _clicks: int = 0
var _sharing: float = -1.0
## Kicks up at once and settles. The second is the left machine pistol's.
var _recoil: PackedFloat32Array = [0.0, 0.0]
var _since: PackedFloat32Array = [10.0, 10.0]
## Shots since the last reload, for the slide of others: only your own ammo is known.
var _fired: int = 0
var _empty: bool = false
var _dropped: bool = false
var _time: float = 0.0
var _away: float = 0.0
var _cases: FallingParts
var _small_cases: FallingParts
var _golden_cases: FallingParts
var _magazines: FallingParts
var _small_magazines: FallingParts
var _beam: RailBeam = RailBeam.new()
var _coils_light: OmniLight3D = OmniLight3D.new()
## The sound that goes with each click of a reload.
var _clicking: Dictionary[int, Array] = {}

@onready var _player: Player = get_parent().owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _weapon: WeaponView = get_parent()
@onready var _guns: Dictionary[int, Node3D] = {DEAGLE: $Deagle, GOLDEN: $Golden, RAILGUN: $Railgun, UZIS: $Uzi}
@onready var _uzi_left: Node3D = $UziLeft
@onready var _bullet: Node3D = $Golden/Model/Bullet
@onready var _glowing: Array[GeometryInstance3D] = [$Railgun/Model/Coils, $Railgun/Model/Glow]


func _ready() -> void:
	for gun: Node3D in [$Deagle, $Uzi, $UziLeft]:
		(gun.get_node(^"Model/Case") as Node3D).visible = false
	_cases = _pool($Deagle/Model/Case, 4, 0.9)
	_small_cases = _pool($Uzi/Model/Case, 14, 0.7)
	_magazines = _pool($Deagle/Model/Magazine, 2, 0.8)
	_small_magazines = _pool($Uzi/Model/Magazine, 4, 0.8)
	_golden_cases = _pool(_empty_golden_case(), 2, 0.9)
	add_child(_beam)
	_coils_light.light_color = Color(0.25, 0.55, 1.0)
	_coils_light.omni_range = 3.0
	_coils_light.light_volumetric_fog_energy = 0.0
	_coils_light.visible = false
	_coils_light.position = Vector3(0.0, 0.13, -0.50)
	$Railgun.add_child(_coils_light)
	if _view.is_remote:
		$Hum.volume_db += HUM_REMOTE
	_clicking = {
		DEAGLE: [$PistolOut, $PistolIn, $PistolSlide], GOLDEN: [$GoldenOpen, $GoldenLoad, $GoldenClose],
		RAILGUN: [$CellOut, $CellIn, $CellLever], UZIS: [$UziOut, $UziIn, $UziIn, $UziBolt, $UziBolt]}


func _pool(like: Node3D, count: int, seconds: float) -> FallingParts:
	var pool := FallingParts.new(like, count, seconds)
	add_child(pool)
	return pool


## The bullet without its tip. The model only has a whole one.
func _empty_golden_case() -> Node3D:
	var whole := $Golden/Model/Bullet as MeshInstance3D
	var tube := CylinderMesh.new()
	tube.top_radius = 0.0049
	tube.bottom_radius = 0.0049
	tube.height = 0.024
	tube.radial_segments = 20
	tube.rings = 1
	tube.material = whole.get_active_material(0)
	var case := MeshInstance3D.new()
	case.mesh = tube
	case.layers = whole.layers
	case.cast_shadow = whole.cast_shadow
	return case


static func has(of_kit: int) -> bool:
	return of_kit in KITS


## The gun's model, or the right one of the pair.
func model() -> Node3D:
	return _guns[kit].get_node(^"Model")


func left_model() -> Node3D:
	return _uzi_left.get_node(^"Model")


## The name of the grip for ArmView.
func grip() -> StringName:
	return &"uzi" if kit == UZIS else &"railgun" if kit == RAILGUN else &"pistol"


static func left_pose(of_kit: int) -> ArmPose:
	return LEFT_UZI if of_kit == UZIS else LEFT_FORE_END if of_kit == RAILGUN else LEFT_SUPPORT


## The glove's shape that comes closest to how the left hand is bent.
static func left_shape(of_kit: int) -> StringName:
	return &"sniper" if of_kit == RAILGUN else &""


func trigger() -> Node3D:
	return model().get_node(^"Trigger")


## Every model that is in the hands now. Two for the pair.
func held() -> Array[Node3D]:
	var all: Array[Node3D] = []
	if shown:
		all.append(model())
		if kit == UZIS and _uzi_left.visible:
			all.append(left_model())
	return all


func muzzle() -> Node3D:
	return _guns[kit].get_node(^"Muzzle")


## Called by WeaponView before it places itself. share is how far the reload is.
func follow(data: WeaponData, in_hand: bool, share: float) -> void:
	kit = data.kit if has(data.kit) else kit
	shown = in_hand and has(data.kit)
	if share >= 0.0 and _sharing < 0.0:
		_empty = _rounds() == 0
		_dropped = false
	elif share < 0.0 and _sharing >= 0.0:
		_fired = 0
	_sharing = share
	parts.update(_weapon.reload, data.kit, share, _empty)
	if parts.clicks > _clicks and shown:
		var sound: Node = _clicking[kit][parts.clicks - 1]
		sound.set(&"pitch_scale", randf_range(0.96, 1.04))
		sound.call(&"play")
	_clicks = parts.clicks


func _rounds() -> int:
	return _player.weapons.gun_of(kit).tuning.magazine_size - _fired if _view.is_remote else _player.weapons.data.ammo


func fire(shot: ShotResult) -> void:
	kit = _player.weapons.data.kit
	var hand := 1 if kit == UZIS and shot.left else 0
	_recoil[hand] = 1.0
	_since[hand] = 0.0
	_fired += 1
	var gun := _uzi_left if hand == 1 else _guns[kit]
	var at := gun.get_node(^"Muzzle") as Node3D
	BulletEffects.show(self, at.global_position, shot)
	var out_of_sight := lerpf(1.0, 0.33, _view.aim)  # Not in front of the target.
	match kit:
		DEAGLE:
			_play($DeagleShot, 0.97, 1.03)
			_weapon.effects.flash(at, 1.55 * out_of_sight)
			_throw(_cases, gun, DEAGLE_PORT, Vector3(randf_range(1.5, 2.0), randf_range(1.6, 2.1), randf_range(0.3, 0.8)))
			if not _view.is_remote:
				WorldSounds.case_drops(gun.global_position)
		GOLDEN:
			_play($GoldenShot, 0.985, 1.015)
			_weapon.effects.flash(at, 1.3 * out_of_sight)
		RAILGUN:
			_play($RailgunShot, 0.97, 1.03)
			$Hum.stop()
			charge = 1.0
			if GameSettings.is_on(GameSettings.BULLET_TRAILS):
				_beam.shoot(at.global_position.move_toward(shot.to, 0.15), shot.to)
		UZIS:
			# The left one is a little higher, so you can hear that there are two.
			_play($UziShot, 1.03 if hand == 1 else 0.96, 1.07 if hand == 1 else 1.0)
			_weapon.effects.flash(at, 0.72)
			var side := -1.0 if hand == 1 else 1.0
			_throw(_small_cases, gun, UZI_PORT, Vector3(randf_range(0.9, 1.5) * side, randf_range(1.7, 2.2), randf_range(0.0, 0.5)))
			if not _view.is_remote and _fired % 3 == 0:
				WorldSounds.case_drops(gun.global_position)


func _play(sound: Node, low: float, high: float) -> void:
	sound.set(&"pitch_scale", randf_range(low, high))
	sound.call(&"play")


func _throw(pool: FallingParts, gun: Node3D, port: Vector3, speed: Vector3) -> void:
	var place := (gun.get_node(^"Model") as Node3D).global_transform
	pool.throw(place.translated_local(port), _player.motor.data.velocity + place.basis * speed,
			Vector3(randf_range(-9, 9), randf_range(12, 24), randf_range(-9, 9)))


## Called by WeaponView every frame, once it is in its place.
func pose(delta: float) -> void:
	_time += delta
	visible = shown
	for one: int in _guns:
		_guns[one].visible = shown and one == kit
	for hand: int in 2:
		_since[hand] += delta
		_recoil[hand] = lerpf(_recoil[hand], 0.0, 1.0 - exp(-(20.0 if kit == UZIS else 8.0) * delta))
	_follow_charge(delta)
	_uzi_left.visible = false
	if not shown:
		return
	if _since[0] < RailBeam.HELD:
		_beam.hold(_guns[RAILGUN].get_node(^"Muzzle").global_position)
	match kit:
		DEAGLE: _pose_deagle()
		GOLDEN: _pose_golden()
		RAILGUN: _pose_railgun()
		UZIS: _pose_pair(delta)
	trigger().position.z = TRIGGER * clampf(1.0 - _since[0] * 7.0, 0.0, 1.0)


## Rises quickly to the top of its kick instead of jumping there.
func _kick(hand: int) -> float:
	return _recoil[hand] * smoothstep(0.0, 0.028, _since[hand] + 0.012)


func _pose_deagle() -> void:
	var gun := _guns[DEAGLE]
	var kick := _kick(0)
	# Turns around the wrist, which is behind the grip and below it.
	_turn_back(gun, kick, lerpf(21.0, 6.5, _view.aim), lerpf(0.050, 0.030, _view.aim), 2.5 * (1.0 - _view.aim))
	var since := _since[0]
	var back := smoothstep(0.0, 0.025, since) * (1.0 - smoothstep(0.065, 0.11, since))
	if _rounds() == 0 and not _weapon.reload.active:
		back = smoothstep(0.0, 0.025, since)
	back = maxf(back, parts.held_back)
	gun.get_node(^"Model/Slide").position.z = DEAGLE_SLIDE * back
	var fallen := 1.0 - smoothstep(0.012, 0.03, since)
	gun.get_node(^"Model/Hammer").rotation.x = DEAGLE_HAMMER * fallen + deg_to_rad(8.0) * smoothstep(0.3, 0.9, back)
	var magazine := gun.get_node(^"Model/Magazine") as Node3D
	magazine.visible = parts.magazine_shown
	magazine.position = parts.magazine
	if _sharing >= NewGunReload.DROPPED and not _dropped:
		_dropped = true
		_drop_magazine(_magazines, magazine, NewGunReload.PISTOL_WAY * 0.11)


func _pose_golden() -> void:
	var gun := _guns[GOLDEN]
	_turn_back(gun, _kick(0), lerpf(18.0, 6.0, _view.aim), lerpf(0.040, 0.026, _view.aim), 1.5 * (1.0 - _view.aim))
	gun.get_node(^"Model/Barrel").rotation.x = NewGunReload.OPENS * parts.barrel
	# It is cocked while the barrel is open.
	var fallen := 1.0 if _rounds() == 0 else 0.0
	if _sharing >= 0.0:
		fallen = 1.0 - smoothstep(0.08, 0.16, _sharing)
	gun.get_node(^"Model/Hammer").rotation.x = GOLDEN_HAMMER * fallen
	_bullet.transform = parts.bullet
	_bullet.visible = parts.bullet_shown
	if _sharing >= NewGunReload.THROWN_OUT and not _dropped:
		_dropped = true
		var place := (gun.get_node(^"Model") as Node3D).global_transform * parts.bullet
		_golden_cases.throw(place * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO),
				_player.motor.data.velocity + place.basis * Vector3(0.25, 0.9, 1.5), Vector3(11, 0, 3))


func _pose_railgun() -> void:
	var gun := _guns[RAILGUN]
	var kick := _kick(0)
	var loose := 1.0 - _view.aim
	# It trembles more and more, and leans into the shoulder.
	var tremble := Vector3(sin(_time * 97.0), sin(_time * 83.0 + 1.0), 0.0) * 0.0011 * charging() * lerpf(0.35, 1.0, loose)
	gun.position = Vector3(0.0, 0.020 * kick * loose, lerpf(0.055, 0.15, loose) * kick + 0.010 * charging() * loose) + tremble
	gun.rotation = Vector3(deg_to_rad(lerpf(1.2, 9.0, loose) * kick), 0.0, deg_to_rad(-2.0 * kick * loose))
	gun.get_node(^"Model/Cell").position = NewGunReload.CELL + parts.magazine
	gun.get_node(^"Model/Lever").rotation.x = NewGunReload.LEVER_OPENS * parts.lever


## How full the railgun is, as the simulation says.
func charging() -> float:
	var data := _player.weapons.data
	if data.kit != RAILGUN or data.charge_ticks <= 0 or not _player.health.is_alive():
		return 0.0
	var ahead := Engine.get_physics_interpolation_fraction() / maxf(1.0, data.charge_ticks)
	return clampf(_player.weapons.railgun.charge_share(data) * (1.0 + ahead), 0.0, 1.0)


## The coils and the hum follow the charge. Works the same for everybody else's.
func _follow_charge(delta: float) -> void:
	var share := charging() if shown else 0.0
	var before := charge
	charge = maxf(share, move_toward(charge, 0.0, COOLS * delta)) if shown else 0.0
	charge = maxf(charge, 0.45 * parts.wakes if shown and kit == RAILGUN else 0.0)
	if charge != before:
		for part: GeometryInstance3D in _glowing:
			part.set_instance_shader_parameter(&"charge", charge)
		_coils_light.visible = charge > 0.01
		_coils_light.light_energy = COILS_LIGHT * charge * charge
	var hums: bool = $Hum.playing
	if share > 0.0 and not hums:
		# From where it is, if it was already charging when it came into view.
		$Hum.play(share * (_player.weapons.railgun.tuning as RailgunTuning).charge_time)
	elif share <= 0.0 and hums:
		$Hum.stop()
		if before > 0.08 and _since[0] > 0.2 and shown:
			$HumDown.play()


## Swings up around the wrist.
static func _turn_back(gun: Node3D, kick: float, degrees: float, back: float, roll: float) -> void:
	var wrist := Vector3(0.0, -0.05, 0.10)
	var turn := Basis.from_euler(Vector3(deg_to_rad(degrees) * kick, 0.0, deg_to_rad(roll) * kick))
	gun.transform = Transform3D(turn, wrist - turn * wrist + Vector3(0.0, 0.0, back * kick))


## Each moves on its own, side by side, however the view sways.
func _pose_pair(delta: float) -> void:
	_away = lerpf(_away, 1.0 if left_away > 0.02 else 0.0, 1.0 - exp(-(24.0 if left_away > 0.02 else 10.0) * delta))
	var frame := (get_parent() as Node3D).basis
	var apart := PAIR_APART_REMOTE if _view.is_remote else PAIR_APART
	for hand: int in 2:
		var side := 1.0 if hand == 0 else -1.0
		var gun := _guns[UZIS] if hand == 0 else _uzi_left
		var kick := _kick(hand)
		var late := 0.06 if hand == 0 else 0.0
		var low := clampf(parts.lowered * 1.06 - late, 0.0, 1.0)
		var tip := parts.tipped
		var turn := Vector3(deg_to_rad(7.0 * kick + 24.0 * tip - 18.0 * low), deg_to_rad((1.2 * kick + 12.0 * tip + 3.0) * side),
				deg_to_rad((-2.0 * kick - 22.0 * tip) * side))
		var place := Vector3(0.0, 0.006 * kick + 0.055 * tip - 0.34 * low, 0.028 * kick + 0.06 * low)
		place.x = -0.045 * tip * side
		if hand == 1:
			place += frame.inverse() * Vector3(-apart, 0.0, 0.0) + Vector3(0.0, -0.45, 0.15) * _away
			turn.x -= 0.6 * _away
			gun.visible = _away < 0.9
		gun.transform = Transform3D(Basis.from_euler(turn), place)
		var made := gun.get_node(^"Model")
		var since := _since[hand]
		var back := maxf(smoothstep(0.0, 0.022, since) * (1.0 - smoothstep(0.034, 0.075, since)), _bolt_held(hand))
		made.get_node(^"Bolt").position.z = _rest_of(made.get_node(^"Bolt")) + UZI_BOLT * back
		made.get_node(^"Handle").position.z = _rest_of(made.get_node(^"Handle")) + UZI_BOLT * back
		(made.get_node(^"Trigger") as Node3D).position.z = TRIGGER * clampf(1.0 - since * 9.0, 0.0, 1.0)
		var magazine := made.get_node(^"Magazine") as Node3D
		magazine.position = UZI_MAGAZINE + parts.magazine
		magazine.visible = parts.magazine_shown
		if _sharing >= NewGunReload.PAIR_DROPPED and not _dropped:
			_drop_magazine(_small_magazines, magazine, UZI_MAGAZINE + NewGunReload.PISTOL_WAY * 0.09)
	if _sharing >= NewGunReload.PAIR_DROPPED:
		_dropped = true


## Both are open while they are empty. The left one shuts a moment later.
func _bolt_held(hand: int) -> float:
	if _sharing < 0.0:
		return smoothstep(0.0, 0.022, _since[hand]) if _rounds() == 0 else 0.0
	return parts.held_back if hand == 0 else parts.held_back if _sharing < 0.8 else 1.0 - smoothstep(0.845, 0.86, _sharing)


## Where a part is on its model, remembered the first time.
static func _rest_of(part: Node3D) -> float:
	if not part.has_meta(&"rest"):
		part.set_meta(&"rest", part.position.z)
	return part.get_meta(&"rest")


func _drop_magazine(pool: FallingParts, magazine: Node3D, place: Vector3) -> void:
	var parent := magazine.get_parent() as Node3D
	pool.throw(parent.global_transform * Transform3D(Basis.IDENTITY, place),
			_player.motor.data.velocity + parent.global_basis * (NewGunReload.PISTOL_WAY * 1.1), Vector3(randf_range(1, 3), 0, randf_range(-2, 2)))
