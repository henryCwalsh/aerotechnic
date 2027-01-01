class_name AbilityHolder
extends Node
## Decides when movement abilities may start, and keeps their cooldowns.
## The moves themselves are movement states in player/states.
## The signals are for effects and sound only.

signal dashed
signal grapple_fired
signal grapple_hit
signal grapple_missed
## Comes along with grapple_hit. The host then brings the core.
signal core_hooked
## The cooldown just ran out.
signal grapple_ready
signal smoking
signal healed
signal blinked
signal blink_failed
signal satchel_thrown
signal satchel_stuck
signal satchel_exploded(center: Vector3, hurt: bool, killed: bool)
## The hop after a satchel launch, a wall kick or a grapple.
signal hopped
## A well timed jump on landing.
signal bunny_hopped
signal wall_kicked(normal: Vector3)
signal updrafted
# Only for classes with free moves.
signal air_jumped
signal charge_jumped
signal slide_jumped
signal power_slid
signal pound_started
signal pounded(center: Vector3, hurt: bool, killed: bool)
signal pound_bounced
## A bola is around the legs, and it fell off again.
signal legs_wrapped
signal legs_freed

const SWORD_STATES: Array[int] = [
	MovementMotor.StateId.DASH, MovementMotor.StateId.WALL_RUN]
const ENEMY_MASK: int = 2
## Too little fuel to be worth starting the jet, in seconds.
const MIN_HOVER_FUEL: float = 0.1
## A blink shorter than this does not happen, and costs nothing.
const MIN_BLINK_DISTANCE: float = 0.5
## Between the lines the aim help looks along, in degrees. A floating block is
## at least twice this wide at full range.
const AIM_STEP: float = 1.25
## How long the hand needs to go back after smoking. Only for show, see SmokeMotion.
const AFTER_SMOKE_TIME: float = 0.8

@export var sword_tuning: SwordMovementTuning
@export var gun_tuning: GunMovementTuning
@export var blast_tuning: BlastMovementTuning
@export var updraft_tuning: UpdraftTuning
@export var avatar_tuning: AvatarTuning = preload("res://tuning/avatar.tres")
@export var slow_tuning: SlowPaceTuning = preload("res://tuning/slow_pace.tres")
@export var heal_tuning: HealTuning = preload("res://tuning/heal.tres")
@export var bola_tuning: BolaTuning = preload("res://tuning/bola.tres")
## Which of the moves below this player has.
@export var mobility: MobilityClass

var data: AbilityData = AbilityData.new()
## Where this player sees a core that the grapple can take, or INF. NetMatch
## sets it before every tick.
var core_at: Vector3 = Vector3.INF
## In Bedlam the grapple takes a ball at once if it is this close and this many
## degrees from the crosshair at most, and none otherwise. 0 is the usual way:
## the harpoon has to hit it. Net sets both.
static var ball_range: float = 0.0
static var ball_aim: float = 0.0

var _body: CharacterBody3D
var _motor: MovementMotor
var _weapons: WeaponHolder


func setup(owner_body: CharacterBody3D, owner_motor: MovementMotor, weapons: WeaponHolder) -> void:
	_body = owner_body
	_motor = owner_motor
	_weapons = weapons
	owner_motor.abilities = self
	reset()


func reset() -> void:
	data = AbilityData.new()
	data.fuel = gun_tuning.fuel_time
	data.satchel_charges = blast_tuning.satchel_charges


func set_tuning(sword: SwordMovementTuning, gun: GunMovementTuning) -> void:
	sword_tuning = sword
	gun_tuning = gun
	data.fuel = gun.fuel_time


