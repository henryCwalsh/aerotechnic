class_name AvatarBuild
extends RefCounted
## What one player put together: which weapons and moves
## they have, and their own numbers for them. Everything the buy screen and the dev tools show comes
## from the two lists below, so a new switch or slider is one more line here.
## The order is sent over the network; raise Net.PROTOCOL when changing it.

const FILE: String = "user://avatar.cfg"
## The group of the moves that take up a slot. All other moves are passive: any
## number of them can be on. The heal is not in here, because everyone has it.
const ABILITY: String = "Abilities"
## The keys for abilities. How many a player can have is up to AbilityShop.
const SLOTS: int = 4
const SLOTS_KEY: String = "abilities"
## Saved with each build. Numbers from before this version that are in RENEWED
## are not taken over, because the game changed what they start with.
const VERSION_KEY: String = "version"
const VERSION: int = 2
## The version that renewed those, and the one that changed which passive moves
## are on. The second only counts for what was used last, not for saved builds.
const RENEWED_IN: int = 1
const PASSIVES_IN: int = 2
const RENEWED: Array[StringName] = [&"updraft_cooldown", &"dash_cooldown", &"grapple_cooldown", &"satchel_charges", &"satchel_recharge"]

## The passive moves that are on for a new player. The rest is in the dev tools.
const USUAL: Array[StringName] = [&"air_strafe", &"power_slide", &"slide_jump", &"bunny_hop", &"auto_hop"]

## MobilityClass property, group, label and what it does.
const SWITCHES: Array[Array] = [
	[&"gun", "Weapons", "Rifle", "Steady at medium range"],
	[&"sword", "Weapons", "Katana", "Slash, block, stab, and cut people you dash through"],
	[&"bow", "Weapons", "Bow", "Hold to draw. Two full shots kill"],
	[&"launcher", "Weapons", "Grenade launcher", "Bouncing grenades"],
	[&"shotgun", "Weapons", "Shotgun", "With the Flint-Knock on the block key"],
	[&"sniper", "Weapons", "Sniper rifle", "One hit, one kill"],
	[&"dash", ABILITY, "Dash", "A quick burst any way, through people"],
	[&"grapple", ABILITY, "Grapple", "Pulls you to what it hits"],
	[&"updraft", ABILITY, "Updraft", "Launches you up, once more in the air"],
	[&"satchels", ABILITY, "Satchels", "Throw, then blow yourself sky high"],
	[&"blink", ABILITY, "Blink", "Teleport a short way"],
	[&"ground_pound", ABILITY, "Ground pound", "Slam down. Then jump to bounce, or crouch to slide"],
	[&"glide", "In the air", "Glide", "Hold jump to glide. Look down to dive"],
	[&"hover", "In the air", "Hover", "Press and hold jump in the air"],
	[&"air_jump", "In the air", "Double jump", "Jump again in the air"],
	[&"air_strafe", "In the air", "Air strafe", "Turn the way you strafe to gain speed"],
	[&"charge_jump", "Jumping", "Charged jump", "Crouch still, then jump"],
	[&"bunny_hop", "Jumping", "Bunny hop", "Jump just as you land to gain speed"],
	[&"auto_hop", "Jumping", "Auto hop", "Hold jump and every hop is perfect"],
	[&"wall_run", "Walls", "Wall run", "Run along walls"],
	[&"wall_kick", "Walls", "Wall kick", "Hit a wall fast to kick off it"],
	[&"wall_climb", "Walls", "Wall climb", "Hold jump against a wall to run up it"],
	[&"power_slide", "Ground", "Power slide", "Slides after a dash or launch go further"],
	[&"slide_jump", "Ground", "Slide jump", "Jump out of a slide to leap forward"],
	[&"fast_harpoon", "Better abilities", "Harpoon grapple", "Longer, and faster with every hook"],
	[&"blink_any_way", "Better abilities", "Blink where you move", "Any way, not only straight back"],
]

