class_name WeaponHolder
extends Node
## Holds a player's kit and runs its weapon, one tick at a time.
## The signals are for effects, sound and UI only.

signal fired(shot: ShotResult)
## All pellets of one shotgun blast.
signal volley_fired(shots: Array[ShotResult])
## The next volley_fired is the shotgun's Flint-Knock.
signal flint_fired
signal reload_started
## Every shell of the shotgun that goes in, too.
signal reload_finished
signal kit_swapped(kit: Kit)
signal swung
signal stabbed
## The melee key: the dagger comes out, see Dagger.
signal dagger_drawn
## The sword cuts someone the player dashes through.
signal dash_cut
signal melee_hit(hit: MeleeHit)
signal bullet_blocked
## The same bullet on its way back. It belongs to this player now.
signal bullet_returned(shot: ShotResult)
signal block_broken
signal bow_drawn
signal projectile_launched(kind: ProjectileData.Kind)
signal projectile_hit(hit: ProjectileHit)
signal grenade_bounced(at: Vector3)
## The grimoire's bolt of fire, which hits at once. Who burns after it is in
## HealthComponent.burn_ticks.
signal bolt_cast(shot: ShotResult)
## The railgun starts to charge, and gives up before it was full. How far it is
## is in WeaponData.charge_ticks. When full it fires like any gun.
signal charge_started
signal charge_cancelled
## Your bola is around somebody's legs. Only where that is decided: alone or on
## the host, who tells the thrower.
signal bola_caught
## Harm that was decided elsewhere or later: the host says your shot or
## projectile hurt someone, or someone you set on fire died of it.
signal hit_confirmed(killed: bool, headshot: bool)
## All the harm one attack did to one enemy, wherever it was worked out.
signal damage_dealt(amount: float, headshot: bool, place: Vector3, victim: int)
signal core_taken
signal core_lost
signal core_thrown(from: Vector3, velocity: Vector3)

## The number is sent over the network, so add new ones at the end.
enum Kit { GUN, SWORD, BOW, LAUNCHER, SNIPER, SHOTGUN, PEN, DEAGLE, GRIMOIRE, RAILGUN, UZIS, SHURIKEN, GOLDEN, BOLA }

## Every gun with ammo of its own. See WeaponData.stored_ammo. Sent over the
## network in this order, so add new ones at the end.
const GUNS: Array[int] = [Kit.GUN, Kit.SNIPER, Kit.SHOTGUN, Kit.DEAGLE, Kit.RAILGUN, Kit.UZIS, Kit.GOLDEN]
## Weapons that never run out, but need a moment after each use. See
## WeaponData.cooling_ticks. For the shotgun it is only the Flint-Knock. Sent
## over the network in this order, so add new ones at the end.
const COOLING: Array[int] = [Kit.GRIMOIRE, Kit.SHURIKEN, Kit.BOLA, Kit.SHOTGUN]
## The KillCamera follows only the bullets of these, the rifle and the sniper.
const WITH_KILL_CAMERA: Array[int] = [Kit.GUN, Kit.SNIPER]

## Counting further would only fill the network.
const MOST_CARRY_TICKS: int = 60
const TAKE_ACTIONS: Dictionary[int, int] = {
	InputCommand.Action.TAKE_GUN: Kit.GUN,
	InputCommand.Action.TAKE_SWORD: Kit.SWORD,
	InputCommand.Action.TAKE_BOW: Kit.BOW,
	InputCommand.Action.TAKE_LAUNCHER: Kit.LAUNCHER,
	InputCommand.Action.TAKE_SNIPER: Kit.SNIPER,
	InputCommand.Action.TAKE_SHOTGUN: Kit.SHOTGUN,
	InputCommand.Action.TAKE_PEN: Kit.PEN,
	InputCommand.Action.TAKE_DEAGLE: Kit.DEAGLE,
	InputCommand.Action.TAKE_GRIMOIRE: Kit.GRIMOIRE,
	InputCommand.Action.TAKE_RAILGUN: Kit.RAILGUN,
	InputCommand.Action.TAKE_UZIS: Kit.UZIS,
	InputCommand.Action.TAKE_SHURIKEN: Kit.SHURIKEN,
	InputCommand.Action.TAKE_GOLDEN: Kit.GOLDEN,
	InputCommand.Action.TAKE_BOLA: Kit.BOLA,
}