## Runs before movement each tick.
func simulate(command: InputCommand) -> void:
	data.dash_cooldown_ticks = maxi(0, data.dash_cooldown_ticks - 1)
	if data.grapple_cooldown_ticks > 0:
		data.grapple_cooldown_ticks -= 1
		if data.grapple_cooldown_ticks == 0:
			grapple_ready.emit()
	data.blink_cooldown_ticks = maxi(0, data.blink_cooldown_ticks - 1)
	data.wall_kick_cooldown_ticks = maxi(0, data.wall_kick_cooldown_ticks - 1)
	data.updraft_cooldown_ticks = maxi(0, data.updraft_cooldown_ticks - 1)
	data.pound_cooldown_ticks = maxi(0, data.pound_cooldown_ticks - 1)
	data.pound_window_ticks = maxi(0, data.pound_window_ticks - 1)
	if _motor.data.grounded:
		data.wall_normal = Vector3.ZERO  # Touching the ground makes every wall fresh.
		data.boost_chain = 0
		data.wall_kicks_used = 0
		data.push_lift_used = false
		data.air_jumps_used = 0
		data.climb_used = false
		data.air_updraft_used = false
		_refill_fuel()
	_stop_moves_of_other_kit(command)
	_stop_moves_of_other_class(command)
	_simulate_bola()
	var pressed := command.buttons & ~_motor.data.previous_buttons
	_simulate_heal(pressed)
	if mobility.satchels:
		Satchel.simulate(self, command, (pressed & InputCommand.Action.SATCHEL) != 0)
	if _motor.data.state != MovementMotor.StateId.MANTLE:
		if pressed & (InputCommand.Action.GRAPPLE | InputCommand.Action.STAB) and _try_stab(command):
			pressed &= ~InputCommand.Action.GRAPPLE
		if is_wrapped():
			pass
		elif mobility.free_moves:
			_simulate_free(command, pressed)
		elif has_sword_moves():
			_simulate_sword(command, pressed)
		elif has_gun_moves():
			_simulate_gun(command, pressed)
		elif has_sniper_moves():
			_simulate_sniper(command, pressed)
	_simulate_harpoon(command)


## The cigarette, for everyone and with every weapon.
func _simulate_heal(pressed: int) -> void:
	data.heal_cooldown_ticks = maxi(0, data.heal_cooldown_ticks - 1)
	data.heal_buffer_ticks = maxi(0, data.heal_buffer_ticks - 1)
	data.smoked_ticks = maxi(0, data.smoked_ticks - 1)
	if data.smoke_ticks > 0:
		data.smoke_ticks += 1
		if _weapons.data.swap_ticks > 0:
			data.smoke_ticks = 0  # Put away early, so it is not used up.
		elif data.smoke_ticks > heal_tuning.works_at():
			data.smoke_ticks = 0
			data.smoked_ticks = Ticks.from_seconds(AFTER_SMOKE_TIME)
			data.heal_cooldown_ticks = Ticks.from_seconds(heal_tuning.cooldown)
			_heal()
			healed.emit()
		return
	if pressed & InputCommand.Action.HEAL and not mobility.slow_pace:
		data.heal_buffer_ticks = Ticks.from_seconds(heal_tuning.buffer_time)
	var weapon := _weapons.data
	# Both hands must be free.
	if (data.heal_buffer_ticks > 0 and data.heal_cooldown_ticks == 0 and weapon.swap_ticks == 0
			and weapon.swing_tick == 0 and weapon.reload_ticks == 0 and weapon.pen_tick == 0 and weapon.dagger_tick == 0
			and data.harpoon == AbilityData.Harpoon.STOWED and _motor.data.state != MovementMotor.StateId.MANTLE):
		data.heal_buffer_ticks = 0
		data.smoke_ticks = 1
		smoking.emit()


func _heal() -> void:
	var health := HealthComponent.of(_body)
	# In a joined game the host says how much health there is.
	if health and health.authority and health.is_alive():
		health.current = maxf(health.current, minf(health.maximum, health.current + heal_tuning.heal))


## A bola around the legs. Weapons, stabbing and healing still work.
func is_wrapped() -> bool:
	return data.bola_ticks > 0


## Called where a bola lands, which only the host decides. False if it does
## nothing: they are tied up already, or were a moment ago.
func wrap_legs() -> bool:
	if data.bola_ticks > 0 or data.bola_immune_ticks > 0:
		return false
	data.bola_ticks = Ticks.from_seconds(bola_tuning.wrap_time) + 1
	var move := _motor.data
	_let_go_of_grapple()
	if move.state != MovementMotor.StateId.MANTLE:  # Halfway up a ledge there may be no room.
		move.state = MovementMotor.StateId.GROUND if move.grounded else MovementMotor.StateId.AIR
	move.jump_buffer_ticks = 0
	move.climb_buffer_ticks = 0
	move.hop_buffer_ticks = 0
	move.hop_window_ticks = 0
	move.coyote_ticks = 0
	data.hops_left = 0
	data.charge_ticks = 0
	data.pound_ticks = 0
	data.pound_window_ticks = 0
	data.glide_armed = false
	_drag_legs()
	legs_wrapped.emit()
	return true


## Multiplies running speed.
func leg_share() -> float:
	return bola_tuning.speed_multiplier if is_wrapped() else 1.0