## Tuning file, property, group, label, smallest, biggest, step, start value.
const SLIDERS: Array[Array] = [
	[&"movement", &"bunny_hop_gain", "Bunny hop", "Speed per hop", 0.0, 4.0, 0.1, 1.0],
	[&"avatar", &"hop_chain_gain", "Bunny hop", "Extra per hop in a row", 0.0, 1.0, 0.05, 0.15],
	[&"avatar", &"hop_chain_most", "Bunny hop", "Hops until that stops growing", 0.0, 30.0, 1.0, 8.0],
	[&"movement", &"bunny_hop_speed_cap", "Bunny hop", "Top speed from hops", 8.0, 50.0, 0.5, 22.0],
	[&"movement", &"bunny_hop_min_speed", "Bunny hop", "Slowest speed that hops", 0.0, 12.0, 0.5, 6.0],
	[&"movement", &"bunny_hop_early_time", "Bunny hop", "Early press allowed", 0.0, 0.4, 0.01, 0.12],
	[&"movement", &"bunny_hop_late_time", "Bunny hop", "Late press allowed", 0.0, 0.4, 0.01, 0.1],
	[&"avatar", &"hop_turn", "Bunny hop", "Turning on each hop", 0.0, 1.0, 0.05, 0.35],
	[&"avatar", &"air_strafe_acceleration", "Bunny hop", "Air strafe strength", 5.0, 200.0, 5.0, 60.0],
	[&"avatar", &"air_strafe_width", "Bunny hop", "Air strafe gain per turn", 0.4, 5.0, 0.1, 1.6],
	[&"avatar", &"air_strafe_speed_cap", "Bunny hop", "Top speed from strafing", 8.0, 60.0, 1.0, 26.0],
	[&"blast_movement", &"hop_count", "Bunny hop", "Boosted hops after a satchel or wall kick", 0.0, 10.0, 1.0, 1.0],
	[&"blast_movement", &"hop_speed_multiplier", "Bunny hop", "How much those multiply speed", 1.0, 2.0, 0.05, 1.2],
	[&"updraft", &"grapple_hops", "Bunny hop", "Boosted hops after a grapple", 0.0, 10.0, 1.0, 1.0],

	[&"movement", &"run_speed", "Running", "Run speed", 4.0, 16.0, 0.5, 8.0],
	[&"movement", &"crouch_speed", "Running", "Crouch speed", 1.0, 12.0, 0.5, 3.5],
	[&"movement", &"ground_acceleration", "Running", "Grip", 10.0, 200.0, 5.0, 80.0],
	[&"movement", &"overspeed_deceleration", "Running", "How fast extra speed fades", 0.0, 30.0, 0.5, 5.0],

	[&"movement", &"slide_boost", "Sliding", "Slide boost", 0.0, 10.0, 0.5, 3.0],
	[&"movement", &"slide_friction", "Sliding", "Slide friction", 0.0, 15.0, 0.5, 5.0],
	[&"movement", &"slide_max_speed", "Sliding", "Top speed downhill", 10.0, 50.0, 1.0, 26.0],
	[&"movement", &"slide_boost_cooldown", "Sliding", "Boost recharge", 0.0, 5.0, 0.1, 1.0],
	[&"movement", &"slide_steer_degrees_per_second", "Sliding", "Slide steering", 0.0, 360.0, 10.0, 120.0],
	[&"avatar", &"power_slide_boost", "Sliding", "Power slide boost", 0.0, 15.0, 0.5, 4.0],
	[&"avatar", &"power_slide_speed_cap", "Sliding", "Power slide top speed", 8.0, 40.0, 1.0, 17.0],
	[&"avatar", &"power_slide_friction", "Sliding", "Power slide friction", 0.0, 1.0, 0.05, 0.7],
	[&"avatar", &"slide_jump_boost", "Sliding", "Slide jump boost", 0.0, 10.0, 0.5, 2.5],
	[&"avatar", &"slide_jump_speed_cap", "Sliding", "Slide jump top speed", 8.0, 40.0, 1.0, 20.0],
	[&"avatar", &"slide_jump_height", "Sliding", "Slide jump height", 0.5, 5.0, 0.1, 1.6],

	[&"movement", &"jump_height", "Jumping", "Jump height", 0.5, 6.0, 0.1, 1.2],
	[&"movement", &"gravity", "Jumping", "Gravity", 6.0, 45.0, 1.0, 22.0],
	[&"movement", &"air_acceleration", "Jumping", "Air control", 0.0, 120.0, 5.0, 40.0],
	[&"movement", &"air_turn_degrees_per_second", "Jumping", "Turning in the air at speed", 0.0, 720.0, 10.0, 210.0],
	[&"movement", &"coyote_time", "Jumping", "Late jump off a ledge", 0.0, 0.4, 0.01, 0.1],
	[&"avatar", &"air_jump_count", "Jumping", "Jumps in the air", 1.0, 5.0, 1.0, 1.0],
	[&"avatar", &"air_jump_height", "Jumping", "Air jump height", 0.5, 6.0, 0.1, 1.6],
	[&"avatar", &"air_jump_turn", "Jumping", "Turning on an air jump", 0.0, 1.0, 0.05, 0.6],
	[&"avatar", &"charge_jump_time", "Jumping", "Time to charge a jump", 0.1, 2.0, 0.1, 0.7],
	[&"avatar", &"charge_jump_height", "Jumping", "Charged jump height", 2.0, 20.0, 0.5, 6.0],

	[&"avatar", &"pound_speed", "Ground pound", "Fall speed", 20.0, 80.0, 2.0, 42.0],
	[&"avatar", &"pound_windup", "Ground pound", "Hang time", 0.0, 0.5, 0.05, 0.1],
	[&"avatar", &"pound_radius", "Ground pound", "Blast size", 1.0, 8.0, 0.5, 5.0],
	[&"avatar", &"pound_damage", "Ground pound", "Damage in ticks", 0.0, 3.0, 0.5, 2.0],
	[&"avatar", &"pound_lift", "Ground pound", "Throws people up", 0.0, 16.0, 1.0, 8.0],
	[&"avatar", &"pound_bounce", "Ground pound", "Bounce", 0.0, 1.5, 0.05, 0.6],
	[&"avatar", &"pound_bounce_most", "Ground pound", "Highest bounce", 2.0, 25.0, 1.0, 9.0],
	[&"avatar", &"pound_slide_speed", "Ground pound", "Slide out speed", 8.0, 40.0, 1.0, 19.0],

	[&"avatar", &"glide_fall_speed", "In the air", "Glide fall speed", 0.5, 8.0, 0.1, 2.2],
	[&"avatar", &"glide_speed", "In the air", "Glide speed", 4.0, 25.0, 0.5, 12.0],
	[&"avatar", &"glide_dive_speed", "In the air", "Dive top speed", 12.0, 50.0, 1.0, 28.0],
	[&"avatar", &"glide_turn_degrees_per_second", "In the air", "Glide steering", 30.0, 360.0, 10.0, 140.0],
	[&"gun_movement", &"fuel_time", "In the air", "Hover fuel", 0.2, 8.0, 0.1, 1.6],
	[&"gun_movement", &"hover_rise_speed", "In the air", "Hover climb speed", 0.0, 10.0, 0.1, 1.9],
	[&"updraft", &"updraft_height", "In the air", "Updraft height", 2.0, 25.0, 0.5, 8.0],
	[&"updraft", &"updraft_cooldown", "In the air", "Updraft recharge", 0.2, 15.0, 0.1, 2.0],
	[&"avatar", &"updraft_carry", "In the air", "Speed kept in an updraft", 0.0, 1.0, 0.05, 1.0],

	[&"sword_movement", &"dash_speed", "Dash and blink", "Dash speed", 10.0, 50.0, 1.0, 22.0],
	[&"sword_movement", &"dash_time", "Dash and blink", "Dash length", 0.1, 0.8, 0.05, 0.25],
	[&"sword_movement", &"dash_cooldown", "Dash and blink", "Dash recharge", 0.2, 10.0, 0.05, 2.25],
	[&"sword_movement", &"dash_exit_speed", "Dash and blink", "Speed after a dash", 4.0, 30.0, 0.5, 13.0],
	[&"gun_movement", &"blink_distance", "Dash and blink", "Blink distance", 2.0, 15.0, 0.5, 7.0],
	[&"gun_movement", &"blink_cooldown", "Dash and blink", "Blink recharge", 0.2, 15.0, 0.1, 2.0],

	[&"sword_movement", &"wall_run_speed", "Walls", "Wall run speed", 5.0, 30.0, 0.5, 12.0],
	[&"sword_movement", &"wall_run_time", "Walls", "Wall run length", 0.3, 6.0, 0.1, 1.8],
	[&"sword_movement", &"wall_run_gravity", "Walls", "Wall run sinking", 0.0, 1.0, 0.02, 0.12],
	[&"sword_movement", &"wall_jump_push", "Walls", "Jump off a wall run", 0.0, 20.0, 0.5, 7.0],
	[&"blast_movement", &"kick_count", "Walls", "Wall kicks before landing", 1.0, 10.0, 1.0, 2.0],
	[&"blast_movement", &"kick_speed_multiplier", "Walls", "Wall kick speed", 1.0, 2.0, 0.05, 1.1],
	[&"blast_movement", &"kick_up", "Walls", "Wall kick height", 0.0, 15.0, 0.5, 6.5],
	[&"avatar", &"wall_climb_time", "Walls", "Wall climb length", 0.2, 4.0, 0.1, 0.8],
	[&"avatar", &"wall_climb_speed", "Walls", "Wall climb speed", 3.0, 20.0, 0.5, 7.5],
	[&"avatar", &"wall_climb_jump_push", "Walls", "Jump off a wall climb", 0.0, 20.0, 0.5, 8.0],

	[&"updraft", &"grapple_range", "Grapple and satchel", "Harpoon range", 10.0, 60.0, 1.0, 33.0],
	[&"updraft", &"speed_gain", "Grapple and satchel", "Speed gained per hook", 0.0, 15.0, 0.5, 5.0],
	[&"updraft", &"pull_speed_max", "Grapple and satchel", "Harpoon top speed", 24.0, 60.0, 1.0, 40.0],
	[&"updraft", &"grapple_cooldown", "Grapple and satchel", "Harpoon recharge", 5.0, 20.0, 0.1, 5.0],
	[&"updraft", &"aim_help", "Grapple and satchel", "Harpoon aim help", 0.0, 20.0, 1.0, 12.0],
	[&"sword_movement", &"grapple_range", "Grapple and satchel", "Katana grapple range", 10.0, 60.0, 1.0, 22.0],
	[&"sword_movement", &"grapple_cooldown", "Grapple and satchel", "Katana grapple recharge", 5.0, 20.0, 0.1, 5.0],
	[&"blast_movement", &"satchel_charges", "Grapple and satchel", "Satchels", 1.0, 2.0, 1.0, 2.0],
	[&"blast_movement", &"satchel_recharge", "Grapple and satchel", "Satchel recharge", 0.2, 15.0, 0.1, 4.0],
	[&"blast_movement", &"launch_up", "Grapple and satchel", "Blast throws up", 0.0, 30.0, 0.2, 11.6],
	[&"blast_movement", &"launch_away", "Grapple and satchel", "Blast throws away", 0.0, 30.0, 0.1, 6.3],
	[&"blast_movement", &"blast_speed_cap", "Grapple and satchel", "Top speed from blasts and kicks", 15.0, 50.0, 1.0, 24.0],
]

