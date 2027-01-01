class_name WeaponView
extends Node3D
## Shows the held weapon, its moving parts and its sounds.
## Only reacts to signals and never changes the simulation.

const REST: Vector3 = Vector3(0.24, -0.22, -0.45)
## Where the weapon goes during a reload, and how it turns, in degrees.
const RELOAD_PLACE: Vector3 = Vector3(-0.05, 0.035, 0.02)
const RELOAD_TURN: Vector3 = Vector3(12.0, 8.0, -20.0)
## The middle of the rifle's sight in its own space, see SIGHT_Z in art/rifle.py,
## and how far from the eye it is held.
const SIGHT: Vector3 = Vector3(0.0, 0.144, -0.052)
const EYE_RELIEF: float = 0.21
## The shotgun's rear notch, see SIGHT_Z in
## art/shotgun.py, and how far from the eye it is.
const SHOTGUN_SIGHT: Vector3 = Vector3(0.0, 0.1095, 0.013)
const SHOTGUN_RELIEF: float = 0.16
## Where empty cases leave the rifle.
const PORT: Vector3 = Vector3(0.024, 0.069, -0.087)
## The last ones of the rifle click higher and higher.
const LAST_BULLETS: int = 4
## Bow string, in the bow's own space.
const LIMB_TIP: Vector3 = Vector3(0, 0.48, 0.1)
const STRING_REST: Vector3 = Vector3(0, 0, 0.1)
const STRING_DRAWN: Vector3 = Vector3(0, 0, 0.45)

## How the body carries the weapon.
var motion: WeaponMotion = WeaponMotion.new()
var reload: ReloadMotion = ReloadMotion.new()
var climb: ClimbMotion = ClimbMotion.new()
var smoke: SmokeMotion = SmokeMotion.new()
var core: CoreMotion = CoreMotion.new()
var effects: GunEffects = GunEffects.new()
## Nothing of the weapon is to be seen: the core or the dagger is in hand.
var weapon_hidden: bool:
	get: return core.weapon_hidden or dagger.out
var _clicks: int = 0
var _kick: float = 0.0
var _lowered: float = 0.0
## 1 while the sword is being put away, so the next weapon rises from below.
var _hidden: float = 0.0
var _draw_shown: float = 0.0

@onready var _player: Player = owner
@onready var _view: PlayerView = _player.get_node(^"PlayerView")
@onready var _gun: Node3D = $Gun
@onready var _sword: SwordView = $Sword
@onready var sniper: SniperView = $Sniper
@onready var pen: PenView = $Pen
@onready var new_guns: NewGunsView = $NewGuns
@onready var grimoire: MagicView = $Grimoire
@onready var thrown: ThrownView = $Thrown
@onready var dagger: DaggerView = $Dagger
@onready var _magazine: Node3D = $Gun/Model/Magazine
@onready var _bolt: Node3D = $Gun/Model/Bolt
@onready var _trigger: Node3D = $Gun/Model/Trigger
@onready var _bow: Node3D = $Bow
@onready var _launcher: Node3D = $Launcher
@onready var _muzzle: Marker3D = $Gun/Muzzle


func _ready() -> void:
	add_child(effects)
	# The player sets up its components after its children are ready.
	await _player.ready
	var weapons := _player.weapons
	weapons.fired.connect(_on_fired)
	_player.abilities.blinked.connect(func() -> void: motion.blink = 1.0)
	weapons.kit_swapped.connect(func(_kit: int) -> void: $Swap.play())
	weapons.swung.connect($Swing.play)
	weapons.stabbed.connect($Stab.play)
	weapons.dash_cut.connect($Swing.play)
	weapons.melee_hit.connect(_on_melee_hit)
	weapons.bullet_blocked.connect(_on_bullet_blocked)
	weapons.block_broken.connect($BlockBreak.play)
	weapons.bow_drawn.connect($BowDraw.play)
	weapons.projectile_launched.connect(_on_projectile_launched)
	weapons.projectile_hit.connect(_on_projectile_hit)
	weapons.bullet_returned.connect(_on_bullet_returned)
	weapons.bolt_cast.connect(_on_bolt_cast)
	weapons.hit_confirmed.connect(play_hit)
	_player.health.damaged.connect(_on_damaged)


