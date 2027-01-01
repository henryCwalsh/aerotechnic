class_name Player
extends CharacterBody3D
## Connects input to the simulation. All gameplay happens in simulate_tick().

## The Avatar's build is another one now.
signal build_changed

const SLOW_MOVEMENT: MovementTuning = preload("res://tuning/slow_movement.tres")
## Seconds until the weapon is ready again after planting or defusing.
const USE_LOWERS: float = 0.3

@export var movement_tuning: MovementTuning
@export var player_tuning: PlayerTuning
## What the host changed about how everyone moves, see MatchOptions. Not a constant,
## or its numbers would be read once when this script is compiled.
@export var match_tuning: MatchTuning = preload("res://tuning/match.tres")

var motor: MovementMotor
## Values before the latest tick, so the camera can smooth between ticks.
var previous_position: Vector3
var previous_recoil: Vector2
var previous_aim: float = 0.0
var current_tick: int = 0
## How far the picture is behind a correction from the host. Fades out.
var view_error: Vector3 = Vector3.ZERO
var _spawn: Vector3
## Slow and careful, as Bomb defusal is played. Change it with set_slow_pace().
var slow_pace: bool = false
## Tells whether holding the use key does something here and now. Whoever does it
## stands still and can't shoot. Set by NetMatch.
var can_use: Callable = Callable()
## While this is off, a new build waits. Nobody changes weapons in the middle of a round.
var may_change_build: bool = true:
	set(value):
		may_change_build = value
		if value and _waiting_build:
			var wanted := _waiting_build
			_waiting_build = null
			use_build(wanted)
var _waiting_build: AvatarBuild
## What this player's Avatar can do, and the weapons they picked. Change it with use_build().
var build: AvatarBuild = AvatarBuild.starting()
## The tuning files as they are, by file name. Avatars play with changed copies.
var _plain: Dictionary[StringName, Resource] = {}
var _tuned: bool = false
## The loadout that is set up now.
var _loadout: int = 0
## The same for WeaponData.issued_kit.
var _issued: int = -1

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
	health.siphon_share = player_tuning.siphon_share
	health.guard = weapons
	set_class(abilities.mobility)
	add_to_group(&"players")


func _physics_process(_delta: float) -> void:
	simulate_tick(input.sample(current_tick))
	health.burn_tick()


func simulate_tick(command: InputCommand) -> void:
	previous_position = global_position
	if motor.data.held_ticks > 0:
		motor.data.held_ticks -= 1
		command = _only_looking(command)
	if command.is_held(InputCommand.Action.USE) and slow_pace and health.is_alive() and can_use.is_valid() and can_use.call():
		command = _only_using(command)
	weapons.settle_recoil(command)
	previous_recoil = weapons.data.recoil
	previous_aim = weapons.data.aim
	if not health.is_alive():
		current_tick += 1
		return
	_change_class_if_asked(command)
	abilities.simulate(command)
	motor.simulate(abilities.for_legs(command))
	stamina.simulate()
	weapons.simulate(command)
	current_tick += 1


## What is left of a command before a kickoff. You may still choose a class.
func _only_looking(command: InputCommand) -> InputCommand:
	var rest := InputCommand.new()
	rest.tick = command.tick
	rest.yaw = command.yaw
	rest.pitch = command.pitch
	var allowed: int = InputCommand.Action.SETTLE | InputCommand.Action.SWAP_KIT
	for action: int in Classes.LOADOUT_ACTIONS:
		allowed |= action
	rest.buttons = command.buttons & allowed
	return rest


## Both hands are busy. The weapon comes up again afterwards.
func _only_using(command: InputCommand) -> InputCommand:
	var rest := _only_looking(command)
	rest.buttons |= command.buttons & (InputCommand.Action.USE | InputCommand.Action.CROUCH)
	weapons.data.swap_ticks = maxi(weapons.data.swap_ticks, Ticks.from_seconds(USE_LOWERS))
	return rest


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
	if _issued >= 0 and weapons.data.kit != _issued:
		weapons.start_with_first()
		weapons.data.swap_ticks = 0
	health.reset(player_tuning.max_health)
	previous_position = _spawn
	previous_recoil = Vector2.ZERO
	previous_aim = 0.0