static var _test_settings: ConfigFile = ConfigFile.new()

## The ability in each slot, or "" for an empty one. Only for the order on the
## screen: what works is in switches. See limit().
var slots: Array[StringName] = [&"", &"", &"", &""]
## Property to on or off, for every line in SWITCHES. A new build has them all
## on, which is more than a player may have.
var switches: Dictionary[StringName, bool] = {}
## "file/property" to number, for every line in SLIDERS.
var numbers: Dictionary[StringName, float] = {}
## The two weapons from the loadout screen. They win over the weapons in
## switches, which only count when this is empty. Kept by Loadouts.
var kits: Array[int] = []
## The third weapon is the butterfly knife and not the plain pen. Follows
## GameSettings.PEN_STYLE, and is only in here so that the others see it too.
var butterfly: bool = false
## How hard each gun kicks, 1 is as it was made. In the order of
## WeaponHolder.GUNS. Follows GameSettings.RECOIL, and is in here because the
## host works out the same shots.
var recoil: PackedFloat32Array = []


func _init() -> void:
	recoil.resize(WeaponHolder.GUNS.size())
	recoil.fill(1.0)
	var start: MobilityClass = Classes.LOADOUTS[Classes.AVATAR]
	for line: Array in SWITCHES:
		switches[line[0]] = start.get(line[0])
	for line: Array in SLIDERS:
		set_number(line, line[7])  # Rounded like everyone else will see it.


