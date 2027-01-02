class_name HealthComponent
extends Node
## Health for anything that can be shot. Must be a direct child named "Health"
## of the physics body, so attacks can find it.
## Counted in ticks, the pieces of the health bar. Every hit takes whole or half
## ticks, however the damage was worked out. Only the dagger has finer steps.

signal damaged(amount: float)
signal died
## Caught fire or stopped burning, on every computer. burn_ticks says how long
## it still lasts.
signal burn_changed(is_burning: bool)

## The smallest step.
const STEP: float = 0.5

var maximum: float = 5.0
var current: float = 5.0
## Set for players, whose sword can block bullets. Null for dummies.
var guard: WeaponHolder
## False when another computer decides what hurts, as in a joined game.
var authority: bool = true
## Players of the same team cannot hurt each other. 0 is no team.
var team: int = 0
## A kill fills this up to that share. 0 for dummies, who get nothing.
var siphon_share: float = 0.0
## Ticks of burning left. The host counts them down, others hear of it.
var burn_ticks: int = 0
## Until it hurts again, and how long that takes each time.
var _burn_wait: int = 0
var _burn_every: int = 1
## Who set this one on fire last. May be dead or gone by now, see burner().
var _burner: Variant = null

## Whose attack is being worked out right now. Null when playing alone.
static var acting: HealthComponent
## Who sent back the bullet that is flying now, if a sword blocked it.
static var returning: HealthComponent
## What hurts right now if it is not the weapon in the attacker's hands: "bow",
## "launcher", "satchel", "pound", "bludger", "shuriken", "dagger" or "grimoire" for
## burning.
static var cause: StringName = &""
## True while a katana itself cuts, and not something it sent back.
static var blade: bool = false
## True while the bullet of a sniper rifle flies that was fired before its scope was up.
static var no_scope: bool = false
## What this one died of last: one of those, or a weapon by its name in
## WeaponHolder.Kit in small letters. Empty for a fall.
var killed_with: StringName = &""
var killed_by_head: bool = false
var killed_by_blade: bool = false
var killed_by_no_scope: bool = false
## Where the bullet that killed came from and where it hit, for the KillCamera.
## Empty for anything else, and for weapons whose kills it does not show.
var killed_by_bullet: PackedVector3Array = []
var died_at: Vector3
## The bullet that is being worked out right now, the same way. See Hitscan.
static var bullet: PackedVector3Array = []
## Everyone who died since take_deaths(), as [killer or null, victim]. For
## playing alone; in a game with others the host tells.
static var _deaths: Array[Array] = []
## Harm done to others since take_hits(), as [attacker, victim, amount, headshot].
static var _hits: Array[Array] = []
const MOST_HITS: int = 128
## What each body took from the shotgun blast that is being worked out, as
## [amount, part of it to the head, returning, bullet]. See start_volley.
static var _volley: Dictionary[HealthComponent, Array] = {}
static var _in_volley: bool = false
## Where the damage numbers come from, above the feet.
const NUMBER_HEIGHT: float = 1.5

## After a match nobody gets hurt any more.
static var peace: bool = false
## Where this is set, nothing else that others do hurts. Bedlam has only bludgers.
static var only_cause: StringName = &""


## The health of a body that was hit, or null for walls.
static func of(body: Object) -> HealthComponent:
	return (body as Node).get_node_or_null(^"Health") as HealthComponent if body is Node else null


func is_alive() -> bool:
	return current > 0.0


## True if whoever attacks now is on this side or carries the core, or if this is
## not what hurts in this mode, or the match is over.
func is_spared() -> bool:
	if acting == null or peace or acting == self:
		return acting != null and peace
	if only_cause:
		return is_friend_of(acting) or cause != only_cause
	return is_friend_of(acting) or acting._has_core()


func _has_core() -> bool:
	return guard != null and guard.has_core()


func is_friend_of(other: HealthComponent) -> bool:
	return other != null and team > 0 and team == other.team


func reset(new_maximum: float) -> void:
	maximum = new_maximum
	current = new_maximum
	put_out()


## True if a sword block stops something that came from this point.
## cost_share is how much of a bullet it counts as.
func blocks(from: Vector3, cost_share: float = 1.0) -> bool:
	if guard == null or is_spared():
		return false
	# In a joined game this is only a good guess. The host spends the stamina.
	return guard.try_block_bullet(from, cost_share) if authority else guard.is_covered(from)


## Takes over the health the host reports.
func follow(value: float) -> void:
	var lost := current - value
	current = value
	if lost > 0.0:
		damaged.emit(lost)


## Sets this one on fire: total harm in half ticks, spread evenly over the time.
## Burning already, it only starts over, with whoever did it last. The next half
## tick does not wait longer for that.
func ignite(by: HealthComponent, total: float, seconds: float) -> void:
	if not authority or not is_alive() or is_spared() or total < STEP:
		return
	_burner = by
	_burn_every = maxi(1, roundi(Ticks.from_seconds(seconds) * STEP / total))
	if burn_ticks == 0:
		_burn_wait = _burn_every
	_burn_wait = mini(_burn_wait, _burn_every)
	var was_burning := burn_ticks > 0
	burn_ticks = Ticks.from_seconds(seconds)
	if not was_burning:
		burn_changed.emit(true)