@export var rifle_tuning: RifleTuning
@export var sword_tuning: SwordTuning
@export var bow_tuning: BowTuning
@export var launcher_tuning: LauncherTuning
@export var shotgun_tuning: ShotgunTuning
@export var sniper_tuning: SniperTuning
@export var pen_tuning: PenTuning
@export var core_tuning: CoreTuning = preload("res://tuning/core.tres")
@export var deagle_tuning: RifleTuning = preload("res://tuning/deagle.tres")
@export var railgun_tuning: RailgunTuning = preload("res://tuning/railgun.tres")
@export var uzis_tuning: RifleTuning = preload("res://tuning/uzis.tres")
@export var golden_tuning: RifleTuning = preload("res://tuning/golden.tres")
@export var grimoire_tuning: GrimoireTuning = preload("res://tuning/grimoire.tres")
@export var shuriken_tuning: ShurikenTuning = preload("res://tuning/shuriken.tres")
@export var bola_tuning: BolaTuning = preload("res://tuning/bola.tres")
@export var dagger_tuning: DaggerTuning = preload("res://tuning/dagger.tres")

var data: WeaponData
var rifle: Rifle
var sniper: Rifle
var shotgun: Shotgun
var sword: Sword
var bow: Bow
var launcher: Launcher
var pen: Pen
var deagle: Rifle
var railgun: Railgun
var uzis: Rifle
var golden: Rifle
var grimoire: Grimoire
var shuriken: Thrown
var bola: Thrown
var dagger: Dagger
var stamina: StaminaComponent
var body: CharacterBody3D
var motor: MovementMotor

## Nobody has a weapon in this mode, only what they can carry. Net sets it.
static var nobody_armed: bool = false

## Turned off, a sword block only stops bullets and projectiles. Nothing flies
## back, so it hurts nobody. The host's switch is the one that counts.
var returns_blocked: bool = true
## True while a blocked bullet flies back, so its harm counts for this player.
var returning_bullet: bool = false
## Weapons the class may take out.
## Avatars scroll through weapons, so theirs need not come up first.
var can_swap_again: bool = false
var _allowed_kits: Array[int] = [Kit.GUN, Kit.SWORD, Kit.BOW, Kit.LAUNCHER]
## What a class starts with on the swap key.
var _second_kit: int = Kit.SWORD
var _player_tuning: PlayerTuning
var _pressed: int = 0


func setup(owner_body: CharacterBody3D, owner_motor: MovementMotor,
		owner_stamina: StaminaComponent, player_tuning: PlayerTuning) -> void:
	body = owner_body
	motor = owner_motor
	stamina = owner_stamina
	rifle = Rifle.new(rifle_tuning)
	sniper = Rifle.new(sniper_tuning)
	shotgun = Shotgun.new(shotgun_tuning)
	sword = Sword.new(sword_tuning)
	bow = Bow.new(bow_tuning)
	launcher = Launcher.new(launcher_tuning)
	pen = Pen.new(pen_tuning)
	deagle = Rifle.new(deagle_tuning)
	railgun = Railgun.new(railgun_tuning)
	uzis = Rifle.new(uzis_tuning)
	golden = Rifle.new(golden_tuning)
	grimoire = Grimoire.new(grimoire_tuning)
	shuriken = Thrown.new(ProjectileData.Kind.SHURIKEN, Kit.SHURIKEN, shuriken_tuning)
	bola = Thrown.new(ProjectileData.Kind.BOLA, Kit.BOLA, bola_tuning)
	dagger = Dagger.new(dagger_tuning)
	_player_tuning = player_tuning
	reset()