## What the legs get to do of a command: no jumping or climbing while tied up.
func for_legs(command: InputCommand) -> InputCommand:
	if not is_wrapped():
		return command
	var rest := InputCommand.new()
	rest.tick = command.tick
	rest.move = command.move
	rest.yaw = command.yaw
	rest.pitch = command.pitch
	rest.buttons = command.buttons & ~InputCommand.Action.JUMP
	return rest


func _simulate_bola() -> void:
	if data.bola_ticks > 0:
		data.bola_ticks -= 1
		if data.bola_ticks > 0:
			_drag_legs()
			return
		data.bola_immune_ticks = Ticks.from_seconds(bola_tuning.immune_time)
		legs_freed.emit()
	elif data.bola_immune_ticks > 0:
		data.bola_immune_ticks -= 1


## Whatever would carry them away stops here too, like a Flint-Knock or a stab.
func _drag_legs() -> void:
	var move := _motor.data
	if move.state == MovementMotor.StateId.MANTLE:
		return
	var flat := MovementMotor.flatten(move.velocity).limit_length(_motor.tuning.run_speed * bola_tuning.speed_multiplier)
	move.velocity = Vector3(flat.x, move.velocity.y if move.grounded else minf(move.velocity.y, 0.0), flat.z)
	if data.harpoon in [AbilityData.Harpoon.FLYING, AbilityData.Harpoon.STUCK]:
		data.harpoon = AbilityData.Harpoon.REELING


## Multiplies running speed: the pen is light.
func speed_boost() -> float:
	if mobility.slow_pace:
		return 1.0  # Every weapon has its own speed there, see run_speed().
	return _weapons.pen.tuning.run_speed_multiplier if _weapons.holds_pen() else 1.0


func _simulate_sword(command: InputCommand, pressed: int) -> void:
	if pressed & InputCommand.Action.GRAPPLE and mobility.grapple:
		_press_grapple(command)
	elif pressed & InputCommand.Action.DASH and can_dash():
		_dash(command)


## Any class can stab with the katana in hand, with the key for it or with the
## one of the grapple, which does so up close.
func _try_stab(command: InputCommand) -> bool:
	if not sword_ready() or not _weapons.sword.try_stab(_weapons, command):
		return false
	if _motor.data.state == MovementMotor.StateId.GRAPPLE:
		GrappleState.release(_motor)
		_motor.change_state(MovementMotor.StateId.AIR, command)
	return true


func _dash(command: InputCommand) -> void:
	data.dash_cooldown_ticks = Ticks.from_seconds(sword_tuning.dash_cooldown)
	_weapons.data.dash_hits.clear()
	_motor.change_state(MovementMotor.StateId.DASH, command)
	dashed.emit()


## Every move at once, whatever is in hand. The keys do not overlap.
func _simulate_free(command: InputCommand, pressed: int) -> void:
	if pressed & InputCommand.Action.GRAPPLE and mobility.grapple:
		_press_grapple(command)
	if pressed & InputCommand.Action.DASH and mobility.dash and can_dash():
		_let_go_of_grapple()
		_dash(command)
	elif pressed & InputCommand.Action.BLINK and mobility.blink and data.blink_cooldown_ticks == 0:
		_blink(command)
	elif pressed & InputCommand.Action.UPDRAFT and can_updraft():
		_let_go_of_grapple()
		_updraft()
	AvatarMoves.simulate(self, command, pressed)


func _let_go_of_grapple() -> void:
	if _motor.data.state == MovementMotor.StateId.GRAPPLE:
		GrappleState.release(_motor)


func _updraft() -> void:
	data.updraft_cooldown_ticks = Ticks.from_seconds(updraft_tuning.updraft_cooldown)
	data.air_updraft_used = not _motor.data.grounded
	var flat := MovementMotor.flatten(_motor.data.velocity)
	_go_up(updraft_tuning.updraft_height)
	if mobility.free_moves:
		_motor.data.velocity += flat * avatar_tuning.updraft_carry
	updrafted.emit()


func sword_ready() -> bool:
	return _weapons.data.kit == WeaponHolder.Kit.SWORD and _weapons.data.swap_ticks == 0 and not WeaponHolder.nobody_armed


## Dash, grapple and wall run.
func has_sword_moves() -> bool:
	return _has_moves(MobilityClass.Moves.SWORD, WeaponHolder.Kit.SWORD)


## Blink and hover.
func has_gun_moves() -> bool:
	return _has_moves(MobilityClass.Moves.GUN, WeaponHolder.Kit.GUN)


