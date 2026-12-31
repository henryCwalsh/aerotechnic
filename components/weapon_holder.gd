class_name WeaponHolder
extends Node
## Holds a player's kit and runs its weapon, one tick at a time.
## The signals are for effects, sound and UI only.

signal fired(shot: ShotResult)
## All pellets of one shotgun blast.
signal volley_fired(shots: Array[ShotResult])
signal push_fired
signal reload_started
signal reload_finished
signal kit_swapped(kit: Kit)
signal swung
signal stabbed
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
## Only in a joined game: the host says your shot or projectile hurt someone.
signal hit_confirmed(killed: bool, headshot: bool)
signal core_taken
signal core_lost
signal core_thrown(from: Vector3, velocity: Vector3)

## The number is sent over the network, so add new ones at the end.
enum Kit { GUN, SWORD, BOW, LAUNCHER, SNIPER, SHOTGUN }

## Counting further would only fill the network.
const MOST_CARRY_TICKS: int = 60
const TAKE_ACTIONS: Dictionary[int, int] = {
	InputCommand.Action.TAKE_GUN: Kit.GUN,
	InputCommand.Action.TAKE_SWORD: Kit.SWORD,
	InputCommand.Action.TAKE_BOW: Kit.BOW,
	InputCommand.Action.TAKE_LAUNCHER: Kit.LAUNCHER,
	InputCommand.Action.TAKE_SNIPER: Kit.SNIPER,
	InputCommand.Action.TAKE_SHOTGUN: Kit.SHOTGUN,
}

@export var rifle_tuning: RifleTuning
@export var sword_tuning: SwordTuning
@export var bow_tuning: BowTuning
@export var launcher_tuning: LauncherTuning
@export var shotgun_tuning: ShotgunTuning
@export var sniper_tuning: SniperTuning
@export var core_tuning: CoreTuning = preload("res://tuning/core.tres")

var data: WeaponData
## The gun kit's weapon. Some classes carry a Shotgun here.
var rifle: Rifle
## A second gun with its own ammo, see gun().
var sniper: Rifle
## A third, for classes that carry it besides the rifle.
var shotgun: Shotgun
var sword: Sword
var bow: Bow
var launcher: Launcher
var stamina: StaminaComponent
var body: CharacterBody3D
var motor: MovementMotor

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
	_player_tuning = player_tuning
	reset()


func simulate(command: InputCommand) -> void:
	_pressed = command.buttons & ~data.previous_buttons
	data.previous_buttons = command.buttons
	_keep_countered_recoil(command)
	gun().cool_down(data)
	data.stowed_cooldown_ticks = maxi(0, data.stowed_cooldown_ticks - 1)
	data.shotgun_cooldown_ticks = maxi(0, data.shotgun_cooldown_ticks - 1)
	bow.cool_down(data)
	launcher.cool_down(data)
	RifleStance.update(self, command)
	Projectiles.simulate(self)
	_carry_core(command)
	var wanted := _wanted_kit()
	if data.swap_ticks > 0:
		data.swap_ticks -= 1
		if wanted != data.kit and can_swap_again:
			_change_past(wanted)
	elif wanted != data.kit:
		_change_kit(wanted)
	elif data.carry_ticks != 0:
		pass  # No weapon, but the moves that come with it still work.
	elif holds_gun():
		gun().tick(self, command)
	elif data.kit == Kit.SWORD:
		sword.tick(self, command)
	elif data.kit == Kit.BOW:
		bow.tick(self, command)
	else:
		launcher.tick(self, command)
	motor.data.speed_scale = 1.0
	if data.blocking:
		motor.data.speed_scale = sword.tuning.block_speed_multiplier
	elif data.draw_ticks > 0:
		motor.data.speed_scale = bow.tuning.draw_speed_multiplier
	elif holds_gun():
		motor.data.speed_scale = RifleStance.speed_multiplier(self)
	motor.data.speed_scale *= motor.abilities.speed_boost()


## True while the core or nothing at all is in hand.
func is_unarmed() -> bool:
	return data.carry_ticks != 0


func has_core() -> bool:
	return data.carry_ticks > 0


## The host says so when the player reaches the core.
func take_core() -> void:
	data.carry_ticks = 1
	sword.put_away(data)
	bow.put_away(data)
	data.reload_ticks = 0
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
	match data.kit:
		Kit.SNIPER: return sniper
		Kit.SHOTGUN: return shotgun
	return rifle


func holds_gun() -> bool:
	return data.kit in [Kit.GUN, Kit.SNIPER, Kit.SHOTGUN]


## Either in place of the rifle or besides it.
func holds_shotgun() -> bool:
	return holds_gun() and gun() is Shotgun


func holds_rifle() -> bool:
	return data.kit == Kit.GUN and rifle is not Shotgun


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
	var returned := Hitscan.fire(body, shot.to, direction, max_range, damage_at, returns, cost_share)
	returning_bullet = false
	bullet_returned.emit(returned)


## Takes over an arrow or grenade this player just blocked and sends it back.
func deflect(projectile: ProjectileData) -> void:
	var speed := maxf(projectile.velocity.length() * sword.tuning.deflect_speed_multiplier,
			sword.tuning.deflect_minimum_speed)
	projectile.velocity = -projectile.velocity.normalized() * speed
	projectile.previous_position = projectile.position
	projectile.deflected = true
	projectile.ticks_left = Ticks.from_seconds(bow.tuning.life_time
			if projectile.kind == ProjectileData.Kind.ARROW else launcher.tuning.fuse_time)
	projectile.id = data.next_projectile_id
	data.next_projectile_id += 1
	data.projectiles.append(projectile)