func simulate(command: InputCommand) -> void:
	_pressed = command.buttons & ~data.previous_buttons
	data.previous_buttons = command.buttons
	_keep_countered_recoil(command)
	gun().cool_down(data)
	for i: int in GUNS.size():
		data.stored_cooldown[i] = maxi(0, data.stored_cooldown[i] - 1)
	for i: int in COOLING.size():
		data.cooling_ticks[i] = maxi(0, data.cooling_ticks[i] - 1)
	bow.cool_down(data)
	launcher.cool_down(data)
	RifleStance.update(self, command)
	Projectiles.simulate(self)
	_carry_core(command)
	dagger.listen(self)
	var wanted := _wanted_kit()
	if data.swap_ticks > 0:
		data.swap_ticks -= 1
		if wanted != data.kit and (can_swap_again or data.only_kit >= 0):
			_change_past(wanted)
	elif wanted != data.kit:
		_change_kit(wanted)
	elif is_unarmed():
		pass  # No weapon, but the moves that come with it still work.
	elif is_smoking() and data.kit != Kit.SWORD:  # The sword sees to it itself.
		data.fire_buffer_ticks = 0
		data.flint_buffer_ticks = 0
		bow.put_away(data)
		pen.put_away(data)
		railgun.put_away(self)
	elif data.kit != Kit.SWORD and dagger.tick(self, command):
		pass  # Both the weapon and its trigger are out of the way.
	elif holds_gun():
		gun().tick(self, command)
	elif data.kit == Kit.SWORD:
		sword.tick(self, command)
	elif data.kit == Kit.BOW:
		bow.tick(self, command)
	elif data.kit == Kit.PEN:
		pen.tick(self)
	elif data.kit == Kit.GRIMOIRE:
		grimoire.tick(self, command)
	elif data.kit == Kit.SHURIKEN:
		shuriken.tick(self, command)
	elif data.kit == Kit.BOLA:
		bola.tick(self, command)
	else:
		launcher.tick(self, command)
	motor.data.speed_scale = 1.0
	if data.blocking:
		motor.data.speed_scale = sword.tuning.block_speed_multiplier
	elif data.draw_ticks > 0:
		motor.data.speed_scale = bow.tuning.draw_speed_multiplier
	elif holds_gun():
		motor.data.speed_scale = RifleStance.speed_multiplier(self)
	motor.data.speed_scale *= motor.abilities.speed_boost() * motor.abilities.leg_share()


## True while the core or nothing at all is in hand.
func is_unarmed() -> bool:
	return data.carry_ticks != 0 or nobody_armed


## Healing takes both hands, so there is no attacking until it is done.
func is_smoking() -> bool:
	return motor.abilities.data.smoke_ticks > 0


## Out and ready, which is when you run faster.
func holds_pen() -> bool:
	return data.kit == Kit.PEN and data.swap_ticks == 0 and not is_unarmed()


func has_core() -> bool:
	return data.carry_ticks > 0


## The host says so when the player reaches the core.
func take_core() -> void:
	data.carry_ticks = 1
	lower_weapon()
	dagger.put_away(data)
	core_taken.emit()


func lose_core() -> void:
	data.carry_ticks = -Ticks.from_seconds(core_tuning.rearm_time)
	core_lost.emit()


func _carry_core(command: InputCommand) -> void:
	if data.carry_ticks < 0:
		data.carry_ticks += 1
	elif data.carry_ticks > 0:
		data.carry_ticks = mini(data.carry_ticks + 1, MOST_CARRY_TICKS)
		if was_pressed(InputCommand.Action.FIRE) and data.carry_ticks > Ticks.from_seconds(core_tuning.throw_lock_time):
			data.carry_ticks = -Ticks.from_seconds(core_tuning.rearm_time)
			core_thrown.emit(motor.eye_position(), aim_direction(command) * core_tuning.throw_speed)