## Updraft and grapple.
func has_sniper_moves() -> bool:
	return _has_moves(MobilityClass.Moves.SNIPER, WeaponHolder.Kit.SNIPER)


func _has_moves(kind: MobilityClass.Moves, kit: int) -> bool:
	if mobility.moves != MobilityClass.Moves.BY_WEAPON:
		return mobility.moves == kind
	return _weapons.data.kit == kit and _weapons.data.swap_ticks == 0


## Whether the moves stay the same whatever weapon is in hand.
func moves_with_any_weapon() -> bool:
	return mobility.free_moves or mobility.moves != MobilityClass.Moves.BY_WEAPON


func can_grapple() -> bool:
	return mobility.grapple and (mobility.free_moves or has_sword_moves() or has_sniper_moves())


func grapple_range() -> float:
	return updraft_tuning.grapple_range if mobility.fast_harpoon else sword_tuning.grapple_range


func grapple_cooldown() -> float:
	return updraft_tuning.grapple_cooldown if mobility.fast_harpoon else sword_tuning.grapple_cooldown


func can_updraft() -> bool:
	return mobility.updraft and data.updraft_cooldown_ticks == 0 and is_updraft_in_reach()


## From the ground always, in the air once. The classes need the ground.
func is_updraft_in_reach() -> bool:
	return _motor.data.grounded or mobility.free_moves and not data.air_updraft_used


## Called for every tick of a dash, with where it began. Only the sword cuts.
func dash_moved(from: Vector3) -> void:
	if sword_ready():
		_weapons.sword.cut_through(_weapons, from, _motor.body_position())


func can_wall_run() -> bool:
	return mobility.wall_run and not is_wrapped() and (mobility.free_moves or has_sword_moves())


func can_dash() -> bool:
	return data.dash_cooldown_ticks == 0 and not _weapons.data.blocking


## What the grapple would grab: {} for nothing, otherwise "point" and "enemy",
## where enemy is an instance id or 0 for a surface. "core" is there if that is it.
func find_grapple_target(yaw: float, pitch: float) -> Dictionary:
	var direction := Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3.FORWARD
	if is_ball_in_aim(direction) or is_core_on_way(_motor.eye_position(), direction, grapple_range()):
		return {"point": core_at, "enemy": 0, "core": true}
	return _find_hook(_motor.eye_position(), direction, grapple_range())


## Whether the grapple would take the ball at core_at now, looking this way.
func is_ball_in_aim(direction: Vector3) -> bool:
	if ball_range <= 0.0 or not core_at.is_finite() or _weapons.has_core():
		return false
	var from := _motor.eye_position()
	var way := core_at - from
	# Right in front of you even a small step is a wide angle.
	if way.length() > ball_range or way.normalized().angle_to(direction) > maxf(deg_to_rad(ball_aim), atan2(0.5, way.length())):
		return false
	return _body.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, core_at, MovementMotor.WORLD_MASK)).is_empty()


## Whether a harpoon on this path catches the core before an enemy or a wall.
func is_core_on_way(from: Vector3, direction: Vector3, distance: float) -> bool:
	if not core_at.is_finite() or ball_range > 0.0:
		return false
	var along := clampf((core_at - from).dot(direction), 0.0, distance)
	if core_at.distance_to(from + direction * along) > sword_tuning.grapple_core_assist:
		return false
	var sight := PhysicsRayQueryParameters3D.create(from, core_at, MovementMotor.WORLD_MASK)
	if not _body.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
		return false
	return along < 0.01 or _find_hook(from, direction, along).get("enemy", 0) == 0


