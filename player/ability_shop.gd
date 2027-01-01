class_name AbilityShop
## What players buy during a match and what it costs. The first ability and the
## wall move are free, everything after that costs points, which come from kills
## and goals. What someone has left is worked out from what they earned and what
## they own, so giving something back returns its price.
## The host checks every build with fit(). Keep Net out of here, see its users.

const KILL: int = 100
const GOAL: int = 200
const PRICE: int = 200
## What someone "earned" where the host unlocked everything: nothing costs
## anything, and only the keys limit how much they have.
const UNLOCKED: int = -1
## How many abilities someone can have at a time. The wall move is not one.
const MOST: int = 3
## Each has a key of its own: the place in this list is its slot.
const ABILITIES: Array[StringName] = [&"satchels", &"grapple", &"updraft", &"dash"]
## Only where everything is unlocked. They take any key that is free.
const EXTRAS: Array[StringName] = [&"blink", &"ground_pound"]
## The wall moves. Nobody has both, and they are not on the ability bar.
const WALLS: Array[StringName] = [&"wall_run", &"wall_kick"]
## Name, one line about it, and its icon in AbilityBar.
const ABOUT: Dictionary[StringName, Array] = {
	&"satchels": ["Satchel", "Throw, then blow yourself sky high", "Satchel"],
	&"grapple": ["Grapple", "Pulls you to what it hits", "Grapple"],
	&"updraft": ["Updraft", "Launches you up, once more in the air", "Updraft"],
	&"dash": ["Dash", "A quick burst any way, through people", "Dash"],
	&"blink": ["Blink", "Teleport a short way", "Blink"],
	&"ground_pound": ["Ground pound", "Slam down, then jump to bounce", "Pound"],
	&"wall_run": ["Wall run", "Run along walls and up them", "Wall run"],
	&"wall_kick": ["Wall kick", "Hit a wall fast to kick off it", "Wall kick"],
}


## What everyone has in this mode without buying it. Not for sale then, but it
## counts as one of the three. Net sets it.
static var given: Array[StringName] = []


## What they bought.
static func owned(build: AvatarBuild) -> Array[StringName]:
	return ABILITIES.filter(func(one: StringName) -> bool: return build.switches[one] and one not in given)


## What the cards may offer.
static func is_for_sale(what: StringName, earned: int) -> bool:
	return what not in given and (earned == UNLOCKED or what not in EXTRAS)


## Puts what everyone has on its own key. Whatever was there moves to a free one.
static func give(build: AvatarBuild) -> void:
	for one: StringName in given:
		var slot := ABILITIES.find(one)
		var before := build.slots[slot]
		if before == one and build.switches[one]:
			continue
		if before and not build.slots.has(one) and build.slots.has(&""):
			build.slots[build.slots.find(&"")] = before
			build.slots[slot] = &""
		build.pick(slot, one)


static func has(build: AvatarBuild, what: StringName) -> bool:
	return build.switches[what]


static func spent(build: AvatarBuild) -> int:
	return maxi(0, owned(build).size() - 1) * PRICE


static func left(build: AvatarBuild, earned: int) -> int:
	return earned - spent(build)


## What it costs right now.
static func price(build: AvatarBuild, what: StringName, earned: int) -> int:
	return 0 if earned == UNLOCKED or what in WALLS or owned(build).is_empty() else PRICE


## Why this can't be bought now, or "" if it can.
static func refusal(build: AvatarBuild, what: StringName, earned: int) -> String:
	if earned == UNLOCKED:
		return "You have four keys for abilities. Give one back first." if what not in WALLS and build.picked().size() >= AvatarBuild.SLOTS else ""
	if what in ABILITIES and owned(build).size() >= MOST - given.size():
		return "Three is the most. Give one back first."
	var missing := price(build, what, earned) - left(build, earned)
	return "You need %d more points." % missing if missing > 0 else ""


## Whether there is anything new to get.
static func can_buy(build: AvatarBuild, earned: int) -> bool:
	if WALLS.all(func(one: StringName) -> bool: return not has(build, one)):
		return true
	return ABILITIES.any(func(one: StringName) -> bool: return one not in given and not has(build, one) and refusal(build, one, earned).is_empty())


## Buys it, or gives it back if they have it. Returns why not, or "".
static func trade(build: AvatarBuild, what: StringName, earned: int) -> String:
	if what in given:
		return ""
	if earned == UNLOCKED:
		return _trade_unlocked(build, what)
	if has(build, what):
		_put(build, what, false)
		return ""
	var why := refusal(build, what, earned)
	if why.is_empty():
		if what in WALLS:
			for other: StringName in WALLS:
				_put(build, other, false)
		_put(build, what, true)
	return why


static func _trade_unlocked(build: AvatarBuild, what: StringName) -> String:
	var on := not has(build, what)
	var why := refusal(build, what, UNLOCKED) if on else ""
	if what in WALLS:
		build.switches[what] = on
		if what == &"wall_run":
			build.switches[&"wall_climb"] = on
	elif not on:
		build.pick(build.slots.find(what), what)  # Takes it out again.
	elif why.is_empty():
		var own := ABILITIES.find(what)
		build.pick(own if own >= 0 and build.slots[own] == &"" else build.slots.find(&""), what)
	return why


static func _put(build: AvatarBuild, what: StringName, on: bool) -> void:
	build.switches[what] = on
	if what == &"wall_run":
		build.switches[&"wall_climb"] = on
	_place(build)


## Every ability in its own slot.
static func _place(build: AvatarBuild) -> void:
	var slots: Array = []
	for one: StringName in ABILITIES:
		slots.append(one if build.switches[one] else &"")
	build.set_slots(slots)


## Takes away everything that is for sale.
static func clear(build: AvatarBuild) -> void:
	for one: StringName in WALLS:
		build.switches[one] = false
	build.switches[&"wall_climb"] = false
	build.set_slots([])
	give(build)


## Takes away what this player can't have, and adds what everyone has.
static func fit(build: AvatarBuild, earned: int) -> AvatarBuild:
	give(build)
	if earned == UNLOCKED:
		return build
	var most := mini(MOST - given.size(), 1 + maxi(0, earned) / PRICE)
	var have := owned(build)
	for i: int in range(most, have.size()):
		build.switches[have[i]] = false
	var runs := build.switches[&"wall_run"]
	build.switches[&"wall_climb"] = runs
	if runs:
		build.switches[&"wall_kick"] = false
	_place(build)
	return build