static func key_of(line: Array) -> StringName:
	return StringName("%s/%s" % [line[0], line[1]])


## What a new player begins with: the usual passive moves, and nothing that is for sale.
static func starting() -> AvatarBuild:
	var build := AvatarBuild.new()
	build.reset_passives()
	AbilityShop.clear(build)
	return build


## The moves that are not weapons and not for sale.
static func passives() -> Array[StringName]:
	var list: Array[StringName] = []
	for line: Array in SWITCHES:
		if line[1] not in ["Weapons", ABILITY, "Walls"]:
			list.append(line[0])
	return list


func reset_passives() -> void:
	for one: StringName in passives():
		switches[one] = one in USUAL


func copy() -> AvatarBuild:
	var other := AvatarBuild.new()
	other.switches = switches.duplicate()
	other.numbers = numbers.duplicate()
	other.kits = kits.duplicate()
	other.butterfly = butterfly
	other.recoil = recoil.duplicate()
	other.slots = slots.duplicate()
	return other


static func abilities() -> Array[StringName]:
	var list: Array[StringName] = []
	for line: Array in SWITCHES:
		if line[1] == ABILITY:
			list.append(line[0])
	return list


## Puts every ability that is on in a slot, and switches off what does not fit.
func limit() -> void:
	for i: int in SLOTS:
		if not switches.get(slots[i], false) or slots.find(slots[i]) < i:
			slots[i] = &""
	for ability: StringName in abilities():
		if switches[ability] and not slots.has(ability):
			var free := slots.find(&"")
			if free < 0:
				switches[ability] = false
			else:
				slots[free] = ability