func _process(delta: float) -> void:
	if _player.weapons.data == null:
		return
	var data := _player.weapons.data
	core.update(_player, delta)
	dagger.follow(delta)
	var book_shuts := grimoire.is_leaving(data) and not _sword.visible and not weapon_hidden
	var in_hand := not _sword.visible and not weapon_hidden and not book_shuts
	_gun.visible = in_hand and _player.weapons.holds_rifle()
	_bow.visible = in_hand and data.kit == WeaponHolder.Kit.BOW
	_launcher.visible = in_hand and data.kit == WeaponHolder.Kit.LAUNCHER
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-18.0 * delta))
	_move_parts(data)
	sniper.pose(delta)
	_lowered = lerpf(_lowered, 1.0 if data.swap_ticks > 0 else 0.0, 1.0 - exp(-14.0 * delta))
	var leaving := _sword.visible and data.kit != WeaponHolder.Kit.SWORD or book_shuts
	_hidden = 1.0 if leaving else lerpf(_hidden, 0.0, 1.0 - exp(-16.0 * delta))
	position = REST + Vector3(0.0, -0.14 * _lowered - (0.0 if leaving else 0.4 * _hidden), 0.07 * _kick)
	rotation = Vector3(deg_to_rad(3.0 * _kick - 28.0 * _lowered), 0.0, 0.0)
	var is_new := new_guns.shown
	position += (NewGunsView.RELOAD_PLACE[data.kit] if is_new else RELOAD_PLACE) * reload.tilt + Vector3(0.0, 0.010, 0.004) * reload.jolt
	rotation += ((NewGunsView.RELOAD_TURN[data.kit] if is_new else RELOAD_TURN) * reload.tilt + Vector3(1.6, 0.0, 1.0) * reload.jolt) * (PI / 180.0)
	climb.update(_player, delta)
	smoke.update(_player, delta)
	motion.climb = climb.away
	motion.update(_player, _view.tuning, delta)
	pen.pose(in_hand and data.kit == WeaponHolder.Kit.PEN, delta)
	grimoire.pose(in_hand and data.kit == WeaponHolder.Kit.GRIMOIRE or book_shuts, book_shuts, delta)
	thrown.pose(in_hand, data.kit, delta)
	core.sway(_player, motion, delta)
	# A cut keeps its exact path, and the pen stays at the mouth.
	var share := (1.0 - _sword.left_arm_busy) * (1.0 - 0.8 * pen.raised)
	position += motion.offset * share
	rotation += motion.turn * share
	position += CoreMotion.DOWN * core.away
	rotation.x += CoreMotion.DOWN_TURN * core.away
	if _view.aim > 0.0 and not dagger.out:
		_look_through_sight(_view.aim)
	if not dagger.out:  # It has its own way down and up.
		position += CoreMotion.DOWN * dagger.away
		rotation.x += CoreMotion.DOWN_TURN * dagger.away
	new_guns.pose(delta)
	if _bow.visible:
		_pose_bow(data, delta)


## In the hands right now, even if the scope hides it.
func holds_shotgun() -> bool:
	return _player.weapons.holds_shotgun() and not _sword.visible and not weapon_hidden


func has_scope() -> bool:
	return sniper.shown