## The first thing a harpoon would catch on a straight path.
func _find_hook(from: Vector3, direction: Vector3, distance: float) -> Dictionary:
	var space := _body.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
			from, from + direction * distance, Hitscan.HIT_MASK, [_body.get_rid()])
	var hit := space.intersect_ray(ray)
	if not hit.is_empty() and _is_enemy(hit.collider as Node):
		return {"point": hit.position, "enemy": (hit.collider as Object).get_instance_id()}

	# A near miss still catches an enemy, as long as nothing is in the way.
	var free_distance := distance
	if not hit.is_empty():
		free_distance = from.distance_to(hit.position as Vector3)
	var ball := SphereShape3D.new()
	ball.radius = sword_tuning.grapple_enemy_assist
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = ball
	sweep.transform = Transform3D(Basis.IDENTITY, from)
	sweep.motion = direction * free_distance
	sweep.collision_mask = ENEMY_MASK
	sweep.exclude = [_body.get_rid()]
	var fractions := space.cast_motion(sweep)
	if fractions[1] < 1.0:
		sweep.transform.origin = from + sweep.motion * fractions[1]
		sweep.motion = Vector3.ZERO
		sweep.margin = 0.05
		for overlap: Dictionary in space.intersect_shape(sweep, 4):
			var enemy := overlap.collider as Node3D
			var middle := enemy.global_position + Vector3.UP * 0.9
			var sight := PhysicsRayQueryParameters3D.create(from, middle, MovementMotor.WORLD_MASK)
			if _is_enemy(enemy) and space.intersect_ray(sight).is_empty():
				return {"point": middle, "enemy": enemy.get_instance_id()}
	if hit.is_empty():
		return {}
	return {"point": hit.position, "enemy": 0}


func _simulate_gun(command: InputCommand, pressed: int) -> void:
	if pressed & InputCommand.Action.DASH and mobility.blink and data.blink_cooldown_ticks == 0:
		_blink(command)
	elif pressed & InputCommand.Action.JUMP and _can_hover(command):
		_motor.change_state(MovementMotor.StateId.HOVER, command)


func _simulate_sniper(command: InputCommand, pressed: int) -> void:
	if pressed & InputCommand.Action.GRAPPLE and mobility.grapple:
		_press_grapple(command)
	elif pressed & InputCommand.Action.DASH and can_updraft():
		_updraft()


func _go_up(height: float) -> void:
	var move := _motor.data
	move.velocity = Vector3.UP * sqrt(2.0 * _motor.tuning.gravity * height)
	move.grounded = false
	move.coyote_ticks = 0
	move.jump_buffer_ticks = 0
	move.state = MovementMotor.StateId.AIR


func _can_hover(command: InputCommand) -> bool:
	var move := _motor.data
	if not mobility.hover:
		return false
	if move.state != MovementMotor.StateId.AIR or move.coyote_ticks > 1 or data.fuel < MIN_HOVER_FUEL:
		return false
	if MantleState.find(_motor, command.facing(), command.wish_direction()) != Vector3.INF:
		return false  # This press climbs.
	return not is_about_to_land()


## So close to the floor that a press of jump counts as an early jump.
func is_about_to_land() -> bool:
	var move := _motor.data
	if move.velocity.y >= 0.0:
		return false
	var early := maxf(_motor.tuning.jump_buffer_time, _motor.tuning.bunny_hop_early_time)
	var time := (Ticks.from_seconds(early) + 1) * Ticks.DELTA
	return _motor.is_floor_within(-move.velocity.y * time + 0.5 * _motor.tuning.gravity * time * time)


func _refill_fuel() -> void:
	if data.fuel_delay_ticks > 0:
		data.fuel_delay_ticks -= 1
		return
	var per_second := gun_tuning.fuel_time / maxf(gun_tuning.fuel_refill_time, Ticks.DELTA)
	data.fuel = minf(data.fuel + per_second * Ticks.DELTA, gun_tuning.fuel_time)


## Straight back from where you look, whatever keys are held, unless the class
## says otherwise.
func _blink(command: InputCommand) -> void:
	var back := -command.facing()
	if mobility.blink_any_way:
		var wish := command.wish_direction()
		back = wish.normalized() if wish.length() > 0.1 else command.facing()
	if _motor.blink(back, gun_tuning.blink_distance) < MIN_BLINK_DISTANCE:
		blink_failed.emit()
		return
	_let_go_of_grapple()
	var leaving := gun_tuning.blink_exit_speed
	if mobility.blink_any_way:
		leaving = maxf(leaving, MovementMotor.flatten(_motor.data.velocity).length())
	data.blink_cooldown_ticks = Ticks.from_seconds(gun_tuning.blink_cooldown)
	data.passing = true
	_motor.data.velocity = back * leaving
	var on_ground := _motor.data.grounded and _motor.update_ground()
	_motor.change_state(MovementMotor.StateId.GROUND if on_ground else MovementMotor.StateId.AIR, command)
	blinked.emit()


func _stop_moves_of_other_kit(command: InputCommand) -> void:
	if mobility.free_moves:
		return
	var state := _motor.data.state
	if ((state in SWORD_STATES and not has_sword_moves())
			or (state == MovementMotor.StateId.GRAPPLE and not can_grapple())
			or (state == MovementMotor.StateId.HOVER and not has_gun_moves())):
		_motor.change_state(MovementMotor.StateId.AIR, command)