## Exactly these abilities, in this order. Anything else in the list is left out.
func set_slots(wanted: Array) -> void:
	slots.fill(&"")
	for i: int in mini(SLOTS, wanted.size()):
		if wanted[i] is StringName and abilities().has(wanted[i]) and not slots.has(wanted[i]):
			slots[i] = wanted[i]
	for one: StringName in abilities():
		switches[one] = slots.has(one)


## Puts an ability in a slot. One that is in another slot changes places, and
## one that is already there is taken out.
func pick(slot: int, ability: StringName) -> void:
	var before := slots.find(ability)
	if before == slot:
		slots[slot] = &""
	else:
		if before >= 0:
			slots[before] = slots[slot]
		slots[slot] = ability
	for one: StringName in abilities():
		switches[one] = slots.has(one)


## The abilities that are on, by slot.
func picked() -> Array[StringName]:
	var list: Array[StringName] = []
	for ability: StringName in slots + abilities():
		if switches.get(ability, false) and not list.has(ability):
			list.append(ability)
	return list


## Whether something from the network can be a build at all.
static func is_wire(wire: Variant) -> bool:
	return wire is PackedFloat32Array and (wire as PackedFloat32Array).size() == _wire_size()


static func _wire_size() -> int:
	return SWITCHES.size() + SLIDERS.size() + Loadouts.COUNT + 1 + WeaponHolder.GUNS.size()


func is_same(other: AvatarBuild) -> bool:
	return to_wire() == other.to_wire()


## What the player can do with this build.
func mobility() -> MobilityClass:
	var made := Classes.LOADOUTS[Classes.AVATAR].duplicate() as MobilityClass
	for property: StringName in switches:
		made.set(property, switches[property])
	made.kits = kits.duplicate()
	return made


## The same weapons at the pace of Bomb defusal, without any of the moves.
func slow_mobility() -> MobilityClass:
	var made := mobility()
	for line: Array in SWITCHES:
		if line[1] != "Weapons":
			made.set(line[0], false)
	made.slow_pace = true
	return made


## A copy of one tuning file with this build's numbers in it.
func tuned(file: StringName, plain: Resource) -> Resource:
	var made := plain.duplicate()
	for line: Array in SLIDERS:
		if line[0] == file:
			var number := numbers[key_of(line)]
			made.set(line[1], roundi(number) if made.get(line[1]) is int else number)
	return made


## Everything in the order of the lists: 1 or 0 for switches, then the numbers,
## then the weapons, the look of the pen and the recoil.
func to_wire() -> PackedFloat32Array:
	var wire := PackedFloat32Array()
	for line: Array in SWITCHES:
		wire.append(1.0 if switches[line[0]] else 0.0)
	for line: Array in SLIDERS:
		wire.append(numbers[key_of(line)])
	for i: int in Loadouts.COUNT:
		wire.append(kits[i] if i < kits.size() else -1)
	wire.append(1.0 if butterfly else 0.0)
	wire.append_array(recoil)
	return wire


