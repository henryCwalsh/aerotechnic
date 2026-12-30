class_name WeaponHolder
extends Node
## Holds a player's kit and runs its weapon, one tick at a time.
## The signals are for effects, sound and UI only.

signal fired(shot: ShotResult)
signal reload_started
signal reload_finished
signal kit_swapped(kit: Kit)

enum Kit { GUN, SWORD }

@export var rifle_tuning: RifleTuning

var data: WeaponData
var rifle: Rifle
var body: CharacterBody3D
var motor: MovementMotor

var _player_tuning: PlayerTuning
var _pressed: int = 0


func setup(owner_body: CharacterBody3D, owner_motor: MovementMotor, player_tuning: PlayerTuning) -> void:
	body = owner_body
	motor = owner_motor
	rifle = Rifle.new(rifle_tuning)
	_player_tuning = player_tuning
	reset()


func simulate(command: InputCommand) -> void:
	_pressed = command.buttons & ~data.previous_buttons
	data.previous_buttons = command.buttons
	rifle.cool_down(data)
	if data.swap_ticks > 0:
		data.swap_ticks -= 1
	elif was_pressed(InputCommand.Action.SWAP_KIT):
		_swap_kit()
	elif data.kit == Kit.GUN:
		rifle.tick(self, command)


func was_pressed(action: InputCommand.Action) -> bool:
	return (_pressed & action) != 0


## Full ammo, no recoil. Keeps the chosen kit.
func reset() -> void:
	var kit: int = data.kit if data else int(Kit.GUN)
	data = WeaponData.new()
	data.kit = kit
	data.ammo = rifle.tuning.magazine_size


func set_tuning(new_rifle: RifleTuning, new_player: PlayerTuning) -> void:
	rifle.tuning = new_rifle
	_player_tuning = new_player
	data.ammo = mini(data.ammo, new_rifle.magazine_size)


func kit_name() -> String:
	return (Kit.find_key(data.kit) as String).capitalize()


func _swap_kit() -> void:
	data.kit = Kit.SWORD if data.kit == Kit.GUN else Kit.GUN
	data.swap_ticks = Ticks.from_seconds(_player_tuning.kit_swap_time)
	data.reload_ticks = 0  # Swapping away cancels a reload.
	kit_swapped.emit(data.kit)
