class_name Player
extends CharacterBody3D
## Connects input to the simulation. All gameplay happens in simulate_tick().

@export var movement_tuning: MovementTuning
@export var player_tuning: PlayerTuning

var motor: MovementMotor
## Values before the latest tick, so the camera can smooth between ticks.
var previous_position: Vector3
var previous_recoil: Vector2
var previous_aim: float = 0.0
var previous_lean: float = 0.0
var current_tick: int = 0
## How far the picture is behind a correction from the host. Fades out.
var view_error: Vector3 = Vector3.ZERO
var _spawn: Vector3
## The loadout that is set up now.
var _loadout: int = 0

@onready var input: PlayerInput = $PlayerInput
@onready var health: HealthComponent = $Health
@onready var stamina: StaminaComponent = $Stamina
@onready var weapons: WeaponHolder = $Weapons
@onready var abilities: AbilityHolder = $Abilities
@onready var _collider: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	_spawn = global_position
	previous_position = global_position
	input.yaw = global_rotation.y
	global_rotation = Vector3.ZERO  # The body never turns, only the look angles do.
	motor = MovementMotor.new(self, _collider, movement_tuning)
	stamina.setup(player_tuning)
	weapons.setup(self, motor, stamina, player_tuning)
	abilities.setup(self, motor, weapons)
	health.reset(player_tuning.max_health)
	health.guard = weapons
	set_class(abilities.mobility)
	add_to_group(&"players")


func _physics_process(_delta: float) -> void:
	simulate_tick(input.sample(current_tick))


func simulate_tick(command: InputCommand) -> void:
	previous_position = global_position
	weapons.settle_recoil(command)
	previous_recoil = weapons.data.recoil
	previous_aim = weapons.data.aim
	previous_lean = motor.data.lean
	if not health.is_alive():
		current_tick += 1
		return
	_change_class_if_asked(command)
	abilities.simulate(command)
	motor.simulate(command)
	stamina.simulate()
	weapons.simulate(command)
	current_tick += 1


## Which way this player faces for whoever strikes now.
func facing_yaw() -> float:
	return motor.hit_yaw


func respawn_at(point: Vector3) -> void:
	_spawn = point
	respawn()


func respawn() -> void:
	motor.teleport(_spawn)
	abilities.reset()
	stamina.reset()
	weapons.reset()
	health.reset(player_tuning.max_health)
	previous_position = _spawn
	previous_recoil = Vector2.ZERO
	previous_aim = 0.0
	previous_lean = 0.0


## Class changes are commands like any other, so every computer agrees on them.
func _change_class_if_asked(command: InputCommand) -> void:
	var pressed := command.buttons & ~weapons.data.previous_buttons
	for i: int in Classes.LOADOUTS.size():
		if pressed & Classes.LOADOUT_ACTIONS[i] and weapons.data.loadout != i:
			weapons.data.loadout = i
			_loadout = i
			set_class(Classes.LOADOUTS[i])
			abilities.data.satchel_charges = abilities.blast_tuning.satchel_charges
			weapons.start_with_gun()


## Makes the class fit weapons.data after that was replaced from outside.
func follow_loadout() -> void:
	if weapons.data.loadout == _loadout:
		return
	_loadout = weapons.data.loadout
	var mobility := Classes.LOADOUTS[_loadout]
	abilities.mobility = mobility
	weapons.allow_kits(mobility.bow, mobility.launcher)
	weapons.set_gun(mobility.shotgun)
	input.use_satchel_keys(mobility.satchels)


## Changes what the player can do, what they carry and which keys do it.
func set_class(mobility: MobilityClass) -> void:
	abilities.mobility = mobility
	if not mobility.satchels:
		abilities.data.satchel_stage = Satchel.Stage.NONE
		abilities.data.hops_left = 0
	if not mobility.grapple:
		abilities.data.harpoon = AbilityData.Harpoon.STOWED
	weapons.allow_kits(mobility.bow, mobility.launcher)
	weapons.carry_shotgun(mobility.shotgun)
	input.use_satchel_keys(mobility.satchels)


func set_tuning(movement: MovementTuning, player: PlayerTuning,
		rifle: RifleTuning, sword: SwordTuning, sword_movement: SwordMovementTuning,
		gun_movement: GunMovementTuning, bow: BowTuning, launcher: LauncherTuning) -> void:
	player_tuning = player
	motor.set_tuning(movement)
	stamina.setup(player)
	weapons.set_tuning(rifle, sword, bow, launcher, player)
	abilities.set_tuning(sword_movement, gun_movement)
	health.reset(player.max_health)
