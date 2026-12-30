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
signal melee_hit(hit: MeleeHit)
signal bullet_blocked
signal block_broken
signal bow_drawn
signal projectile_launched(kind: ProjectileData.Kind)
signal projectile_hit(hit: ProjectileHit)
signal grenade_bounced(at: Vector3)

enum Kit { GUN, SWORD, BOW, LAUNCHER }

const TAKE_ACTIONS: Dictionary[int, int] = {
	InputCommand.Action.TAKE_GUN: Kit.GUN,
	InputCommand.Action.TAKE_SWORD: Kit.SWORD,
	InputCommand.Action.TAKE_BOW: Kit.BOW,
	InputCommand.Action.TAKE_LAUNCHER: Kit.LAUNCHER,
}

@export var rifle_tuning: RifleTuning
@export var sword_tuning: SwordTuning
@export var bow_tuning: BowTuning
@export var launcher_tuning: LauncherTuning
@export var shotgun_tuning: ShotgunTuning

var data: WeaponData
## The gun kit's weapon. Some classes carry a Shotgun here.
var rifle: Rifle
var sword: Sword
var bow: Bow
var launcher: Launcher
var stamina: StaminaComponent
var body: CharacterBody3D
var motor: MovementMotor

## Weapons the class may take out.
var _allowed_kits: Array[int] = [Kit.GUN, Kit.SWORD, Kit.BOW, Kit.LAUNCHER]
var _player_tuning: PlayerTuning
var _pressed: int = 0


func setup(owner_body: CharacterBody3D, owner_motor: MovementMotor,
		owner_stamina: StaminaComponent, player_tuning: PlayerTuning) -> void:
	body = owner_body
	motor = owner_motor
	stamina = owner_stamina
	rifle = Rifle.new(rifle_tuning)
	sword = Sword.new(sword_tuning)
	bow = Bow.new(bow_tuning)
	launcher = Launcher.new(launcher_tuning)
	_player_tuning = player_tuning
	reset()


func simulate(command: InputCommand) -> void:
	_pressed = command.buttons & ~data.previous_buttons
	data.previous_buttons = command.buttons
	data.facing_yaw = command.yaw
	rifle.cool_down(data)
	bow.cool_down(data)
	launcher.cool_down(data)
	Projectiles.simulate(self)
	var wanted := _wanted_kit()
	if data.swap_ticks > 0:
		data.swap_ticks -= 1
	elif wanted != data.kit:
		_change_kit(wanted)
	elif data.kit == Kit.GUN:
		rifle.tick(self, command)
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


func was_pressed(action: InputCommand.Action) -> bool:
	return (_pressed & action) != 0


## True if a sword block stopped a bullet fired from this point.
func try_block_bullet(from: Vector3) -> bool:
	return sword.try_block_bullet(self, from)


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
		data.next_projectile_id = old.next_projectile_id
	data.grenades = launcher.tuning.magazine_size
	data.ammo = rifle.tuning.magazine_size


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
	data.ammo = mini(data.ammo, rifle.tuning.magazine_size)


func allow_kits(with_bow: bool, with_launcher: bool) -> void:
	_allowed_kits = [Kit.GUN, Kit.SWORD]
	if with_bow:
		_allowed_kits.append(Kit.BOW)
	if with_launcher:
		_allowed_kits.append(Kit.LAUNCHER)
	if data.kit not in _allowed_kits:
		_change_kit(Kit.GUN)
	if data.previous_kit not in _allowed_kits:
		data.previous_kit = Kit.SWORD


## Puts a loaded shotgun or rifle in the gun kit. Does nothing if it is there.
func carry_shotgun(wanted: bool) -> void:
	if wanted == (rifle is Shotgun):
		if wanted:
			rifle.tuning = shotgun_tuning
		return
	rifle = Shotgun.new(shotgun_tuning) if wanted else Rifle.new(rifle_tuning)
	data.ammo = rifle.tuning.magazine_size
	data.reload_ticks = 0
	data.fire_cooldown_ticks = 0
	data.recoil = Vector2.ZERO
	data.shot_spread = 0.0


func kit_name() -> String:
	return (Kit.find_key(data.kit) as String).capitalize()


## The kit the pressed key asks for, or the current one.
func _wanted_kit() -> int:
	for action: int in TAKE_ACTIONS:
		if was_pressed(action) and TAKE_ACTIONS[action] in _allowed_kits:
			return TAKE_ACTIONS[action]
	return data.previous_kit if was_pressed(InputCommand.Action.SWAP_KIT) else data.kit


func _change_kit(kit: int) -> void:
	data.previous_kit = data.kit
	data.kit = kit
	data.swap_ticks = Ticks.from_seconds(_player_tuning.kit_swap_time)
	sword.put_away(data)
	bow.put_away(data)
	data.reload_ticks = 0  # Swapping away cancels a reload.
	kit_swapped.emit(data.kit)