## Nothing in it is trusted: numbers are kept within their sliders, and nobody
## gets more abilities than there are slots.
static func from_wire(wire: PackedFloat32Array) -> AvatarBuild:
	var build := AvatarBuild.new()
	if wire.size() != _wire_size():
		return starting()
	for i: int in SWITCHES.size():
		build.switches[SWITCHES[i][0]] = wire[i] > 0.5
	for i: int in SLIDERS.size():
		build.set_number(SLIDERS[i], wire[SWITCHES.size() + i])
	var picked: Array[int] = []
	var at := SWITCHES.size() + SLIDERS.size()
	for number: float in wire.slice(at, at + Loadouts.COUNT):
		picked.append(int(number) if is_finite(number) else -1)
	if Loadouts.is_valid(picked):
		build.kits = picked
	at += Loadouts.COUNT
	build.butterfly = wire[at] > 0.5
	for i: int in build.recoil.size():
		var share := wire[at + 1 + i]
		if is_finite(share):
			build.recoil[i] = clampf(share, 0.0, GameSettings.MOST_RECOIL / 100.0)
	build.limit()
	return build


func set_number(line: Array, number: float) -> void:
	if is_finite(number):
		# The network carries 32 bits, so everybody rounds the same way.
		var rounded := PackedFloat32Array([clampf(number, line[4], line[5])])
		numbers[key_of(line)] = rounded[0]


## Saved by name, so builds survive new lines in the lists.
func save_to(config: ConfigFile, section: String) -> void:
	for property: StringName in switches:
		config.set_value(section, property, switches[property])
	for key: StringName in numbers:
		config.set_value(section, key, numbers[key])
	config.set_value(section, SLOTS_KEY, slots)
	config.set_value(section, VERSION_KEY, VERSION)


static func load_from(config: ConfigFile, section: String) -> AvatarBuild:
	var build := starting()
	for line: Array in SWITCHES:
		var usual: bool = build.switches[line[0]]
		if line[0] == &"shotgun":
			# Builds from when there was only one shotgun.
			usual = config.get_value(section, "second_shotgun", usual) == true
		var saved: Variant = config.get_value(section, line[0], usual)
		if saved is bool:
			build.switches[line[0]] = saved
	var is_old := _version(config, section) < RENEWED_IN
	for line: Array in SLIDERS:
		if is_old and line[1] in RENEWED:
			continue
		var saved: Variant = config.get_value(section, key_of(line), line[7])
		if line[1] == &"pound_damage" and (saved is float or saved is int) and saved > line[5]:
			# Builds from when health was out of 100.
			saved = snappedf(saved / 20.0, line[6])
		if saved is float or saved is int:
			build.set_number(line, saved)
	var order: Variant = config.get_value(section, SLOTS_KEY, [])
	# Nobody gets abilities they did not pick, also not from before there were slots.
	build.set_slots(order if order is Array else [])
	return build


static func _version(config: ConfigFile, section: String) -> int:
	var version: Variant = config.get_value(section, VERSION_KEY, 0)
	return version if version is int else 0


## What this computer's player used last, but without anything that is for sale:
## that is bought anew every game.
static func load_saved() -> AvatarBuild:
	var build := load_from(settings(), "build")
	if _version(settings(), "build") < PASSIVES_IN:
		build.reset_passives()
	AbilityShop.clear(build)
	return build


func save() -> void:
	save_as("build")


## Also used for the saved builds of the buy screen.
func save_as(section: String) -> void:
	var config := settings()  # Keeps the other builds and the keys.
	save_to(config, section)
	write_settings(config)


static func has_saved(section: String = "build") -> bool:
	return settings().has_section(section)


## Everything kept on this computer: builds, keys and the speedometer.
## Automatic tests neither read nor change it.
static func settings() -> ConfigFile:
	if is_test():
		return _test_settings
	var config := ConfigFile.new()
	config.load(FILE)
	return config


static func write_settings(config: ConfigFile) -> void:
	if not is_test():
		config.save(FILE)


static func is_test() -> bool:
	return DisplayServer.get_name() == "headless" or "-s" in OS.get_cmdline_args()  # Scripts that take pictures too.