## Exactly where the crosshair points, including rifle recoil that is settling.
func aim_direction(command: InputCommand) -> Vector3:
	var pitch := clampf(command.pitch + data.recoil.y, -PlayerInput.MAX_PITCH, PlayerInput.MAX_PITCH)
	return Basis.from_euler(Vector3(pitch, command.yaw + data.recoil.x, 0.0)) * Vector3.FORWARD


## Sends an arrow or grenade off from the eye.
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
		data.next_projectile_id = old.next_projectile_id
	data.grenades = launcher.tuning.magazine_size
	_fill_guns()


func _fill_guns() -> void:
	data.ammo = gun().tuning.magazine_size
	# See _change_kit(): the rifle's place is where the others are swapped with.
	data.stowed_ammo = (rifle if data.kit == Kit.SNIPER else sniper).tuning.magazine_size
	data.shotgun_ammo = (rifle if data.kit == Kit.SHOTGUN else shotgun).tuning.magazine_size


func set_tuning(new_rifle: RifleTuning, new_sword: SwordTuning, new_bow: BowTuning,
		new_launcher: LauncherTuning, new_player: PlayerTuning) -> void:
	bow.tuning = new_bow
	launcher.tuning = new_launcher
	data.grenades = mini(data.grenades, new_launcher.magazine_size)
	rifle_tuning = new_rifle
	if rifle is not Shotgun:
		rifle.tuning = new_rifle
	sword.tuning = new_sword
	_player_tuning = new_player
	data.ammo = mini(data.ammo, gun().tuning.magazine_size)


func allow_kits(mobility: MobilityClass) -> void:
	can_swap_again = mobility.free_moves
	if mobility.free_moves:
		_allow_any(mobility)
		return
	_second_kit = Kit.SNIPER if mobility.sniper else Kit.SWORD
	_allowed_kits = [_second_kit]
	if mobility.gun:
		_allowed_kits.push_front(Kit.GUN)
	if mobility.bow:
		_allowed_kits.append(Kit.BOW)
	if mobility.launcher:
		_allowed_kits.append(Kit.LAUNCHER)
	_put_away_others()


## In the order of the number keys. There is always at least one weapon.
func _allow_any(mobility: MobilityClass) -> void:
	_allowed_kits.clear()
	for choice: Array in [[mobility.gun, Kit.GUN], [mobility.sword, Kit.SWORD], [mobility.bow, Kit.BOW],
			[mobility.launcher, Kit.LAUNCHER], [mobility.second_shotgun, Kit.SHOTGUN], [mobility.sniper, Kit.SNIPER]]:
		if choice[0]:
			_allowed_kits.append(choice[1])
	if _allowed_kits.is_empty():
		_allowed_kits.append(Kit.SWORD)
	_second_kit = _allowed_kits[1 % _allowed_kits.size()]
	_put_away_others()
	if data.previous_kit == data.kit:
		data.previous_kit = _allowed_kits[0]  # Or the swap key would do nothing.


func allowed_kits() -> Array[int]:
	return _allowed_kits


func _put_away_others() -> void:
	if data.kit not in _allowed_kits:
		_change_kit(_allowed_kits[0])
	if data.previous_kit not in _allowed_kits:
		data.previous_kit = _second_kit


## A class starts with its first weapon, and gets it out before it can shoot.
func start_with_first() -> void:
	_change_kit(_allowed_kits[0])
	data.previous_kit = _second_kit


## Puts a loaded shotgun or rifle in the gun kit. Does nothing if it is there.
func carry_shotgun(wanted: bool) -> void:
	if wanted == (rifle is Shotgun):
		if wanted:
			rifle.tuning = shotgun_tuning
		return
	set_gun(wanted)
	_fill_guns()
	data.stowed_cooldown_ticks = 0
	data.reload_ticks = 0
	data.fire_cooldown_ticks = 0
	data.recoil = Vector2.ZERO
	data.recoil_kept = Vector2.ZERO
	data.shot_spread = 0.0
	data.push_used = false
	data.push_click = Shotgun.Click.NONE


## Only the weapon itself, without touching its state.
func set_gun(is_shotgun: bool) -> void:
	if is_shotgun != (rifle is Shotgun):
		rifle = Shotgun.new(shotgun_tuning) if is_shotgun else Rifle.new(rifle_tuning)


func kit_name() -> String:
	return (Kit.find_key(data.kit) as String).capitalize()


## The kit the pressed key asks for, or the current one.
func _wanted_kit() -> int:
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
	# Each gun keeps its own ammo, and the wait after its last shot. What is put
	# away changes places with the rifle first, and then with what is taken out.
	if data.kit != kit:
		_trade_places(data.kit)
		_trade_places(kit)
	data.previous_kit = data.kit
	data.kit = kit
	data.swap_ticks = Ticks.from_seconds(_player_tuning.kit_swap_time)
	sword.put_away(data)
	bow.put_away(data)
	data.reload_ticks = 0  # Swapping away cancels a reload.
	kit_swapped.emit(data.kit)


func _trade_places(kit: int) -> void:
	var ammo := data.ammo
	var cooldown := data.fire_cooldown_ticks
	if kit == Kit.SNIPER:
		data.ammo = data.stowed_ammo
		data.stowed_ammo = ammo
		data.fire_cooldown_ticks = data.stowed_cooldown_ticks
		data.stowed_cooldown_ticks = cooldown
	elif kit == Kit.SHOTGUN:
		data.ammo = data.shotgun_ammo
		data.shotgun_ammo = ammo
		data.fire_cooldown_ticks = data.shotgun_cooldown_ticks
		data.shotgun_cooldown_ticks = cooldown
	else:
		return
	data.fire_buffer_ticks = 0