## True once a burst is over and part of its recoil will stay.
func has_settled_recoil() -> bool:
	return data.recoil_kept != Vector2.ZERO \
			and data.ticks_since_shot > Ticks.from_seconds(gun().tuning.recoil_recovery_delay)


## Recoil that stays moves into the look angles, so it cannot pile up over
## many bursts. PlayerInput adds it to the angles in the same tick, and the
## view does not move.
func settle_recoil(command: InputCommand) -> void:
	if command.is_held(InputCommand.Action.SETTLE):
		data.recoil -= data.recoil_kept
		data.facing_yaw += data.recoil_kept.x
		data.facing_pitch += data.recoil_kept.y
		data.recoil_kept = Vector2.ZERO


## Mouse movement against the recoil counts as pulling it back.
func _keep_countered_recoil(command: InputCommand) -> void:
	var turned := Vector2(angle_difference(data.facing_yaw, command.yaw), command.pitch - data.facing_pitch)
	data.facing_yaw = command.yaw
	data.facing_pitch = command.pitch
	data.recoil_kept = (data.recoil_kept - turned).clamp(data.recoil.min(Vector2.ZERO), data.recoil.max(Vector2.ZERO))


## The gun that WeaponData's ammo, reload and recoil belong to right now.
func gun() -> Rifle:
	return gun_of(data.kit)


## The rifle for a kit that is not a gun.
func gun_of(kit: int) -> Rifle:
	match kit:
		Kit.SNIPER: return sniper
		Kit.SHOTGUN: return shotgun
		Kit.DEAGLE: return deagle
		Kit.RAILGUN: return railgun
		Kit.UZIS: return uzis
		Kit.GOLDEN: return golden
	return rifle


## How hard each gun in GUNS kicks.
func set_recoil(shares: PackedFloat32Array) -> void:
	for i: int in GUNS.size():
		gun_of(GUNS[i]).recoil_share = shares[i]


func holds_gun() -> bool:
	return data.kit in GUNS and not nobody_armed


func holds_shotgun() -> bool:
	return data.kit == Kit.SHOTGUN and not nobody_armed


func holds_rifle() -> bool:
	return data.kit == Kit.GUN and not nobody_armed


## Ticks until a weapon in COOLING can be used again.
func cooling(kit: int) -> int:
	return data.cooling_ticks[COOLING.find(kit)]


func start_cooling(kit: int, seconds: float) -> void:
	data.cooling_ticks[COOLING.find(kit)] = maxi(1, Ticks.from_seconds(seconds))


func was_pressed(action: InputCommand.Action) -> bool:
	return (_pressed & action) != 0


## True if a sword block stopped a bullet fired from this point.
func try_block_bullet(from: Vector3, cost_share: float = 1.0) -> bool:
	return sword.try_block_bullet(self, from, cost_share)


func is_covered(from: Vector3) -> bool:
	return sword.is_covered(self, from)


## Sends a bullet this player just blocked back to where it came from.
func return_bullet(shot: ShotResult, max_range: float, damage_at: Callable, returns: int, cost_share: float) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([shot.from, shot.to])
	var back := (shot.from - shot.to).normalized()
	var up := Vector3.RIGHT if absf(back.y) > 0.99 else Vector3.UP
	var direction := Hitscan.spread_direction(Basis.looking_at(back, up), sword.tuning.bullet_return_spread, random)
	returning_bullet = true
	HealthComponent.returning = HealthComponent.of(body)
	var returned := Hitscan.fire(body, shot.to, direction, max_range, damage_at, returns, cost_share)
	returning_bullet = false
	HealthComponent.returning = null
	bullet_returned.emit(returned)