## Running speed before anything slows or boosts it.
func run_speed(command: InputCommand) -> float:
	if mobility.slow_pace:
		var share := slow_tuning.kit_speed[_weapons.data.kit]
		return _motor.tuning.run_speed * share * (slow_tuning.walk_share if command.is_held(InputCommand.Action.WALK) else 1.0)
	return _motor.tuning.run_speed


func body() -> CharacterBody3D:
	return _body


func motor() -> MovementMotor:
	return _motor


## Throws the player up and away from a blast. steer picks the way when the
## blast is right underneath; without it that goes straight up.
func launch(center: Vector3, tuning: BlastMovementTuning, steer: Vector3) -> void:
	var move := _motor.data
	if move.state == MovementMotor.StateId.MANTLE or is_wrapped():
		return  # Halfway up a ledge there may be no room to be thrown.
	var away := MovementMotor.flatten(_motor.body_position() - center)
	if away.length() < 0.1:
		away = steer
	var flat := MovementMotor.flatten(move.velocity)
	var limit := maxf(tuning.speed_cap(), flat.length())
	flat = (flat + away.normalized() * tuning.launch_away).limit_length(limit)
	# Falling never weakens a launch.
	var rise := maxf(move.velocity.y, 0.0) * tuning.launch_rise_carry + tuning.launch_up
	move.velocity = Vector3(flat.x, rise, flat.z)
	move.grounded = false
	move.coyote_ticks = 0
	move.state = MovementMotor.StateId.AIR


## Throws the player along way, a flat direction, by the shotgun of someone else.
## lift is how fast they leave the ground at least, or they would not get far.
func knock_back(way: Vector3, speed: float, lift: float) -> void:
	var move := _motor.data
	if move.state == MovementMotor.StateId.MANTLE or is_wrapped():
		return  # The same as for a blast.
	var flat := MovementMotor.flatten(move.velocity)
	var limit := maxf(blast_tuning.speed_cap(), flat.length())
	flat = (flat + way * speed).limit_length(limit)
	move.velocity = Vector3(flat.x, maxf(move.velocity.y, lift), flat.z)
	move.grounded = false
	move.coyote_ticks = 0
	move.state = MovementMotor.StateId.AIR


## Runs right after movement each tick, with the state it wants next and the
## velocity from before it. Returns the state to really use.
func react(next: int, before: Vector3, command: InputCommand) -> int:
	if _motor.data.state == MovementMotor.StateId.POUND or is_wrapped():
		return next  # It lands in its own way, and tied legs neither hop nor kick.
	if _motor.data.state == MovementMotor.StateId.MANTLE:
		data.hops_left = 0  # Climbing up is not a landing.
	elif data.hops_left > 0 and next in [MovementMotor.StateId.GROUND, MovementMotor.StateId.SLIDE]:
		if command.is_held(InputCommand.Action.JUMP):
			_hop(before)
			return MovementMotor.StateId.AIR
		data.hops_left = 0
	elif mobility.wall_kick and next in [MovementMotor.StateId.AIR, MovementMotor.StateId.GLIDE]:
		if not WallClimbState.is_wanted(_motor, command, _motor.touched_wall) and _try_wall_kick(before):
			next = MovementMotor.StateId.AIR
		_fade_burst()
	elif mobility.head_on_kick and has_sword_moves() and not _motor.data.grounded:
		if next == MovementMotor.StateId.DASH:
			# Not at the full speed of the dash, just like when it ends.
			before = data.dash_direction * data.dash_exit_speed
		elif next != MovementMotor.StateId.AIR:
			return next
		if _is_head_on(before) and not command.is_held(InputCommand.Action.CROUCH) and _try_wall_kick(before):
			data.hops_left = 0  # The katana times its own hops.
			return MovementMotor.StateId.AIR
	return next


## Whether the wall just hit was met nearly straight on, with nothing to climb.
func _is_head_on(before: Vector3) -> bool:
	var into := -_motor.touched_wall
	return (into != Vector3.ZERO and MovementMotor.flatten(before).normalized().dot(into) >= cos(deg_to_rad(sword_tuning.wall_kick_angle))
			and not _motor.can_get_over(into))