## Brings the sight in front of the eye. Fully up, the rifle points exactly where
## bullets go: it still bobs and kicks back, but does not turn.
func _look_through_sight(share: float) -> void:
	var at := Vector3(0.0, 0.0, -EYE_RELIEF) - SIGHT
	if sniper.shown:
		at = SniperView.AT_EYE
	elif holds_shotgun():
		at = Vector3(0.0, 0.0, -SHOTGUN_RELIEF) - SHOTGUN_SIGHT
	elif new_guns.shown:
		at = NewGunsView.AT_EYE.get(_player.weapons.data.kit, at)
	at += motion.offset * Vector3(0.12, 0.12, 0.3) + Vector3(0.0, 0.0015, 0.022) * _kick
	# A little sideways and tilted on the way up, like a shoulder coming in.
	var between := sin(share * PI)
	position = position.lerp(at, share) + Vector3(0.0, -0.012, 0.0) * between
	rotation = rotation * (1.0 - share) + Vector3(0.0, 0.0, deg_to_rad(4.0)) * between


## Magazine, bolt and trigger. The shotgun's parts are in demolition_view.gd.
func _move_parts(data: WeaponData) -> void:
	var share := -1.0
	var is_sniper := data.kit == WeaponHolder.Kit.SNIPER
	if data.reload_ticks > 0 and _player.weapons.holds_gun():
		var total := maxf(1.0, Ticks.from_seconds(_player.weapons.gun().tuning.reload_time))
		share = clampf(1.0 - (data.reload_ticks - Engine.get_physics_interpolation_fraction()) / total, 0.0, 1.0)
	var is_new := NewGunsView.has(data.kit)
	new_guns.follow(data, not _sword.visible and not weapon_hidden, share if is_new else -1.0)
	if is_new:
		_clicks = 0
		return
	var way := ReloadMotion.Way.MAGAZINE
	if is_sniper:
		way = ReloadMotion.Way.BOLT_ACTION
	elif _player.weapons.holds_shotgun():
		way = ReloadMotion.Way.SHELLS
	reload.update(share, way)
	if reload.clicks > _clicks:
		_play_click(reload.clicks)
	_clicks = reload.clicks
	_magazine.position = reload.magazine
	# The bolt also jumps back with every shot.
	_bolt.position.z = maxf(reload.bolt, ReloadMotion.BOLT_TRAVEL * clampf(_kick * 1.6 - 0.6, 0.0, 1.0))
	_trigger.position.z = 0.004 * _kick


## The bolt sounds heavier than the magazine, and shells click higher.
func _play_click(number: int) -> void:
	if _player.weapons.data.kit == WeaponHolder.Kit.SNIPER:
		$ReloadStart.pitch_scale = 0.8 if number == 1 else 0.9  # A bigger magazine.
		$ReloadStart.play()
		return
	if _player.weapons.holds_shotgun():
		$ReloadStart.pitch_scale = randf_range(1.35, 1.45)
		$ReloadStart.play()
	elif number == ReloadMotion.MAGAZINE_CLICKS.size():
		$ReloadEnd.play()
	else:
		$ReloadStart.pitch_scale = 0.95 if number == 1 else 1.1
		$ReloadStart.play()


## The string follows the draw, and the arrow sits on it.
func _pose_bow(data: WeaponData, delta: float) -> void:
	var share := _player.weapons.bow.draw_share(data)
	_draw_shown = lerpf(_draw_shown, share, 1.0 - exp(-30.0 * delta))
	var hand := STRING_REST.lerp(STRING_DRAWN, _draw_shown)
	$Bow/Arrow.visible = data.nock_ticks == 0
	$Bow/Arrow.position = hand
	for side: int in [1, -1]:
		var tip := LIMB_TIP * Vector3(1, side, 1)
		var string: MeshInstance3D = $Bow/UpperString if side == 1 else $Bow/LowerString
		var along := tip - hand
		string.transform = Transform3D(
				Basis.looking_at(along, Vector3.RIGHT).scaled_local(Vector3(1, 1, along.length())),
				(tip + hand) * 0.5)


func _on_projectile_launched(kind: ProjectileData.Kind) -> void:
	if kind in [ProjectileData.Kind.SHURIKEN, ProjectileData.Kind.BOLA]:
		return  # ThrownView shows and plays those.
	_kick = 1.0
	($LauncherShot if kind == ProjectileData.Kind.GRENADE else $BowShoot).play()