## Takes over an arrow, shuriken or grenade this player just blocked and sends it back.
func deflect(projectile: ProjectileData) -> void:
	var speed := maxf(projectile.velocity.length() * sword.tuning.deflect_speed_multiplier,
			sword.tuning.deflect_minimum_speed)
	projectile.velocity = -projectile.velocity.normalized() * speed
	projectile.previous_position = projectile.position
	projectile.deflected = true
	match projectile.kind:
		ProjectileData.Kind.ARROW: projectile.ticks_left = Ticks.from_seconds(bow.tuning.life_time)
		ProjectileData.Kind.SHURIKEN: projectile.ticks_left = Ticks.from_seconds(shuriken.tuning.life_time)
		_: projectile.ticks_left = Ticks.from_seconds(launcher.tuning.fuse_time)
	projectile.id = data.next_projectile_id
	data.next_projectile_id += 1
	data.projectiles.append(projectile)


## Exactly where the crosshair points, including rifle recoil that is settling.
func aim_direction(command: InputCommand) -> Vector3:
	var pitch := clampf(command.pitch + data.recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	return Basis.from_euler(Vector3(pitch, command.yaw + data.recoil.x, 0.0)) * Vector3.FORWARD


## Sends an arrow, grenade or whatever was thrown off from the eye.
func launch(projectile: ProjectileData) -> void:
	projectile.id = data.next_projectile_id
	data.next_projectile_id += 1
	projectile.position = motor.eye_position()
	projectile.previous_position = projectile.position
	data.projectiles.append(projectile)
	projectile_launched.emit(projectile.kind)


## Full ammo, no recoil, nothing in flight. Keeps the chosen kit.
func reset() -> void:
	var old := data
	data = WeaponData.new()
	if old:
		data.kit = old.kit
		data.previous_kit = old.previous_kit
		data.loadout = old.loadout
		data.only_kit = old.only_kit
		data.issued_kit = old.issued_kit
		data.next_projectile_id = old.next_projectile_id
	data.grenades = launcher.tuning.magazine_size
	fill_guns()


## Every gun loaded and ready to fire.
func fill_guns() -> void:
	data.ammo = gun().tuning.magazine_size
	data.fire_cooldown_ticks = 0
	data.fire_buffer_ticks = 0
	data.reload_ticks = 0
	data.recoil = Vector2.ZERO
	data.recoil_kept = Vector2.ZERO
	data.shot_spread = 0.0
	data.flint_buffer_ticks = 0
	for i: int in GUNS.size():
		data.stored_ammo[i] = gun_of(GUNS[i]).tuning.magazine_size
		data.stored_cooldown[i] = 0


## Rounds left in any gun, in hand or not.
func ammo_of(kit: int) -> int:
	return data.ammo if _place_of(kit) == _place_of(data.kit) else data.stored_ammo[_place_of(kit)]


func set_tuning(new_rifle: RifleTuning, new_sword: SwordTuning, new_bow: BowTuning,
		new_launcher: LauncherTuning, new_player: PlayerTuning) -> void:
	bow.tuning = new_bow
	launcher.tuning = new_launcher
	data.grenades = mini(data.grenades, new_launcher.magazine_size)
	rifle_tuning = new_rifle
	rifle.tuning = new_rifle
	sword.tuning = new_sword
	_player_tuning = new_player
	data.ammo = mini(data.ammo, gun().tuning.magazine_size)


## In the order they are listed in, or of the number keys. There is always at
## least one weapon. Whoever picked their weapons always has the pen as well.
func allow_kits(mobility: MobilityClass) -> void:
	can_swap_again = mobility.free_moves
	_allowed_kits.assign(mobility.kits)
	if _allowed_kits.is_empty():
		for choice: Array in [[mobility.gun, Kit.GUN], [mobility.sword, Kit.SWORD], [mobility.bow, Kit.BOW],
				[mobility.launcher, Kit.LAUNCHER], [mobility.shotgun, Kit.SHOTGUN], [mobility.sniper, Kit.SNIPER]]:
			if choice[0]:
				_allowed_kits.append(choice[1])
	if _allowed_kits.is_empty():
		_allowed_kits.append(Kit.SWORD)
	if not mobility.kits.is_empty() and not mobility.only_kits:
		_allowed_kits.append(Kit.PEN)
	_second_kit = _allowed_kits[1 % _allowed_kits.size()]
	if data.only_kit >= 0:
		return
	if data.kit not in _allowed_kits:
		_change_kit(_allowed_kits[0])
	if data.previous_kit not in _allowed_kits:
		data.previous_kit = _second_kit
	if data.previous_kit == data.kit:
		data.previous_kit = _allowed_kits[0]  # Or the swap key would do nothing.


func allowed_kits() -> Array[int]:
	return _allowed_kits


## A class starts with its first weapon, and gets it out before it can shoot.
func start_with_first() -> void:
	if data.only_kit >= 0:
		return
	_change_kit(_allowed_kits[0])
	data.previous_kit = _second_kit


func kit_name() -> String:
	if data.kit in [Kit.DEAGLE, Kit.UZIS]:
		return "Heavy pistol" if data.kit == Kit.DEAGLE else "Twin SMGs"
	return (Kit.find_key(data.kit) as String).capitalize()


## Host only. The mode decides that this is the only weapon from now on, whatever
## was picked. -1 gives the choice back.
func force_kit(kit: int) -> void:
	if data.only_kit == kit:
		return
	data.only_kit = kit
	if kit < 0 and data.kit not in _allowed_kits:
		start_with_first()


## The kit the pressed key asks for, or the current one.
func _wanted_kit() -> int:
	if nobody_armed:
		return data.kit
	if data.only_kit >= 0:
		return data.only_kit
	for action: int in TAKE_ACTIONS:
		if was_pressed(action) and TAKE_ACTIONS[action] in _allowed_kits:
			return TAKE_ACTIONS[action]
	var here := _allowed_kits.find(data.kit)
	if was_pressed(InputCommand.Action.NEXT_KIT):
		return _allowed_kits[(here + 1) % _allowed_kits.size()]
	if was_pressed(InputCommand.Action.LAST_KIT):
		return _allowed_kits[posmod(here - 1, _allowed_kits.size())]
	return data.previous_kit if was_pressed(InputCommand.Action.SWAP_KIT) else data.kit


## Changes again before the weapon is up. What was only passed on the way does
## not count as the last weapon used.
func _change_past(kit: int) -> void:
	var used := data.previous_kit
	_change_kit(kit)
	if used != kit:
		data.previous_kit = used


func _change_kit(kit: int) -> void:
	_store_gun(_place_of(data.kit), _place_of(kit))
	data.previous_kit = data.kit
	data.kit = kit
	data.swap_ticks = Ticks.from_seconds(_player_tuning.kit_swap_time)
	lower_weapon()
	dagger.put_away(data)
	kit_swapped.emit(data.kit)


## Whatever the weapon was doing stops, a reload too.
func lower_weapon() -> void:
	sword.put_away(data)
	bow.put_away(data)
	pen.put_away(data)
	railgun.put_away(self)
	data.reload_ticks = 0
	data.fire_buffer_ticks = 0
	data.flint_buffer_ticks = 0


## Where a gun's ammo is kept. Weapons without any leave the rifle's in place.
static func _place_of(kit: int) -> int:
	return maxi(0, GUNS.find(kit))


## Each gun keeps its own ammo and the wait after its last shot.
func _store_gun(old: int, new: int) -> void:
	if old == new:
		return
	data.stored_ammo[old] = data.ammo
	data.stored_cooldown[old] = data.fire_cooldown_ticks
	data.ammo = data.stored_ammo[new]
	data.fire_cooldown_ticks = data.stored_cooldown[new]
	data.fire_buffer_ticks = 0