func _hop(before: Vector3) -> void:
	data.hops_left -= 1
	var move := _motor.data
	var flat := MovementMotor.flatten(move.velocity)
	var arriving := MovementMotor.flatten(before)
	var speed := maxf(flat.length(), arriving.length())
	if flat.length() < 0.5:
		flat = arriving
	speed = blast_tuning.boosted(speed, blast_tuning.hop_speed_multiplier, data.boost_chain)
	data.boost_chain += 1
	if mobility.free_moves:
		data.hop_chain += 1
	data.wall_kicks_used = 0
	data.push_lift_used = false
	data.air_jumps_used = 0
	data.climb_used = false
	data.air_updraft_used = false
	move.velocity = flat.normalized() * speed + Vector3.UP * _motor.tuning.jump_speed()
	move.grounded = false
	move.jump_buffer_ticks = 0
	move.climb_buffer_ticks = 0
	hopped.emit()


## True if it happened.
func _try_wall_kick(before: Vector3) -> bool:
	if _motor.touched_wall == Vector3.ZERO or data.wall_kick_cooldown_ticks > 0:
		return false
	if data.wall_kicks_used >= blast_tuning.kick_count:
		return false
	if MovementMotor.flatten(before).length() < blast_tuning.kick_min_travel_speed:
		return false
	var normal := _motor.find_wall(-_motor.touched_wall * 0.2)
	var impact := -before.dot(normal)
	if normal == Vector3.ZERO or impact < blast_tuning.kick_min_impact:
		return false
	var along := MovementMotor.flatten(before).slide(normal)
	var arriving := MovementMotor.flatten(before).length()
	var leaving := along + normal * maxf(impact, blast_tuning.kick_min_speed)
	# The push off the wall changes where you go; only the boost adds speed.
	var speed := maxf(blast_tuning.boosted(arriving, blast_tuning.kick_speed_multiplier, data.boost_chain),
			minf(leaving.length(), blast_tuning.kick_min_speed))
	data.boost_chain += 1
	var move := _motor.data
	move.velocity = leaving.normalized() * speed + Vector3.UP * maxf(move.velocity.y, blast_tuning.kick_up)
	data.wall_kicks_used += 1
	data.air_jumps_used = 0
	data.hops_left = blast_tuning.hop_count
	data.wall_kick_cooldown_ticks = Ticks.from_seconds(blast_tuning.kick_cooldown)
	wall_kicked.emit(normal)
	return true


## Burst speed is a spike: it drains back to a comfortable speed in the air.
func _fade_burst() -> void:
	if blast_tuning.speed_feel != BlastMovementTuning.SpeedFeel.BURST:
		return
	var move := _motor.data
	var flat := MovementMotor.flatten(move.velocity)
	if flat.length() <= blast_tuning.comfortable_speed:
		return
	var speed := move_toward(flat.length(), blast_tuning.comfortable_speed, blast_tuning.burst_fade * Ticks.DELTA)
	flat = flat.normalized() * speed
	move.velocity = Vector3(flat.x, move.velocity.y, flat.z)


## Only matters when the class changes in the middle of a move.
func _stop_moves_of_other_class(command: InputCommand) -> void:
	var state := _motor.data.state
	if ((state == MovementMotor.StateId.WALL_RUN and not mobility.wall_run)
			or (state == MovementMotor.StateId.GRAPPLE and data.harpoon == AbilityData.Harpoon.STOWED)
			or (state == MovementMotor.StateId.HOVER and not mobility.hover)
			or (state == MovementMotor.StateId.POUND and not mobility.ground_pound)
			or (state == MovementMotor.StateId.GLIDE and not mobility.glide)
			or (state == MovementMotor.StateId.WALL_CLIMB and not mobility.wall_climb)):
		_motor.change_state(MovementMotor.StateId.AIR, command)


func _press_grapple(command: InputCommand) -> void:
	if _motor.data.state == MovementMotor.StateId.GRAPPLE:
		GrappleState.release(_motor)
		_motor.change_state(MovementMotor.StateId.AIR, command)
		return
	if data.grapple_cooldown_ticks > 0 or data.harpoon != AbilityData.Harpoon.STOWED or data.smoke_ticks > 0:
		return
	var look := Basis.from_euler(Vector3(command.pitch, command.yaw, 0.0))
	if is_ball_in_aim(look * Vector3.FORWARD):
		data.harpoon_direction = (core_at - _motor.eye_position()).normalized()
		data.harpoon_ticks = 0
		grapple_fired.emit()
		_hook_core()
		return
	data.harpoon = AbilityData.Harpoon.FLYING
	data.harpoon_position = _motor.eye_position()
	data.harpoon_direction = _help_aim(look)
	data.harpoon_distance = 0.0
	data.harpoon_ticks = 0
	grapple_fired.emit()