func _on_projectile_hit(hit: ProjectileHit) -> void:
	if hit.damage > 0.0:
		if hit.kind != ProjectileData.Kind.GRENADE:
			BloodEffects.spray(self, hit.position, hit.direction, hit.damage, hit.killed)
		($Kill if hit.killed else $Hit).play()


func _on_fired(shot: ShotResult) -> void:
	if _player.weapons.data.kit == WeaponHolder.Kit.SNIPER:
		sniper.fire(shot)
		if shot.damage > 0.0:
			play_hit(shot.killed, shot.headshot)
		return
	if NewGunsView.has(_player.weapons.data.kit):
		new_guns.fire(shot)
		if shot.damage > 0.0:
			play_hit(shot.killed, shot.headshot)
		return
	_kick = 1.6
	$Shot.pitch_scale = randf_range(0.96, 1.04)
	$Shot.play()
	if shot.damage > 0.0:
		play_hit(shot.killed, shot.headshot)
	BulletEffects.show(self, _muzzle.global_position, shot)
	effects.flash(_muzzle, lerpf(1.0, 0.33, _view.aim))  # Not in front of the target.
	effects.eject(_gun.global_transform.translated_local(PORT), _player.motor.data.velocity)
	if not _view.is_remote:
		WorldSounds.case_drops(_gun.global_position)
		var left := _player.weapons.data.ammo
		if left < LAST_BULLETS and _player.weapons.holds_rifle():
			WorldSounds.tell(&"low_ammo", -10.0, 1.0 + 0.12 * (LAST_BULLETS - 1 - left), Sounds.WEAPONS)


## Hits, hits to the head and kills sound clearly different.
func play_hit(killed: bool, headshot: bool) -> void:
	$Hit.stream = Sounds.of(&"mark_head" if headshot else &"mark_hit")
	if not killed or headshot:
		$Hit.play()
	if killed:
		$Kill.play()


## A whole tick or more is a heavy hit.
func _on_damaged(amount: float) -> void:
	$Hurt.stream = Sounds.of(&"hurt_heavy" if amount >= 1.0 else &"hurt_light")
	$Hurt.play()


## Why nothing happened: no bullets, and the new ones are not in yet.
func _unhandled_input(event: InputEvent) -> void:
	if _view.is_remote or _player.weapons.data == null or not event.is_action_pressed(&"fire") \
			or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if _player.weapons.holds_gun() and _player.weapons.data.ammo == 0 and _player.health.is_alive():
		WorldSounds.tell(&"empty_click", -12.0, randf_range(0.97, 1.03), Sounds.WEAPONS)


## Only the hit. The rest is in MagicView.
func _on_bolt_cast(shot: ShotResult) -> void:
	if shot.damage > 0.0:
		play_hit(shot.killed, shot.headshot)


func _on_bullet_returned(shot: ShotResult) -> void:
	if shot.damage > 0.0:
		($Kill if shot.killed else $Hit).play()
	BulletEffects.show(self, shot.from, shot)


func _on_melee_hit(hit: MeleeHit) -> void:
	if hit.damage > 0.0:
		var way := hit.position - _player.motor.eye_position() + Vector3.UP * 0.5
		# A stab goes straight in, a slash or a dash also throws it aside.
		var aside := Vector3.ZERO if hit.stab else way.cross(Vector3.UP).normalized() * randf_range(-0.7, 0.7)
		BloodEffects.spray(self, hit.position - way.normalized() * 0.3 + Vector3.UP * 0.25, way.normalized() + aside, hit.damage, hit.killed)
	($StabHit if hit.stab else $SwordHit).play()
	if hit.killed:
		$Kill.play()


func _on_bullet_blocked() -> void:
	_kick = 1.0
	$Block.pitch_scale = randf_range(0.94, 1.06)
	$Block.play()