## Class changes are commands like any other, so every computer agrees on them.
func _change_class_if_asked(command: InputCommand) -> void:
	var pressed := command.buttons & ~weapons.data.previous_buttons
	for i: int in Classes.LOADOUTS.size():
		if pressed & Classes.LOADOUT_ACTIONS[i] and weapons.data.loadout != i:
			weapons.data.loadout = i
			_loadout = i
			set_class(_class_of(i))
			abilities.data.satchel_charges = abilities.blast_tuning.satchel_charges
			if _issued < 0:
				weapons.fill_guns()
				weapons.start_with_first()


## Makes the class fit weapons.data after that was replaced from outside.
func follow_loadout() -> void:
	if weapons.data.loadout == _loadout and weapons.data.issued_kit == _issued:
		return
	_loadout = weapons.data.loadout
	_issued = weapons.data.issued_kit
	_follow_class()


## Another player's build, as the host tells it. What they do with it comes
## with their state, so nothing else changes.
func show_build(new_build: AvatarBuild) -> void:
	build = new_build
	weapons.set_recoil(build.recoil)
	weapons.pen.butterfly = build.butterfly
	if _loadout != 0:
		_follow_class()


func _follow_class() -> void:
	var mobility := _class_of(_loadout)
	_use_tuning_of(mobility)
	abilities.mobility = mobility
	weapons.allow_kits(mobility)
	input.use_keys_of(mobility)


## Changes what the player can do, what they carry and which keys do it.
func set_class(mobility: MobilityClass) -> void:
	_use_tuning_of(mobility)
	# The two kinds of grapple pull in different ways, so neither can take over.
	var lets_go := (not mobility.grapple
			or mobility.fast_harpoon != abilities.mobility.fast_harpoon
			or mobility.free_moves != abilities.mobility.free_moves)
	abilities.mobility = mobility
	if not mobility.satchels:
		abilities.data.satchel_stage = Satchel.Stage.NONE
		abilities.data.hops_left = 0
	if lets_go:
		abilities.data.harpoon = AbilityData.Harpoon.STOWED
	weapons.allow_kits(mobility)
	input.use_keys_of(mobility)


func _class_of(loadout: int) -> MobilityClass:
	if slow_pace:
		return build.slow_mobility()
	var own: MobilityClass = build.mobility() if loadout == Classes.AVATAR else Classes.LOADOUTS[loadout].with_kits(build.kits)
	if _issued < 0:
		return own
	var made := own.duplicate() as MobilityClass
	var given: Array[int] = [_issued]
	if _issued != WeaponHolder.Kit.SWORD:
		given.append(WeaponHolder.Kit.SWORD)
	made.kits = given
	made.only_kits = true
	return made


## The match decides the weapon: full and right into the hands, with the katana
## as the second. What the player picked waits until -1 gives it back.
func issue(kit: int) -> void:
	if weapons.data.issued_kit == kit:
		return
	weapons.data.issued_kit = kit
	_issued = kit
	set_class(_class_of(_loadout))
	# The view must not jump in the middle of a fight.
	var recoil := weapons.data.recoil
	var kept := weapons.data.recoil_kept
	weapons.fill_guns()
	weapons.data.recoil = recoil
	weapons.data.recoil_kept = kept
	weapons.data.cooling_ticks.fill(0)
	weapons.start_with_first()


## Takes over a build and the weapons picked with it, at once. In a game with
## others the host must hear about it too, see NetMatch.
func use_build(new_build: AvatarBuild) -> void:
	if not may_change_build:
		if _waiting_build and new_build.kits == build.kits:
			new_build.kits = _waiting_build.kits
		_waiting_build = new_build
		return
	var other_weapons := new_build.kits != build.kits
	build = new_build
	weapons.set_recoil(build.recoil)
	weapons.pen.butterfly = build.butterfly
	if _loadout != 0 and (other_weapons or _loadout == Classes.AVATAR):
		set_class(_class_of(_loadout))
	if _loadout != 0 and other_weapons and _issued < 0:
		weapons.fill_guns()
		weapons.start_with_first()
	build_changed.emit()