## Straight ahead if that hits anything. Otherwise looks in growing circles
## around the crosshair and takes the nearest surface of the first with any.
func _help_aim(look: Basis) -> Vector3:
	var ahead := look * Vector3.FORWARD
	var from := _motor.eye_position()
	if is_core_on_way(from, ahead, grapple_range()):
		return ahead
	if not mobility.fast_harpoon or not _find_hook(from, ahead, grapple_range()).is_empty():
		return ahead
	var space := _body.get_world_3d().direct_space_state
	var angle := AIM_STEP
	while angle <= updraft_tuning.aim_help:
		var best := ahead
		var nearest := INF
		var count := ceili(TAU * angle / AIM_STEP)
		for i: int in count:
			var tilt := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(angle)).rotated(Vector3.FORWARD, TAU * i / count)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
					from, from + look * tilt * grapple_range(), MovementMotor.WORLD_MASK))
			if hit.is_empty() or _motor.is_walkable(hit.normal as Vector3):
				continue  # Nobody misses the floor by accident.
			if from.distance_to(hit.position as Vector3) < nearest:
				nearest = from.distance_to(hit.position as Vector3)
				best = look * tilt
		if nearest < INF:
			return best
		angle += AIM_STEP
	return ahead


func _simulate_harpoon(command: InputCommand) -> void:
	# The harpoon comes back if the pull ended or the weapon was put away.
	if data.harpoon == AbilityData.Harpoon.PULLING and _motor.data.state != MovementMotor.StateId.GRAPPLE:
		data.harpoon_position = data.grapple_point
		data.harpoon = AbilityData.Harpoon.REELING
	elif (data.harpoon in [AbilityData.Harpoon.FLYING, AbilityData.Harpoon.STUCK]
			and not can_grapple()):
		data.harpoon = AbilityData.Harpoon.REELING

	match data.harpoon:
		AbilityData.Harpoon.FLYING:
			_fly_harpoon()
		AbilityData.Harpoon.REELING, AbilityData.Harpoon.HAULING:
			var hand := _motor.eye_position()
			var speed := sword_tuning.harpoon_reel_speed if data.harpoon == AbilityData.Harpoon.REELING else sword_tuning.core_haul_speed
			data.harpoon_position = data.harpoon_position.move_toward(hand, speed * Ticks.DELTA)
			if data.harpoon_position.is_equal_approx(hand):
				data.harpoon = AbilityData.Harpoon.STOWED

	# A climb is finished first; the harpoon waits where it stuck.
	if data.harpoon == AbilityData.Harpoon.STUCK and _motor.data.state != MovementMotor.StateId.MANTLE:
		data.harpoon = AbilityData.Harpoon.PULLING
		_motor.change_state(MovementMotor.StateId.GRAPPLE, command)


func _fly_harpoon() -> void:
	data.harpoon_ticks += 1
	var step := minf(sword_tuning.harpoon_speed * Ticks.DELTA, grapple_range() - data.harpoon_distance)
	if is_core_on_way(data.harpoon_position, data.harpoon_direction, step):
		_hook_core()
		return
	var hook := _find_hook(data.harpoon_position, data.harpoon_direction, step)
	if not hook.is_empty():
		data.grapple_point = hook.point
		data.grapple_enemy = hook.enemy
		data.harpoon_position = hook.point
		data.harpoon = AbilityData.Harpoon.STUCK
		_start_grapple_cooldown()
		grapple_hit.emit()
		return
	data.harpoon_position += data.harpoon_direction * step
	data.harpoon_distance += step
	if data.harpoon_distance >= grapple_range() - 0.001:
		data.harpoon = AbilityData.Harpoon.REELING
		grapple_missed.emit()


func _hook_core() -> void:
	data.harpoon_position = core_at
	data.harpoon = AbilityData.Harpoon.HAULING
	_start_grapple_cooldown()
	grapple_hit.emit()
	core_hooked.emit()


## Only a hit costs the cooldown, and it counts from the shot.
func _start_grapple_cooldown() -> void:
	if grapple_cooldown() > 0.0:
		data.grapple_cooldown_ticks = maxi(1, Ticks.from_seconds(grapple_cooldown()) - data.harpoon_ticks)


static func _is_enemy(node: Node) -> bool:
	var health := HealthComponent.of(node)
	return health != null and health.is_alive()
