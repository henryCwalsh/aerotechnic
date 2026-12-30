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

enum Kit { GUN, SWORD }

@export var rifle_tuning: RifleTuning
@export var sword_tuning: SwordTuning
@export var shotgun_tuning: ShotgunTuning

var data: WeaponData
## The gun kit's weapon. Some classes carry a Shotgun here.
var rifle: Rifle
var sword: Sword
var stamina: StaminaComponent
var body: CharacterBody3D
var motor: MovementMotor

var _player_tuning: PlayerTuning
var _pressed: int = 0


func setup(owner_body: CharacterBody3D, owner_motor: MovementMotor,
		owner_stamina: StaminaComponent, player_tuning: PlayerTuning) -> void:
	body = owner_body
	motor = owner_motor
	stamina = owner_stamina
	rifle = Rifle.new(rifle_tuning)
	sword = Sword.new(sword_tuning)
	_player_tuning = player_tuning
	reset()


func simulate(command: InputCommand) -> void:
	_pressed = command.buttons & ~data.previous_buttons
	data.previous_buttons = command.buttons
	data.facing_yaw = command.yaw
	rifle.cool_down(data)
	if data.swap_ticks > 0:
		data.swap_ticks -= 1
	elif was_pressed(InputCommand.Action.SWAP_KIT):
		_swap_kit()
	elif data.kit == Kit.GUN:
		rifle.tick(self, command)
	else:
		sword.tick(self, command)
	motor.data.speed_scale = sword.tuning.block_speed_multiplier if data.blocking else 1.0


func was_pressed(action: InputCommand.Action) -> bool:
	return (_pressed & action) != 0


## True if a sword block stopped a bullet fired from this point.
func try_block_bullet(from: Vector3) -> bool:
	return sword.try_block_bullet(self, from)


## Full ammo, no recoil. Keeps the chosen kit.
func reset() -> void:
	var kit: int = data.kit if data else int(Kit.GUN)
	data = WeaponData.new()
	data.kit = kit
	data.ammo = rifle.tuning.magazine_size


func set_tuning(new_rifle: RifleTuning, new_sword: SwordTuning, new_player: PlayerTuning) -> void:
	rifle_tuning = new_rifle
	if rifle is not Shotgun:
		rifle.tuning = new_rifle
	sword.tuning = new_sword
	_player_tuning = new_player
	data.ammo = mini(data.ammo, rifle.tuning.magazine_size)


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


func _swap_kit() -> void:
	data.kit = Kit.SWORD if data.kit == Kit.GUN else Kit.GUN
	data.swap_ticks = Ticks.from_seconds(_player_tuning.kit_swap_time)
	sword.put_away(data)
	data.reload_ticks = 0  # Swapping away cancels a reload.
	kit_swapped.emit(data.kit)