## One tick of burning, only where harm is decided. It is the work of whoever
## lit the fire, even if they died or left since then.
func burn_tick() -> void:
	if burn_ticks == 0:
		return
	if not is_alive() or peace:
		put_out()
		return
	_burn_wait -= 1
	if _burn_wait <= 0:
		_burn_wait = _burn_every
		var by := burner()
		var before := acting
		acting = by
		cause = &"grimoire"
		apply_damage(STEP)
		cause = &""
		acting = before
		if not is_alive():
			put_out()
			if by and by.guard:
				by.guard.hit_confirmed.emit(true, false)
			return
	if burn_ticks == 1:
		put_out()
	else:
		burn_ticks -= 1


## Who this one burns because of, or null if they are gone or it does not burn.
func burner() -> HealthComponent:
	return _burner as HealthComponent if burn_ticks > 0 and is_instance_valid(_burner) else null


func put_out() -> void:
	follow_burn(0)
	_burner = null


## Takes over what the host reports.
func follow_burn(ticks: int) -> void:
	var changed := (ticks > 0) != (burn_ticks > 0)
	burn_ticks = ticks
	if changed:
		burn_changed.emit(ticks > 0)


## The nearest whole or half tick, but at least half a tick for any harm.
static func in_steps(amount: float, step: float = STEP) -> float:
	return maxf(step, snappedf(amount, step)) if amount > 0.0 else 0.0


## Until end_volley, pellets are only added up. Each one is worth less than half
## a tick, so they count together as one hit.
static func start_volley() -> void:
	_volley.clear()
	_in_volley = true


## Hurts everyone the pellets hit, nobody by more than most, and marks the last
## pellet that hit someone who died of it.
static func end_volley(shots: Array[ShotResult], most: float = INF) -> void:
	_in_volley = false
	for health: HealthComponent in _volley:
		var sum: Array = _volley[health]
		returning = sum[2]
		bullet = sum[3]
		health._take(minf(in_steps(sum[0]), most), sum[1] >= sum[0] * 0.5)
		if health.is_alive():
			continue
		for i: int in range(shots.size() - 1, -1, -1):
			if shots[i].damage > 0.0 and shots[i].victim == health.get_parent():
				shots[i].killed = true
				break
	returning = null
	bullet = []
	_volley.clear()


## Returns the damage actually dealt, in ticks.
func apply_damage(amount: float, headshot: bool = false, step: float = STEP) -> float:
	if not authority or not is_alive() or amount <= 0.0 or is_spared():
		return 0.0
	if _in_volley:
		var sum: Array = _volley.get_or_add(self, [0.0, 0.0, null, []])
		sum[0] += amount
		sum[1] += amount if headshot else 0.0
		sum[2] = returning
		sum[3] = bullet
		return amount
	return _take(in_steps(amount, step), headshot)


func _take(amount: float, headshot: bool) -> float:
	var dealt := minf(amount, current)
	current -= dealt
	_remember(minf(amount, maximum), headshot)
	damaged.emit(dealt)
	if not is_alive():
		_note_death(headshot)
		_reward()
		died.emit()
	return dealt


func _note_death(headshot: bool) -> void:
	var killer := returning if returning else acting
	killed_by_head = headshot
	killed_by_blade = blade and returning == null
	killed_by_no_scope = no_scope and returning == null
	killed_with = cause
	var shooter := _attacker()
	killed_by_bullet = bullet.duplicate() if shooter and shooter.guard and shooter.guard.data.kit in WeaponHolder.WITH_KILL_CAMERA else PackedVector3Array()
	died_at = (get_parent() as Node3D).global_position
	if killed_with.is_empty() and killer and killer != self and killer.guard:
		killed_with = StringName((WeaponHolder.Kit.find_key(killer.guard.data.kit) as String).to_lower())
	if _deaths.size() < MOST_HITS:
		_deaths.append([killer, self])


static func take_deaths() -> Array[Array]:
	var found := _deaths.filter(func(death: Array) -> bool:
		return is_instance_valid(death[1]) and (death[0] == null or is_instance_valid(death[0])))
	_deaths.clear()
	return found


## Whoever did this gets some health back.
func _reward() -> void:
	var killer := _attacker()
	if killer and killer != self and killer.is_alive():
		killer.current = maxf(killer.current, killer.maximum * killer.siphon_share)


## Whoever does this, or null.
func _attacker() -> HealthComponent:
	var found := returning if returning else acting
	if found == null and guard == null:
		# Alone nobody is named, but only the player goes after dummies.
		var player := get_tree().get_first_node_in_group(&"players")
		found = of(player) if player else null
	return found


func _remember(amount: float, headshot: bool) -> void:
	var attacker := returning if returning else acting
	# Alone there is no attacker to name, and only dummies count.
	if attacker == self or (attacker == null and guard != null) or _hits.size() >= MOST_HITS:
		return
	_hits.append([attacker, self, amount, headshot])


## What everyone did since the last call. All hits of one attacker on one victim
## are one line: [attacker or null, victim, amount, headshot, place]. It counts
## as a headshot if at least half of the damage was.
static func take_hits() -> Array[Array]:
	var sums: Dictionary[Array, Array] = {}
	for hit: Array in _hits:
		if not is_instance_valid(hit[1]):
			continue
		var sum: Array = sums.get_or_add([hit[0], hit[1]], [0.0, 0.0])
		sum[0] += hit[2]
		sum[1] += hit[2] if hit[3] else 0.0
	_hits.clear()
	var found: Array[Array] = []
	for pair: Array in sums:
		var sum: Array = sums[pair]
		var place := (pair[1].get_parent() as Node3D).global_position + Vector3.UP * NUMBER_HEIGHT
		found.append([pair[0], pair[1], sum[0], sum[1] >= sum[0] * 0.5, place])
	return found