func set_slow_pace(on: bool) -> void:
	if slow_pace == on:
		return
	slow_pace = on
	health.siphon_share = 0.0 if on else player_tuning.siphon_share
	set_class(_class_of(_loadout))


func is_avatar() -> bool:
	return _loadout == Classes.AVATAR


## Puts the build's numbers in place, or the plain ones back.
func _use_tuning_of(mobility: MobilityClass) -> void:
	if not mobility.free_moves and not _tuned:
		return
	if not _tuned:
		_plain = {&"movement": motor.tuning, &"sword_movement": abilities.sword_tuning, &"gun_movement": abilities.gun_tuning,
				&"blast_movement": abilities.blast_tuning, &"updraft": abilities.updraft_tuning, &"avatar": abilities.avatar_tuning}
	_tuned = mobility.free_moves
	var use := _plain.duplicate()
	if _tuned:
		for file: StringName in use:
			use[file] = build.tuned(file, _plain[file])
	if mobility.slow_pace:
		use[&"movement"] = SLOW_MOVEMENT.duplicate()
	if _tuned:
		_add_match_shares(use)
	motor.set_tuning(use[&"movement"])
	abilities.sword_tuning = use[&"sword_movement"]
	abilities.gun_tuning = use[&"gun_movement"]
	abilities.blast_tuning = use[&"blast_movement"]
	abilities.updraft_tuning = use[&"updraft"]
	abilities.avatar_tuning = use[&"avatar"]
	abilities.data.fuel = minf(abilities.data.fuel, abilities.gun_tuning.fuel_time)
	abilities.data.satchel_charges = mini(abilities.data.satchel_charges, abilities.blast_tuning.satchel_charges)


## Only for copies, never for the tuning files themselves.
func _add_match_shares(use: Dictionary[StringName, Resource]) -> void:
	var movement := use[&"movement"] as MovementTuning
	movement.run_speed *= match_tuning.run_share
	movement.crouch_speed *= match_tuning.run_share
	# Or nobody could slide or hop any more when everyone is slow.
	movement.slide_min_start_speed *= minf(1.0, match_tuning.run_share)
	movement.bunny_hop_min_speed *= minf(1.0, match_tuning.run_share)
	movement.jump_height *= match_tuning.jump_share
	movement.gravity *= match_tuning.gravity_share
	for part: Array in [[&"sword_movement", &"dash_cooldown"], [&"sword_movement", &"grapple_cooldown"], [&"gun_movement", &"blink_cooldown"],
			[&"updraft", &"updraft_cooldown"], [&"updraft", &"grapple_cooldown"], [&"blast_movement", &"satchel_recharge"]]:
		use[part[0]].set(part[1], use[part[0]].get(part[1]) * match_tuning.recharge_share)


## Call around putting plain tuning in place, so a build is made from it again.
func before_new_tuning() -> void:
	if _tuned:
		_use_tuning_of(Classes.LOADOUTS[0])


func after_new_tuning() -> void:
	if _loadout == Classes.AVATAR:
		_use_tuning_of(abilities.mobility)


func set_tuning(movement: MovementTuning, player: PlayerTuning,
		rifle: RifleTuning, sword: SwordTuning, sword_movement: SwordMovementTuning,
		gun_movement: GunMovementTuning, bow: BowTuning, launcher: LauncherTuning) -> void:
	player_tuning = player
	motor.set_tuning(movement)
	stamina.setup(player)
	weapons.set_tuning(rifle, sword, bow, launcher, player)
	abilities.set_tuning(sword_movement, gun_movement)
	health.reset(player.max_health)
	health.siphon_share = player.siphon_share
